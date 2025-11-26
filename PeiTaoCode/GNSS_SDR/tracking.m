function [trackResults, channel]= tracking(fid, channel, settings)
% 函数功能：对所有通道执行码和载波跟踪。
%
% [trackResults, channel] = tracking(fid, channel, settings)
%
%   输入:
%       fid             - 信号记录文件的文件标识符。
%       channel         - 包含所有待跟踪卫星的PRN号、载波频率和码相位的结构体数组
%                         (由acquisition.m的捕获结果准备而来)。
%       settings        - 接收机设置。
%   输出:
%       trackResults    - 跟踪结果 (结构体数组)。包含即时支路同相输出、
%                         C/A码的绝对起始位置，以及来自跟踪环路的其他观测数据。
%                         所有数据都是每毫秒保存一次。

%% 初始化结果结构体 ============================================

% 通道状态
trackResults.status         = '-';      % ' - '表示未跟踪或失锁

% C/A码在数据记录中的绝对采样点起始位置:
trackResults.absoluteSample = zeros(1, settings.msToProcess);

% C/A码的频率:
trackResults.codeFreq       = inf(1, settings.msToProcess);

% 跟踪到的载波频率:
trackResults.carrFreq       = inf(1, settings.msToProcess);

% 相关器输出 (同相 In-phase):
trackResults.I_P            = zeros(1, settings.msToProcess); % 即时(Prompt)
trackResults.I_E            = zeros(1, settings.msToProcess); % 早(Early)
trackResults.I_L            = zeros(1, settings.msToProcess); % 迟(Late)

% 相关器输出 (正交 Quadrature-phase):
trackResults.Q_E            = zeros(1, settings.msToProcess); % 早(Early)
trackResults.Q_P            = zeros(1, settings.msToProcess); % 即时(Prompt)
trackResults.Q_L            = zeros(1, settings.msToProcess); % 迟(Late)

% 环路鉴别器输出
trackResults.dllDiscr       = inf(1, settings.msToProcess);   % DLL (码环路) 鉴别器原始输出
trackResults.dllDiscrFilt   = inf(1, settings.msToProcess);   % DLL 鉴别器滤波后输出
trackResults.pllDiscr       = inf(1, settings.msToProcess);   % PLL (载波环路) 鉴别器原始输出
trackResults.pllDiscrFilt   = inf(1, settings.msToProcess);   % PLL 鉴别器滤波后输出

%--- 为所有通道复制一份初始设置 -------------------------------
trackResults = repmat(trackResults, 1, settings.numberOfChannels);

%% 初始化跟踪变量 ==========================================

% GPS中，一个C/A码周期为1毫秒，所以要处理的码周期数等于要处理的毫秒数
codePeriods = settings.msToProcess; 

%--- DLL (码跟踪环路) 变量 --------------------------------------------------------
% 定义早-迟相关器间距 (单位：码片 chip)
earlyLateSpc = settings.dllCorrelatorSpacing;

% 积分时间 (1毫秒)
PDIcode = 0.001;

% 计算环路滤波器的系数 (tau1, tau2)
[tau1code, tau2code] = calcLoopCoef(settings.dllNoiseBandwidth, ...
                                    settings.dllDampingRatio, ...
                                    1.0);

%--- PLL (载波跟踪环路) 变量 --------------------------------------------------------
% 积分时间 (1毫秒)
PDIcarr = 0.001;

% 计算环路滤波器的系数 (tau1, tau2)
[tau1carr, tau2carr] = calcLoopCoef(settings.pllNoiseBandwidth, ...
                                    settings.pllDampingRatio, ...
                                    0.25);
% 创建一个进度条
hwb = waitbar(0,'Tracking...');

%% 开始处理每个通道 ==============================================
for channelNr = 1:settings.numberOfChannels
  
    % 只处理PRN号非零的通道 (表示捕獲成功)
    if (channel(channelNr).PRN ~= 0)
        % 保存额外信息 - 每个通道跟踪的PRN号
        trackResults(channelNr).PRN     = channel(channelNr).PRN;
      
        % 移动文件处理的起始点。可用于从数据记录的任意点开始信号处理。
        % fseek会跳过指定字节数，到达对应于捕获到的码相位的采样点。
        fseek(fid, ...
              settings.skipNumberOfBytes + channel(channelNr).codePhase-1, ...
              'bof');


        % 获取该PRN号对应的C/A码序列 (1x 采样率，即每个码片一个点)
        caCode = generateCAcode(channel(channelNr).PRN);
        % 将C/A码序列前后各扩展一个码片，便于之后插值生成早、迟码
        caCode = [caCode(1023) caCode caCode(1)];

        %--- 执行各种初始化 ------------------------------

        % 定义NCO的初始码频基准
        codeFreq      = settings.codeFreqBasis;
        % 定义剩余码相位 (单位: 码片)
        remCodePhase  = 0.0;
        % 定义整个跟踪周期使用的载波频率，初始值为捕获到的频率
        carrFreq      = channel(channelNr).acquiredFreq;
        carrFreqBasis = channel(channelNr).acquiredFreq;
        % 定义剩余载波相位
        remCarrPhase  = 0.0;

        % 码跟踪环路参数
        oldCodeNco   = 0.0; % 上一次的码NCO输出
        oldCodeError = 0.0; % 上一次的码误差

        % 载波/Costas环路参数
        oldCarrNco   = 0.0; % 上一次的载波NCO输出
        oldCarrError = 0.0; % 上一次的载波误差

        %=== 对指定的码周期数(毫秒数)进行循环处理 =================
        for loopCnt =  1:codePeriods
          
%% GUI 更新 -------------------------------------------------------------
            % 每50ms更新一次GUI，以确保Matlab界面响应，同时又不过于频繁
            if (rem(loopCnt, 50) == 0)
                try
                    waitbar(loopCnt/codePeriods, ...
                            hwb, ...
                            ['Tracking: Ch ', int2str(channelNr), ...
                            ' of ', int2str(settings.numberOfChannels), ...
                            '; PRN#', int2str(channel(channelNr).PRN), ...
                            '; Completed ',int2str(loopCnt), ...
                            ' of ', int2str(codePeriods), ' msec']);                     
                catch
                    % 如果进度条被关闭，则视为取消操作，退出函数
                    disp('Progress bar closed, exiting...');
                    return
                end
            end

%% 读取下一块数据 ------------------------------------------------          
            % 计算一个码周期(1ms)对应的数据块大小（采样点数）
          
            % 根据当前的码频(可变)和采样率(固定)更新码相位步进
            codePhaseStep = codeFreq / settings.samplingFreq;
          
            % 计算本次迭代需要读取的采样点数
            blksize = ceil((settings.codeLength-remCodePhase) / codePhaseStep);
          
            % 读取相应数量的采样点来进行处理
            [rawSignal, samplesRead] = fread(fid, ...
                                             blksize, settings.dataType);
            rawSignal = rawSignal';  % 转置为行向量
          
            % 如果读取的样本数不足，可能数据已读完，退出
            if (samplesRead ~= blksize)
                disp('Not able to read the specified number of samples  for tracking, exiting!')
                fclose(fid);
                return
            end

%% 设置码相位跟踪信息 -------------------------
            % 生成早码的采样索引
            tcode       = (remCodePhase-earlyLateSpc) : ...
                          codePhaseStep : ...
                          ((blksize-1)*codePhaseStep+remCodePhase-earlyLateSpc);
            tcode2      = ceil(tcode) + 1; % +1是因为caCode数组前面扩展了一位
            earlyCode   = caCode(tcode2);
          
            % 生成迟码的采样索引
            tcode       = (remCodePhase+earlyLateSpc) : ...
                          codePhaseStep : ...
                          ((blksize-1)*codePhaseStep+remCodePhase+earlyLateSpc);
            tcode2      = ceil(tcode) + 1;
            lateCode    = caCode(tcode2);
          
            % 生成即时码的采样索引
            tcode       = remCodePhase : ...
                          codePhaseStep : ...
                          ((blksize-1)*codePhaseStep+remCodePhase);
            tcode2      = ceil(tcode) + 1;
            promptCode  = caCode(tcode2);
          
            % 更新剩余码相位，为下一次迭代做准备 (一个C/A码长度为1023)
            remCodePhase = (tcode(blksize) + codePhaseStep) - 1023.0;

%% 生成用于混频到基带的本地载波 -----------
            % 生成时间轴
            time    = (0:blksize) ./ settings.samplingFreq;
          
            % 计算sin/cos函数的相位参数
            trigarg = ((carrFreq * 2.0 * pi) .* time) + remCarrPhase;
            % 更新剩余载波相位，为下一次迭代做准备
            remCarrPhase = rem(trigarg(blksize+1), (2 * pi));
          
            % 生成用于混频的本地载波 I路(cos) 和 Q路(sin)
            carrCos = cos(trigarg(1:blksize));
            carrSin = sin(trigarg(1:blksize));

%% 生成六个标准的相关累加值 ---------------------------
            % 第一步：将原始信号混频到基带
            % 注意：这里I/Q的定义可能与常规相反，但只要在环路中保持一致即可
            qBasebandSignal = carrCos .* rawSignal; % 通常是Q路
            iBasebandSignal = carrSin .* rawSignal; % 通常是I路

            % 第二步：与早、即时、迟码进行相关（点乘后求和）
            I_E = sum(earlyCode  .* iBasebandSignal);
            Q_E = sum(earlyCode  .* qBasebandSignal);
            I_P = sum(promptCode .* iBasebandSignal);
            Q_P = sum(promptCode .* qBasebandSignal);
            I_L = sum(lateCode   .* iBasebandSignal);
            Q_L = sum(lateCode   .* qBasebandSignal);
          
%% 计算PLL误差并更新载波NCO ----------------------------------

            % 实现载波环路鉴相器 (Costas环反正切鉴相器)
            carrError = atan(Q_P / I_P) / (2.0 * pi);
          
            % 实现二阶载波环路滤波器并生成NCO（数控振荡器）的控制量
            carrNco = oldCarrNco + (tau2carr/tau1carr) * ...
                (carrError - oldCarrError) + carrError * (PDIcarr/tau1carr);
            oldCarrNco   = carrNco;
            oldCarrError = carrError;

            % 根据NCO的输出，更新本地载波频率
            carrFreq = carrFreqBasis + carrNco;

            % 记录更新后的载波频率
            trackResults(channelNr).carrFreq(loopCnt) = carrFreq;

%% 计算DLL误差并更新码NCO -------------------------------------
            % 实现码环路鉴别器（非相干早减迟功率法）
            codeError = (sqrt(I_E * I_E + Q_E * Q_E) - sqrt(I_L * I_L + Q_L * Q_L)) / ...
                (sqrt(I_E * I_E + Q_E * Q_E) + sqrt(I_L * I_L + Q_L * Q_L));
          
            % 实现二阶码环路滤波器并生成NCO的控制量
            codeNco = oldCodeNco + (tau2code/tau1code) * ...
                (codeError - oldCodeError) + codeError * (PDIcode/tau1code);
            oldCodeNco   = codeNco;
            oldCodeError = codeError;
          
            % 根据NCO的输出，更新本地码速率 (注意这里是减号)
            codeFreq = settings.codeFreqBasis - codeNco;
          
            % 记录更新后的码频
            trackResults(channelNr).codeFreq(loopCnt) = codeFreq;

%% 记录各种测量值以用于后处理显示 ----------------------
            % 记录当前文件指针位置，即处理到的样本数
            trackResults(channelNr).absoluteSample(loopCnt) = ftell(fid);

            % 记录环路鉴别器原始输出和滤波后输出
            trackResults(channelNr).dllDiscr(loopCnt)       = codeError;
            trackResults(channelNr).dllDiscrFilt(loopCnt)   = codeNco;
            trackResults(channelNr).pllDiscr(loopCnt)       = carrError;
            trackResults(channelNr).pllDiscrFilt(loopCnt)   = carrNco;

            % 记录6个相关器的I/Q值
            trackResults(channelNr).I_E(loopCnt) = I_E;
            trackResults(channelNr).I_P(loopCnt) = I_P;
            trackResults(channelNr).I_L(loopCnt) = I_L;
            trackResults(channelNr).Q_E(loopCnt) = Q_E;
            trackResults(channelNr).Q_P(loopCnt) = Q_P;
            trackResults(channelNr).Q_L(loopCnt) = Q_L;
        end % for loopCnt (毫秒循环结束)

        % 如果代码能运行到这里，意味着跟踪成功完成了指定的毫秒数
        % 这里只是简单地复制状态，如果实现了失锁检测器，则可以更新此状态
        trackResults(channelNr).status  = channel(channelNr).status;      
      
    end % if a PRN is assigned (通道有效判断结束)
end % for channelNr (通道循环结束)

% 关闭进度条
close(hwb)
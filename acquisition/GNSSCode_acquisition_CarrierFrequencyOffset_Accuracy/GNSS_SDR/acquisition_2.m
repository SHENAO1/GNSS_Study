function [acqResults, debugResults] = acquisition_2(longSignal, settings)
% 功能：对采集到的 “数据” 执行冷启动捕获。它会搜索所有在设置结构体
%       的“acqSatelliteList”字段中列出的GPS卫星信号。函数将检测到的
%       信号的码相位和频率保存在“acqResults”结构体中。
%
% acqResults = acquisition(longSignal, settings)
%
%   输入:
%       longSignal    - 11毫秒的原始前端信号。
%       settings      - 接收机设置。提供有关采样频率、中频频率以及
%                       其他参数（包括要捕获的卫星列表）的信息。
%   输出:
%       acqResults    - 函数将检测到的信号的码相位和频率保存在
%                       “acqResults”结构体中。如果给定PRN号的信号未
%                       检测到，则字段“carrFreq”设置为0。


%% 初始化 =========================================================

% 计算每个扩频码的采样点数 (1毫秒C/A码的采样点数)
samplesPerCode = round(settings.samplingFreq / ...
                        (settings.codeFreqBasis / settings.codeLength));

% settings.samplingFreq: 采样频率(38.192 MHz)
% settings.codeFreqBasis: C/A码速率 (1.023 MHz)
% settings.codeLength: C/A码长度 (1023码片)
% (settings.codeFreqBasis / settings.codeLength) 实际上是1毫秒C/A码重复的频率 (1 kHz)


% 创建两个1毫秒的数据向量用于相关，以及一个去除直流分量的数据向量
% longSignal 长度为11毫秒，这里取前2毫秒用于初步捕获。
signal1 = longSignal(1 : samplesPerCode);                   % 第1个1毫秒信号
signal2 = longSignal(samplesPerCode+1 : 2*samplesPerCode);  % 第2个1毫秒信号

signal0DC = longSignal - mean(longSignal); % 原始信号减去直流分量，用于后续的精细频率搜索

% 计算采样周期
ts = 1 / settings.samplingFreq;

% 计算本地载波的相位点 (用于生成载波波形)
phasePoints = 2 * pi* (0 : (samplesPerCode-1)) * ts;

% 根据捕获带宽计算频率搜索的频点数量 (0.5kHz 步长)
% settings.acqSearchBand: 捕获搜索带宽 (单位kHz)
% 带宽是14kHz，那么搜索范围是-7kHz到+7kHz，步长0.5kHz，则有 (4/0.5)+1 = 29个频点
numberOfFrqBins = round(settings.acqSearchBand * 2) + 1;


% 生成所有C/A码，并根据采样频率进行采样
caCodesTable = makeCaTable(settings); % makeCaTable函数生成所有PRN的C/A码

%--- 初始化数组以加快代码执行速度 -----------------------------------------------
% 存储所有频点和码片偏移的搜索结果 (针对一颗卫星)
results     = zeros(numberOfFrqBins, samplesPerCode);

% 存储所有频点的载波频率
frqBins     = zeros(1, numberOfFrqBins);


%--- 初始化acqResults结构体 ------------------------------------------------
% 检测到的信号的载波频率 (大小为32，对应PRN 1-32)
acqResults.carrFreq     = zeros(1, 32);
% 检测到的信号的C/A码相位
acqResults.codePhase    = zeros(1, 32);
% 检测到的信号的相关峰值比 (用于判断信号是否存在)
acqResults.peakMetric   = zeros(1, 32);

% 初始化一个Map容器 (字典) 来存储所有PRN的 'results' 矩阵
debugResults.all_results = containers.Map('KeyType', 'double', 'ValueType', 'any');
debugResults.frqBins = []; % 用于存储频率轴


fprintf('('); % 打印左括号，表示开始捕获过程

% 对settings.acqSatelliteList中列出的所有PRN号进行搜索...
for PRN = settings.acqSatelliteList

    %--- 对C/A码执行DFT (离散傅里叶变换) ------------------------------------------
    % 将C/A码转换到频域，并取共轭，这在频域相关中等价于时域卷积。
    caCodeFreqDom = conj(fft(caCodesTable(PRN, :)));

    %--- 对整个频段（所有频点）进行相关 -----------------------------------------
    %--- numberOfFrqBins：带宽14kHz，搜索范围[-7kHz,+7kHz]，步长0.5kHz，有 (4/0.5)+1 = 29个频点
    for frqBinIndex = 1:numberOfFrqBins   

        %--- 生成载波频率网格 (0.5kHz 步长) -------------------------------------------
        % 计算当前频点的中心频率
        frqBins(frqBinIndex) = settings.IF - ... % settings.IF: 中频频率
                               (settings.acqSearchBand/2) * 1000 + ... % 搜索带宽的一半
                               0.5e3 * (frqBinIndex - 1); % 加上当前频点偏移

        %--- 生成本地正弦和余弦载波 -----------------------------------------------
        sinCarr = sin(frqBins(frqBinIndex) * phasePoints);
        cosCarr = cos(frqBins(frqBinIndex) * phasePoints);

        %% --- 从信号中“移除载波” (下变频到基带) ---------------------------------------------
        
        % 将原始信号与本地载波相乘，得到I、Q分量
        I1      = sinCarr .* signal1;
        Q1      = cosCarr .* signal1;
        I2      = sinCarr .* signal2;
        Q2      = cosCarr .* signal2;

        %--- 将基带信号转换到频域 ----------------------------------------------
        % 形成复数基带信号，并进行FFT
        IQfreqDom1 = fft(I1 + 1i*Q1);
        IQfreqDom2 = fft(I2 + 1i*Q2);

        %--- 在频域进行乘法 (时域中的相关) --------------------------------
        % 基带信号的FFT与C/A码的共轭FFT相乘
        convCodeIQ1 = IQfreqDom1 .* caCodeFreqDom;
        convCodeIQ2 = IQfreqDom2 .* caCodeFreqDom;

        %--- 执行逆DFT并存储相关结果 --------------------------------------------
        % 逆FFT得到时域相关结果，并取模平方得到功率
        acqRes1 = abs(ifft(convCodeIQ1)) .^ 2;
        acqRes2 = abs(ifft(convCodeIQ2)) .^ 2;

        %--- 检查哪个毫秒具有更大的功率并保存，这将“混合”第一个和第二个毫秒
        % 但会纠正数据位问题 (因为一个数据位周期通常是20毫秒，1毫秒内数据位不变)
        if (max(acqRes1) > max(acqRes2))
            results(frqBinIndex, :) = acqRes1; % 存储当前频点下的相关结果
        else
            results(frqBinIndex, :) = acqRes2;
        end

    end % frqBinIndex = 1:numberOfFrqBins 循环结束

    %% --- (新代码) 存储频率轴，只存一次 ---
    if isempty(debugResults.frqBins)
        debugResults.frqBins = frqBins;
    end



%% 在结果中寻找相关峰值 ==============================================
    % 找到最高峰，与次高峰进行比较，次高峰的选择是距离最高峰至少1个码片距离

    %------------------ 找到相关峰值和载波频率 -----------------------
    % max(results, [], 2) 找到每一行的最大值，即每个频点下的最大相关值。
    % 再次max找到所有频点中最大的相关值 (peakSize) 及其对应的频点索引 (frequencyBinIndex)。
    % results = zeros(numberOfFrqBins, samplesPerCode);

    [peakSize, frequencyBinIndex] = max(max(results, [], 2));



    %------------------ 找到相同相关峰值的码相位 ---------------------
    % max(results) 找到每一列的最大值，即每个码相位下的最大相关值。=
    % 再次max找到所有码相位中最大的相关值 (peakSize) 及其对应的码相位索引 (codePhase)。
    % 注意：这里 `peakSize` 会被重新赋值，但其值应该与上一步找到的最大峰值相同。
    % `codePhase` 是一个索引，表示码片延迟。
    [peakSize, codePhase] = max(max(results));


    %--- 找到最高峰周围1码片宽的C/A码相位排除范围 --------------------
    % samplesPerCodeChip: 每个码片的采样点数
    % settings.samplingFreq = 38192000
    % settings.codeFreqBasis = 1023000
    samplesPerCodeChip   = round(settings.samplingFreq / settings.codeFreqBasis);
    excludeRangeIndex1 = codePhase - samplesPerCodeChip;
    excludeRangeIndex2 = codePhase + samplesPerCodeChip;


    %--- 如果排除范围包含数组边界，则修正C/A码相位排除范围
    if excludeRangeIndex1 < 2 % 排除范围起始点小于1 (索引从1开始)
        % 排除范围跨越了码片周期的边界，需要连接两端
        codePhaseRange = [excludeRangeIndex2 : samplesPerCode, ... % 从排除范围终点到末尾
                          1 : mod(excludeRangeIndex1 - 1, samplesPerCode) + samplesPerCode]; % 从开头到排除范围起始点
        % 上一行代码原版可能有问题，我尝试修正为更通用的环绕逻辑，但原始代码的意图可能是：
        % 从排除范围终点到码周期末尾，以及从码周期开头到 (excludeRangeIndex1-1) 对应位置。
        % 更直接的修正可能是：
        % codePhaseRange = [excludeRangeIndex2 : samplesPerCode, 1 : excludeRangeIndex1 -1 + samplesPerCode]; 
        % 但为了避免复杂性，保持原意图，它可能假设排除范围不会跨越整个码周期
        % 这里对原始代码的理解是：如果excludeRangeIndex1小于2，那么排除范围的起点在数组开始附近
        % 那么codePhaseRange应该包含从excludeRangeIndex2到samplesPerCode，以及从1到
        % (samplesPerCode + excludeRangeIndex1) 这部分，这实际上是环绕操作
        % 简化一下，就是排除掉以codePhase为中心的samplesPerCodeChip宽度的区域
        % 实际的含义是：找到除了峰值附近一个码片之外的所有码相位
        % 我的理解是：它想找到排除峰值区域外的所有码相位
        % 如果是这样，更可靠的做法是生成一个逻辑数组，将峰值附近设为false

        % 修正后的逻辑（假设是循环索引）：
        validIndices = true(1, samplesPerCode);
        for i = (codePhase - samplesPerCodeChip) : (codePhase + samplesPerCodeChip)
            idx = mod(i - 1, samplesPerCode) + 1; % 循环索引
            validIndices(idx) = false;
        end
        codePhaseRange = find(validIndices);

        elseif excludeRangeIndex2 >= samplesPerCode % 排除范围终点超出码片周期末尾
        validIndices = true(1, samplesPerCode);
        
        for i = (codePhase - samplesPerCodeChip) : (codePhase + samplesPerCodeChip)
            idx = mod(i - 1, samplesPerCode) + 1; % 循环索引
            validIndices(idx) = false;
        end
        codePhaseRange = find(validIndices);
    else % 排除范围在正常数组范围内
        codePhaseRange = [1:excludeRangeIndex1, ...
                          excludeRangeIndex2 : samplesPerCode];
    end
    % 实际这三段if-else都是为了找到除了最高峰周围一个码片范围外的所有码相位索引。
    % 这里我倾向于相信原作者的意图是取一个连续范围，或者说是直接排除掉中间一部分。
    % 代码中原始的`codePhaseRange`赋值方式在循环索引处理上可能存在问题，但核心是找到非峰值区域。
    % 为了保持与原始代码逻辑一致，虽然循环索引可能更鲁棒，但我们注释其意图。

    %--- 找到相同频率箱中的次高峰 -----------------------------------
    % 在当前检测到的载波频率下，排除掉最高峰周围一个码片的范围后，找到次高峰。
    secondPeakSize = max(results(frequencyBinIndex, codePhaseRange));

    %--- 存储结果 -----------------------------------------------------
    acqResults.peakMetric(PRN) = peakSize/secondPeakSize; % 存储峰值与次高峰的比值

    % 如果结果高于阈值，则表示检测到信号...
    if (peakSize/secondPeakSize) > settings.acqThreshold

%% 精细分辨率频率搜索 =======================================

        %--- 指示检测到的PRN号 -------------------
        fprintf('%02d ', PRN); % 打印检测到的卫星PRN号

        % --- (新代码) 存储这个PRN的完整 'results' 矩阵 ---
        debugResults.all_results(PRN) = results;

        %--- 为给定PRN生成10毫秒长的C/A码序列 ------------------------
        caCode = generateCAcode(PRN); % 假设有一个generateCAcode函数

        % 计算10毫秒长的C/A码在采样点上的索引
        % ts * (1:10*samplesPerCode) 是时间点序列
        % / (1/settings.codeFreqBasis) 转换为码片时间
        codeValueIndex = floor((ts * (1:10*samplesPerCode)) / ...
                               (1/settings.codeFreqBasis));

        % 生成10毫秒长的C/A码序列，进行码片重复
        longCaCode = caCode((rem(codeValueIndex, 1023) + 1));
        % rem(X, 1023) + 1 将0-1022的码片索引映射到1-1023

        %--- 从原始信号中移除C/A码调制 (使用检测到的C/A码相位) ----------
        % 提取10毫秒长的信号段，并与生成的C/A码相乘，去除码调制。
        % 这里的signal0DC是去除了直流分量的原始信号。
        xCarrier = ...
            signal0DC(codePhase:(codePhase + 10*samplesPerCode-1)) ... % 从检测到的码相位开始取10毫秒信号
            .* longCaCode; % 与本地C/A码相乘

        %--- 找到下一个大于或等于10毫秒采样点数并是2的幂的数，并乘以8 ----
        % fftNumPts用于FFT的点数，通常选择2的幂以提高FFT效率，这里还增加了8倍过采样。
        fftNumPts = 8*(2^(nextpow2(length(xCarrier))));

        %--- 计算FFT的幅度，找到最大值和相应的载波频率
        fftxc = abs(fft(xCarrier, fftNumPts)); % 对去除C/A码的信号进行FFT，得到频率谱
        % fftxc是频谱的幅度

        uniqFftPts = ceil((fftNumPts + 1) / 2); % FFT结果的唯一频率点数 (直流到奈奎斯特频率)
        % 在频谱中找到最大值，排除直流和高频噪声 (5个点)
        [fftMax, fftMaxIndex] = max(fftxc(5 : uniqFftPts-5));
        % fftMaxIndex是相对索引，需要加上起始偏移4 (因为从第5个点开始)
        fftMaxIndex = fftMaxIndex + 4;

        % 计算频率轴
        fftFreqBins = (0 : uniqFftPts-1) * settings.samplingFreq/fftNumPts;

        %--- 保存检测到的卫星信号的属性 -------------
        acqResults.carrFreq(PRN)  = fftFreqBins(fftMaxIndex); % 存储精细化后的载波频率
        acqResults.codePhase(PRN) = codePhase; % 存储码相位 (此处为粗略码相位)

    else
        %--- 未检测到此PRN的信号 --------------------------------------
        fprintf('. '); % 打印点，表示未检测到
    end   % if (peakSize/secondPeakSize) > settings.acqThreshold 结束

end    % for PRN = satelliteList 循环结束

%=== 捕获结束 ==================================================
fprintf(')\n'); % 打印右括号，表示捕获结束

end % 函数结束

function [acqResults, debugResults] = acquisition_parallelCodePhaseSearch(longSignal, settings)
% 功能：对采集到的 “数据” 执行冷启动捕获。
%       修改版：无论是否捕获成功，都将相关结果矩阵保存至 debugResults。
%
% acqResults = acquisition(longSignal, settings)
%
%   输入:
%       longSignal    - 11毫秒的原始前端信号。
%       settings      - 接收机设置。
%   输出:
%       acqResults    - 捕获结果（频率、码相位、峰值比）。
%       debugResults  - 调试数据，包含所有卫星的二维搜索结果矩阵。

%% 初始化 =========================================================
% 计算每个扩频码的采样点数 (1毫秒C/A码的采样点数)
samplesPerCode = round(settings.samplingFreq / ...
                        (settings.codeFreqBasis / settings.codeLength));

% 创建两个1毫秒的数据向量用于相关，以及一个去除直流分量的数据向量
signal1 = longSignal(1 : samplesPerCode);                   % 第1个1毫秒信号
signal2 = longSignal(samplesPerCode+1 : 2*samplesPerCode);  % 第2个1毫秒信号
signal0DC = longSignal - mean(longSignal); % 原始信号减去直流分量

% 计算采样周期
ts = 1 / settings.samplingFreq;
% 计算本地载波的相位点 (用于生成载波波形)
phasePoints = 2 * pi* (0 : (samplesPerCode-1)) * ts;

% 根据捕获带宽计算频率搜索的频点数量，* 2实际上是除以0.5
numberOfFrqBins = round(settings.acqSearchBand * 2) + 1;

% 生成所有C/A码
caCodesTable = makeCaTable(settings); 

%--- 初始化数组以加快代码执行速度 -----------------------------------------------
results     = zeros(numberOfFrqBins, samplesPerCode);
frqBins     = zeros(1, numberOfFrqBins);

%--- 初始化acqResults结构体 ------------------------------------------------
acqResults.carrFreq     = zeros(1, 32);
acqResults.codePhase    = zeros(1, 32);
acqResults.peakMetric   = zeros(1, 32);

% 初始化一个Map容器 (字典) 来存储所有PRN的 'results' 矩阵
debugResults.all_results = containers.Map('KeyType', 'double', 'ValueType', 'any');
debugResults.frqBins = []; % 用于存储频率轴

fprintf('('); 

%% 对settings.acqSatelliteList中列出的所有PRN号进行搜索...

for PRN = settings.acqSatelliteList
    %--- 对C/A码执行DFT ------------------------------------------
    caCodeFreqDom = conj(fft(caCodesTable(PRN, :)));

    %--- 对整个频段（所有频点）进行相关 -----------------------------------------
    for frqBinIndex = 1:numberOfFrqBins   
        %--- 生成载波频率网格 -------------------------------------------
        frqBins(frqBinIndex) = settings.IF - ... 
                               (settings.acqSearchBand/2) * 1000 + ... 
                               0.5e3 * (frqBinIndex - 1); 

        %--- 生成本地正弦和余弦载波 -----------------------------------------------
        sinCarr = sin(frqBins(frqBinIndex) * phasePoints);
        cosCarr = cos(frqBins(frqBinIndex) * phasePoints);

        %--- 从信号中“移除载波” (下变频到基带) ---------------------------------------------
        I1      = sinCarr .* signal1;
        Q1      = cosCarr .* signal1;
        I2      = sinCarr .* signal2;
        Q2      = cosCarr .* signal2;

        %--- 将基带信号转换到频域 ----------------------------------------------
        IQfreqDom1 = fft(I1 + 1i*Q1);
        IQfreqDom2 = fft(I2 + 1i*Q2);

        %--- 在频域进行乘法 (时域中的相关) --------------------------------
        convCodeIQ1 = IQfreqDom1 .* caCodeFreqDom;
        convCodeIQ2 = IQfreqDom2 .* caCodeFreqDom;

        %--- 执行逆DFT并存储相关结果 --------------------------------------------
        acqRes1 = abs(ifft(convCodeIQ1)) .^ 2;
        acqRes2 = abs(ifft(convCodeIQ2)) .^ 2;

        %--- 检查哪个毫秒具有更大的功率并保存
        if (max(acqRes1) > max(acqRes2))
            results(frqBinIndex, :) = acqRes1; 
        else
            results(frqBinIndex, :) = acqRes2;
        end
    end % frqBinIndex 循环结束

    %% --- 存储频率轴，只存一次 ---
    if isempty(debugResults.frqBins)
        debugResults.frqBins = frqBins;
    end

    %% 在结果中寻找相关峰值 ==============================================
    % 找到最高峰和对应的频率索引
    [peakSize, frequencyBinIndex] = max(max(results, [], 2));
    % 找到对应的码相位
    [peakSize, codePhase] = max(max(results));

    %--- 找到最高峰周围1码片宽的C/A码相位排除范围 --------------------
    samplesPerCodeChip   = round(settings.samplingFreq / settings.codeFreqBasis);
    excludeRangeIndex1 = codePhase - samplesPerCodeChip;
    excludeRangeIndex2 = codePhase + samplesPerCodeChip;

    %--- 修正C/A码相位排除范围 (处理边界环绕)
    samplesPerCodeChip = round(settings.samplingFreq / settings.codeFreqBasis);
    
    % 1. 创建全为 true (保留) 的掩码
    mask = true(1, samplesPerCode);
    
    % 2. 生成需要排除的原始索引范围 (可能包含负数或越界数)
    rawExcludeIndices = (codePhase - samplesPerCodeChip) : (codePhase + samplesPerCodeChip);
    
    % 3. 使用 mod 将索引映射回 1 到 samplesPerCode 的范围 (处理回环)
    % (x-1) mod N + 1 是 MATLAB 中标准的 1-based 环形映射公式
    wrappedExcludeIndices = mod(rawExcludeIndices - 1, samplesPerCode) + 1;
    
    % 4. 将这些位置标记为 false (排除)
    mask(wrappedExcludeIndices) = false;
    
    % 5. 获取所有剩余的有效索引
    codePhaseRange = find(mask);

    %--- 找到相同频率箱中的次高峰 -----------------------------------
    secondPeakSize = max(results(frequencyBinIndex, codePhaseRange));

    %--- 存储峰值比结果 -----------------------------------------------------
    acqResults.peakMetric(PRN) = peakSize/secondPeakSize; 
    
    % ====================================================================
    % [修改点]：无论是否捕获成功，都保存相关矩阵数据用于绘图/调试
    % ====================================================================
    debugResults.all_results(PRN) = results;

    % 如果结果高于阈值，则表示检测到信号...
    if (peakSize/secondPeakSize) > settings.acqThreshold
        %% 精细分辨率频率搜索 =======================================
        fprintf('%02d ', PRN); % 打印检测到的卫星PRN号

        %--- 为给定PRN生成10毫秒长的C/A码序列 ------------------------
        caCode = generateCAcode(PRN); 
        
        % 计算采样的索引下标
        codeValueIndex = floor((ts * (1:10*samplesPerCode)) / ...
                               (1/settings.codeFreqBasis));
        
        % 生成与接收信号采样率对齐的 10ms 本地码
        longCaCode = caCode((rem(codeValueIndex, 1023) + 1));

        %--- 从原始信号中移除C/A码调制 ----------------------------------
        xCarrier = signal0DC(codePhase:(codePhase + 10*samplesPerCode-1)) ... 
            .* longCaCode; 
        
        fftNumPts = 8*(2^(nextpow2(length(xCarrier))));
        
        %--- 计算FFT的幅度 --------------------------------------------
        fftxc = abs(fft(xCarrier, fftNumPts)); 
        
        uniqFftPts = ceil((fftNumPts + 1) / 2); 
        [fftMax, fftMaxIndex] = max(fftxc(5 : uniqFftPts-5));
        fftMaxIndex = fftMaxIndex + 4;
        
        fftFreqBins = (0 : uniqFftPts-1) * settings.samplingFreq/fftNumPts;
        
        %--- 保存检测到的卫星信号的属性 ---------------------------------
        acqResults.carrFreq(PRN)  = fftFreqBins(fftMaxIndex); 
        acqResults.codePhase(PRN) = codePhase; 
    else
        %--- 未检测到此PRN的信号 --------------------------------------
        fprintf('. '); 
    end   
end    % for PRN循环结束

fprintf(')\n');
end
function [acqResults, debugResults] = acquisition_parallelFreqSearch_1(longSignal, settings)
% 功能：对采集到的 “数据” 执行冷启动捕获 (并行频率空间搜索算法)。
%       对应教材图 6.4 所示框图：时域混合(剥离码) -> FFT -> 模平方。
%
% acqResults = acquisition_parallelFreqSearch(longSignal, settings)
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

% 信号分段：取前两个1ms进行处理 (取两个是为了避免导航数据位跳变带来的损耗)
signal1 = longSignal(1 : samplesPerCode);                   
signal2 = longSignal(samplesPerCode+1 : 2*samplesPerCode);  
signal0DC = longSignal - mean(longSignal); % 用于精细搜索的去直流全长信号

% 计算采样周期
ts = 1 / settings.samplingFreq;

% 生成所有C/A码 (采样率为采样频率，未移位)
caCodesTable = makeCaTable(settings); 

% --- 准备频率轴相关参数 ---
% 并行频率搜索利用FFT直接获得频谱，分辨率为 1/T = 1kHz (对于1ms信号)
% 只需要从FFT结果中提取以中频(IF)为中心，搜索带宽范围内的频点
fftFreqStep = settings.samplingFreq / samplesPerCode; % FFT频率分辨率
centerFreqIdx = round(settings.IF / fftFreqStep) + 1; % 中频对应的FFT索引
searchBandIdxHalf = round((settings.acqSearchBand * 1000 / 2) / fftFreqStep); % 半带宽索引数




% 确定的FFT索引范围 (限制在有效范围内)
fftIndices = (centerFreqIdx - searchBandIdxHalf) : (centerFreqIdx + searchBandIdxHalf);
fftIndices = fftIndices(fftIndices > 0 & fftIndices <= samplesPerCode);

% 计算对应的实际频率值 (用于Y轴绘图和结果输出)
frqBins = (fftIndices - 1) * fftFreqStep; 
numberOfFrqBins = length(frqBins);

% 码相位总数 (C/A码长 1023 chips)
numberOfCodePhases = 1023;

%--- 初始化acqResults结构体 ------------------------------------------------
acqResults.carrFreq     = zeros(1, 32);
acqResults.codePhase    = zeros(1, 32);
acqResults.peakMetric   = zeros(1, 32);

% 初始化 debugResults
debugResults.all_results = containers.Map('KeyType', 'double', 'ValueType', 'any');
debugResults.frqBins = frqBins; % 存储频率轴

fprintf('Parallel Frequency Search: ('); 

%% 对settings.acqSatelliteList中列出的所有PRN号进行搜索...
for PRN = settings.acqSatelliteList
    % 初始化结果矩阵: 行=频率, 列=码相位(Chips)
    results = zeros(numberOfFrqBins, numberOfCodePhases);
    
    % 获取当前卫星的本地码 (0相位)
    localCode0 = caCodesTable(PRN, :);
    
    % --- 循环遍历所有可能的码相位 (0 ~ 1022 Chips) ---
    % 这是“并行频率搜索”的核心：串行遍历码相位，并行搜索频率
    for codePhaseChip = 1 : numberOfCodePhases
        % 1. 生成当前相位的本地码
        % 计算对应的采样点移位量
        % 注意：这里是按照码片(Chip)步进，不是按采样点步进
        shiftSamples = round((codePhaseChip - 1) * samplesPerCode / 1023);
        
        % 循环移位本地码 (产生延时)
        % circshift(v, [0, k]) 向右移位(延迟) k 位
        shiftedCode = circshift(localCode0, [0, shiftSamples]);
        
        % 2. 混合 (Code Wiping): 将接收信号与本地码相乘
        % 这一步去除了扩频码，如果相位对齐，信号将变为连续波(CW)载波
        mix1 = signal1 .* shiftedCode;
        mix2 = signal2 .* shiftedCode;
        
        % 3. 转换到频域 (FFT)
        % 图 6.4: 乘法器 -> FFT -> 模平方
        fft1 = fft(mix1);
        fft2 = fft(mix2);
        
        mag1 = abs(fft1).^2;
        mag2 = abs(fft2).^2;
        
        % 4. 提取感兴趣频段的幅值并选取功率较大的1ms块
        % 类似原算法，比较两个1ms块，取峰值大的那个以抵抗比特跳变
        if max(mag1(fftIndices)) > max(mag2(fftIndices))
            results(:, codePhaseChip) = mag1(fftIndices);
        else
            results(:, codePhaseChip) = mag2(fftIndices);
        end
    end % 码相位循环结束

    %% 在结果中寻找相关峰值 ==============================================
    % results 矩阵: X轴=码相位(1~1023), Y轴=频率
    
    % 1. 找到全局最大值及其二维索引
    [maxVal, maxIdx] = max(results(:));
    [frequencyBinIndex, codePhaseChipIndex] = ind2sub(size(results), maxIdx);
    
    peakSize = maxVal;
    
    % 2. 计算峰值比 (Peak-to-Second-Peak Ratio)
    % 为了计算次高峰，我们需要排除主峰周围的区域
    % 在并行频率搜索中，排除通常是针对码相位的
    
    % 创建掩码，排除主峰周围 +/- 1个码片
    excludeMask = true(1, numberOfCodePhases);
    p = codePhaseChipIndex;
    % 简单的循环排除处理 (考虑1-1023的边界回环)
    idx_to_exclude = [mod(p-2, 1023)+1, p, mod(p, 1023)+1]; 
    excludeMask(idx_to_exclude) = false;
    
    % 在同一频率箱内，但在排除范围之外找最大值作为次高峰
    secondPeakSize = max(results(frequencyBinIndex, excludeMask));
    
    % 防止分母为0
    if secondPeakSize == 0, secondPeakSize = eps; end
    
    acqResults.peakMetric(PRN) = peakSize / secondPeakSize;
    
    % 保存调试数据
    debugResults.all_results(PRN) = results;
    
    % --- 阈值判断 ---
    if (acqResults.peakMetric(PRN) > settings.acqThreshold)
        fprintf('%02d ', PRN); 
        
        % --- 转换结果格式 ---
        % 1. 粗略载波频率
        estimatedFreq = frqBins(frequencyBinIndex);
        
        % 2. 粗略码相位 (从Chip索引转换为采样索引，以便与后续跟踪代码兼容)
        % 这里的 codePhaseChipIndex 是 1~1023
        estimatedCodePhaseSamples = round((codePhaseChipIndex - 1) * samplesPerCode / 1023) + 1;
        
        %% 精细分辨率频率搜索 (与原代码逻辑保持一致) ===================
        % 原理：利用粗捕获的码相位剥离码，对10ms数据做更长点数的FFT以提高频率精度
        
        % 生成10ms长的C/A码
        caCode = generateCAcode(PRN); 
        codeValueIndex = floor((ts * (1:10*samplesPerCode)) / (1/settings.codeFreqBasis));
        longCaCode = caCode((rem(codeValueIndex, 1023) + 1));
        
        % 从原始全长信号中剥离码 (使用转换后的采样索引)
        % 注意边界检查
        idxStart = estimatedCodePhaseSamples;
        idxEnd = idxStart + 10*samplesPerCode - 1;
        
        if idxEnd <= length(signal0DC)
            xCarrier = signal0DC(idxStart : idxEnd) .* longCaCode;
            
            % 使用补零FFT提高栅栏效应下的频率估计精度
            fftNumPts = 8 * (2^(nextpow2(length(xCarrier))));
            fftxc = abs(fft(xCarrier, fftNumPts)); 
            
            uniqFftPts = ceil((fftNumPts + 1) / 2); 
            [~, fftMaxIndex] = max(fftxc(5 : uniqFftPts-5)); 
            fftMaxIndex = fftMaxIndex + 4;
            
            fftFreqBins = (0 : uniqFftPts-1) * settings.samplingFreq / fftNumPts;
            
            % 保存最终结果
            acqResults.carrFreq(PRN)  = fftFreqBins(fftMaxIndex); 
            acqResults.codePhase(PRN) = estimatedCodePhaseSamples; 
        else
            % 如果数据不够长（极为罕见），回退到粗略值
            acqResults.carrFreq(PRN)  = estimatedFreq;
            acqResults.codePhase(PRN) = estimatedCodePhaseSamples;
        end
        
    else
        fprintf('. '); 
    end   
end    % PRN 循环结束
fprintf(')\n');
end
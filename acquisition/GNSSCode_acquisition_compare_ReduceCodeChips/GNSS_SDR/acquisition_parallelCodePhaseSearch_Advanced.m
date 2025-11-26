function [acqResults, debugResults] = acquisition_parallelCodePhaseSearch_Advanced(longSignal, settings)
% 功能：高级并行码相位捕获，支持 6 种部分相关模式。
%
% 模式支持:
%   1. 'Sequential'       - 顺序截断
%   2. 'Random'           - 随机稀疏
%   3. 'NonLinear'        - 高斯加权
%   4. 'Decimation'       - 均匀降采样
%   5. 'BlockDistributed' - 分块分布式
%   6. 'EdgeOnly'         - 仅保留跳变沿 (高阶抗多径研究)

%% 初始化 ===============================
% ==================================
samplesPerCode = round(settings.samplingFreq / ...
                        (settings.codeFreqBasis / settings.codeLength));

% 每个码片大约对应的采样点数（后面多处要用）
samplesPerCodeChip = round(settings.samplingFreq / settings.codeFreqBasis);

% 取 2ms 数据做并行搜索
signal1 = longSignal(1 : samplesPerCode);                   
signal2 = longSignal(samplesPerCode+1 : 2*samplesPerCode);  

ts = 1 / settings.samplingFreq;
phasePoints = 2 * pi * (0 : (samplesPerCode-1)) * ts;

% 频率搜索 bin 数
numberOfFrqBins = round(settings.acqSearchBand * 2) + 1;

% C/A 码表（每行一个 PRN）
caCodesTable = makeCaTable(settings); 

% 结果矩阵 (freqBin × codePhase)
results     = zeros(numberOfFrqBins, samplesPerCode);
frqBins     = zeros(1, numberOfFrqBins);

acqResults.carrFreq    = zeros(1, 32);
acqResults.codePhase   = zeros(1, 32);
acqResults.peakMetric  = zeros(1, 32);

% ★ 新增：记录"参与相关"的采样点数和码片长度
acqResults.usedSamples = zeros(1, 32);   % 每个 PRN 实际参与的采样点个数
acqResults.usedChips   = zeros(1, 32);   % 换算成的"有效码片长度"

debugResults.all_results = containers.Map('KeyType', 'double', 'ValueType', 'any');
debugResults.frqBins = [];

% 默认参数
if ~isfield(settings, 'partialType'),  settings.partialType  = 'Sequential'; end
if ~isfield(settings, 'partialRatio'), settings.partialRatio = 0.5;         end
ratio = settings.partialRatio;

fprintf('启动研究模式: [%s], 参数=%.2f\n', settings.partialType, ratio);
fprintf('('); 

%% 循环搜索 PRN ==========================================================
for PRN = settings.acqSatelliteList
    
    % =====================================================================
    % 针对当前卫星生成 Mask (部分模式依赖 PRN 码本身)
    % =====================================================================
    maskVector = zeros(1, samplesPerCode);
    fullCode   = caCodesTable(PRN, :); % 获取当前卫星的标准 C/A 码
    
    switch settings.partialType
        case 'Sequential'
            % 从开头开始顺序截断
            validLen = floor(samplesPerCode * ratio);
            maskVector(1:validLen) = 1;
            
        case 'Random'
            % 随机保留若干码片对应采样点
            % rng(PRN); % 可选: 固定种子以可重复
            numKeep = floor(samplesPerCode * ratio);
            randIndices = randperm(samplesPerCode, numKeep);
            maskVector(randIndices) = 1;
            
        case 'NonLinear'
            % 高斯型权重（非二值），中间权重大，两侧较小
            x = linspace(-1, 1, samplesPerCode);
            sigma = ratio; 
            maskVector = exp(- (x.^2) / (2 * sigma^2));
            
        case 'Decimation'
            % 均匀抽样: ratio = 0.2 -> 每5个取1个
            step = round(1 / ratio);
            if step < 1, step = 1; end
            maskVector(1 : step : end) = 1;
            
        case 'BlockDistributed'
            % 把保留的点分成 numBlocks 个块，均匀分布在 1ms 内
            numBlocks = 4;
            totalKeep = floor(samplesPerCode * ratio);
            blkSize   = floor(totalKeep / numBlocks);
            segLen    = floor(samplesPerCode / numBlocks);
            for k = 1:numBlocks
                sIdx = (k-1)*segLen + 1;
                eIdx = min(sIdx + blkSize - 1, samplesPerCode);
                maskVector(sIdx : eIdx) = 1;
            end
            
        case 'EdgeOnly'
            % 仅保留 C/A 码的跳变沿附近
            % 1. 计算码片跳变 (差分)
            codeDiff = [0, diff(fullCode)] ~= 0;
            % 2. 确定边缘宽度 (Window)，由 ratio 控制
            winSize = max(1, round(10 * ratio)); % 系数10可调
            % 3. 膨胀边缘
            maskVector = double(codeDiff);
            if winSize > 1
                maskVector = conv(maskVector, ones(1, winSize), 'same');
            end
            maskVector(maskVector > 0) = 1;
            
        otherwise
            % 默认：全码参与相关（相当于普通捕获）
            maskVector(:) = 1;
    end
    
    % === 统计当前 PRN 实际参与相关的"有效样本数 / 码片长度" =================
    % 非零元素都视为"有效参与相关"
    numActiveSamples = sum(maskVector ~= 0);
    chipCountUsed    = numActiveSamples / samplesPerCodeChip;
    
    acqResults.usedSamples(PRN) = numActiveSamples;
    acqResults.usedChips(PRN)   = chipCountUsed;
    
    % === 应用 Mask 并转换到频域 =========================================
    weightedCode   = fullCode .* maskVector;
    caCodeFreqDom  = conj(fft(weightedCode));
    
    % =====================================================================
    % 下面是标准的并行频率搜索流程
    % =====================================================================
    for frqBinIndex = 1:numberOfFrqBins   
        % 以 IF 为中心，步进 0.5 kHz 搜索
        frqBins(frqBinIndex) = settings.IF ...
                             - (settings.acqSearchBand/2) * 1000 ...
                             + 0.5e3 * (frqBinIndex - 1); 
        
        sinCarr = sin(frqBins(frqBinIndex) * phasePoints);
        cosCarr = cos(frqBins(frqBinIndex) * phasePoints);
        
        I1 = sinCarr .* signal1; 
        Q1 = cosCarr .* signal1;
        I2 = sinCarr .* signal2; 
        Q2 = cosCarr .* signal2;
        
        IQfreqDom1 = fft(I1 + 1i*Q1);
        IQfreqDom2 = fft(I2 + 1i*Q2);
        
        convCodeIQ1 = IQfreqDom1 .* caCodeFreqDom; 
        convCodeIQ2 = IQfreqDom2 .* caCodeFreqDom;
        
        acqRes1 = abs(ifft(convCodeIQ1)) .^ 2;
        acqRes2 = abs(ifft(convCodeIQ2)) .^ 2;
        
        % 取两个 1ms 中较强的那个
        if (max(acqRes1) > max(acqRes2))
            results(frqBinIndex, :) = acqRes1; 
        else
            results(frqBinIndex, :) = acqRes2;
        end
    end 
    
    % 只在第一次 PRN 时记录 frqBins
    if isempty(debugResults.frqBins)
        debugResults.frqBins = frqBins;
    end
    
    % === 正确寻找"全局峰值"及其频率 bin / 码相位 =======================
    [peakSize, ind] = max(results(:));              % 全局最大值
    [frequencyBinIndex, codePhase] = ind2sub(size(results), ind);
    
    % === 计算第二峰值（排除主峰附近一个码片宽度） ======================
    mask = true(1, samplesPerCode);
    rawExcludeIndices = (codePhase - samplesPerCodeChip) : (codePhase + samplesPerCodeChip);
    wrappedExcludeIndices = mod(rawExcludeIndices - 1, samplesPerCode) + 1;
    mask(wrappedExcludeIndices) = false;
    codePhaseRange = find(mask);
    
    secondPeakSize = max(results(frequencyBinIndex, codePhaseRange));
    peakMetric = peakSize / secondPeakSize;

    acqResults.peakMetric(PRN) = peakMetric; 
    debugResults.all_results(PRN) = results;
    
    % === 根据阈值判断是否捕获成功 =======================================
    if peakMetric > settings.acqThreshold
        fprintf('%02d ', PRN); 
        acqResults.carrFreq(PRN)  = frqBins(frequencyBinIndex); 
        acqResults.codePhase(PRN) = codePhase; 
    else
        fprintf('. '); 
    end   
end    

fprintf(')\n');

%% === 在当前阈值下，汇总打印"成功捕获的卫星及其码相位" ==================

successPRNs = find(acqResults.carrFreq ~= 0);   % 也可用 acqResults.peakMetric > 阈值

if isempty(successPRNs)
    fprintf('在当前阈值 settings.acqThreshold = %.2f 下，没有卫星被成功捕获。\n', ...
            settings.acqThreshold);
else
    fprintf('\n在当前阈值 settings.acqThreshold = %.2f 下，捕获成功的卫星码相位如下：\n', ...
            settings.acqThreshold);
    fprintf(' PRN | codePhase(samples) | codePhase(chips, ~) | usedChips | usedSamples\n');
    fprintf('--------------------------------------------------------------------------\n');
    for k = 1:length(successPRNs)
        prn  = successPRNs(k);
        cp_s = acqResults.codePhase(prn);               % 样点索引
        cp_c = cp_s / samplesPerCodeChip;               % 约对应第几个码片
        
        uS = acqResults.usedSamples(prn);               % 实际参与相关的采样点数
        uC = acqResults.usedChips(prn);                 % 换算成的"有效码片长度"
        
        fprintf(' %3d | %8d          | %8.2f chips   | %8.2f | %6d samples\n', ...
                prn, cp_s, cp_c, uC, uS);
    end
end

end

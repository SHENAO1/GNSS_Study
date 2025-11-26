function [acqResults, debugResults] = acquisition_GPU_Optimized(longSignal, settings, caCodesTable_Input)
% acquisition_GPU_Optimized
% 针对 RTX 5060 优化的捕获函数，支持 gpuArray 输入
% 
% 输入:
%   longSignal: 信号数据 (推荐传入 gpuArray)
%   settings:   设置结构体
%   caCodesTable_Input: (可选) 预先生成的码表 (推荐传入 gpuArray)

%% 初始化
samplesPerCode = round(settings.samplingFreq / (settings.codeFreqBasis / settings.codeLength));
samplesPerCodeChip = round(settings.samplingFreq / settings.codeFreqBasis);

% 截取 2ms 数据
% 如果 longSignal 是 gpuArray，这里 signal1/2 自动也是 gpuArray
signal1 = longSignal(1 : samplesPerCode);                   
signal2 = longSignal(samplesPerCode+1 : 2*samplesPerCode);  

ts = 1 / settings.samplingFreq;
% 创建相位点，确保类型与 input 信号一致 (gpuArray)
phasePoints = (0 : (samplesPerCode-1)) * ts * 2 * pi;
if isa(longSignal, 'gpuArray')
    phasePoints = gpuArray(phasePoints);
end

numberOfFrqBins = round(settings.acqSearchBand * 2) + 1;

% 使用预生成的码表，如果没有提供则现场生成
if nargin < 3
    caCodesTable = makeCaTable(settings);
    if isa(longSignal, 'gpuArray')
        caCodesTable = gpuArray(caCodesTable);
    end
else
    caCodesTable = caCodesTable_Input;
end

% --- 关键优化：结果矩阵初始化 ---
% 使用 'like' 语法，确保 results 在显存中分配，而不是在 CPU 分配后再拷贝
results = zeros(numberOfFrqBins, samplesPerCode, 'like', longSignal);
frqBins = zeros(1, numberOfFrqBins, 'like', longSignal);

% 准备输出结构 (先存在 GPU 上，最后是否 gather 由外部决定，或者保持 GPU 状态)
% 为了方便后续逻辑，这里可以先用 CPU 数组存最终标量结果，因为结果很小
acqResults.carrFreq    = zeros(1, 32);
acqResults.codePhase   = zeros(1, 32);
acqResults.peakMetric  = zeros(1, 32);
debugResults = []; % GPU 模式下为了速度，默认不保存庞大的 debug 矩阵

ratio = settings.partialRatio;

%% 循环 PRN
for PRN = settings.acqSatelliteList
    
    % ================= Mask 生成 (在 GPU 上进行) =================
    % 为了蒙特卡洛速度，这里直接利用 GPU 的随机数生成器
    fullCode = caCodesTable(PRN, :);
    
    % 初始化 Mask (在显存中)
    maskVector = zeros(1, samplesPerCode, 'like', longSignal);
    
    switch settings.partialType
        case 'Sequential'
            validLen = floor(samplesPerCode * ratio);
            maskVector(1:validLen) = 1;
            
        case 'Random'
            % randperm 在 GPU 上可能不支持或者慢，可以用 sort(rand) 替代
            numKeep = floor(samplesPerCode * ratio);
            if isa(longSignal, 'gpuArray')
                % GPU 高效随机掩码生成法:
                % 生成随机数 -> 排序获取索引 -> 设置为1
                [~, idx] = sort(rand(1, samplesPerCode, 'gpuArray'));
                maskVector(idx(1:numKeep)) = 1;
            else
                randIndices = randperm(samplesPerCode, numKeep);
                maskVector(randIndices) = 1;
            end
            
        case 'NonLinear'
            % GPU 上直接支持 linspace 和 exp
            x = linspace(-1, 1, samplesPerCode);
            if isa(longSignal, 'gpuArray'), x = gpuArray(x); end
            sigma = ratio; 
            maskVector = exp(- (x.^2) / (2 * sigma^2));
            
        case 'Decimation'
            step = round(1 / ratio);
            if step < 1, step = 1; end
            maskVector(1 : step : end) = 1;
            
        otherwise % EdgeOnly 等复杂模式略，默认全1
            maskVector(:) = 1;
    end
    
    % 频域转换 (GPU FFT)
    weightedCode   = fullCode .* maskVector;
    caCodeFreqDom  = conj(fft(weightedCode));
    
    % ================= 频率搜索 (GPU 并行计算) =================
    % 这一步是计算量最大的，GPU 加速效果最明显
    
    % 预先计算所有频率
    frqSteps = (0 : numberOfFrqBins-1) * 0.5e3;
    baseFreq = settings.IF - (settings.acqSearchBand/2) * 1000;
    frqBins  = baseFreq + frqSteps;
    
    % 注意：如果显存足够大 (5060有8G/16G)，可以将频率循环也向量化
    % 但为了代码稳健性，保留频率循环，内部做 FFT
    for frqBinIndex = 1:numberOfFrqBins
        currFreq = frqBins(frqBinIndex);
        
        % sin/cos 在 GPU 上极快
        sinCarr = sin(currFreq * phasePoints);
        cosCarr = cos(currFreq * phasePoints);
        
        % 混频
        I1 = sinCarr .* signal1; Q1 = cosCarr .* signal1;
        I2 = sinCarr .* signal2; Q2 = cosCarr .* signal2;
        
        % FFT
        IQfreqDom1 = fft(I1 + 1i*Q1);
        IQfreqDom2 = fft(I2 + 1i*Q2);
        
        % 卷积
        convCodeIQ1 = IQfreqDom1 .* caCodeFreqDom;
        convCodeIQ2 = IQfreqDom2 .* caCodeFreqDom;
        
        % IFFT & 模方
        acqRes1 = abs(ifft(convCodeIQ1)) .^ 2;
        acqRes2 = abs(ifft(convCodeIQ2)) .^ 2;
        
        if (max(acqRes1) > max(acqRes2))
            results(frqBinIndex, :) = acqRes1;
        else
            results(frqBinIndex, :) = acqRes2;
        end
    end
    
    % ================= 峰值查找 (GPU max) =================
    [peakSize, ind] = max(results(:)); 
    % 此时 peakSize 和 ind 还是 gpuArray，不要急着 gather
    
    % ind2sub 在 GPU 上可能不支持，需要转回 CPU 算索引，或者手动算
    % 为了简单，这里 gather 几个标量消耗很小
    [frequencyBinIndex, codePhase] = ind2sub(size(results), gather(ind));
    
    % 计算 Peak Metric (次峰值)
    % 这里可以做简单的掩码操作
    % 将主峰附近置零，再求 max
    tempResults = results(frequencyBinIndex, :); % 这一行取出来
    
    % 简单的次峰查找逻辑
    samplesPerChip = round(settings.samplingFreq / settings.codeFreqBasis);
    excludeRange = max(1, codePhase-samplesPerChip) : min(samplesPerCode, codePhase+samplesPerChip);
    
    % 在 GPU 上把主峰附近挖掉
    tempResults(excludeRange) = 0; 
    secondPeakSize = max(tempResults);
    
    peakMetric = peakSize / secondPeakSize;
    
    % 保存结果 (Gather 回 CPU 数组)
    acqResults.carrFreq(PRN)   = gather(frqBins(frequencyBinIndex));
    acqResults.codePhase(PRN)  = gather(codePhase);
    acqResults.peakMetric(PRN) = gather(peakMetric);
    
end
end
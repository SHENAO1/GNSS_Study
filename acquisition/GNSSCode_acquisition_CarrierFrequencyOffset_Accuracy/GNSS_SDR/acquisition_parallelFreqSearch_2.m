function [acqResults, debugResults] = acquisition_parallelFreqSearch_HalfChip_8x(longSignal, settings)
% 功能：并行频率搜索 (0.5码片步进 + 8倍FFT补零 极致灵敏度版)
% 
% 更改记录：
%   - 步进：0.5 Chip (2046次搜索)
%   - FFT：8倍补零 (Zero Padding)，频率分辨率极大提高，消除栅栏效应
%
%% 初始化 =========================================================
samplesPerCode = round(settings.samplingFreq / ...
                        (settings.codeFreqBasis / settings.codeLength));
signal1 = longSignal(1 : samplesPerCode);                   
signal2 = longSignal(samplesPerCode+1 : 2*samplesPerCode);  
signal0DC = longSignal - mean(longSignal); 
ts = 1 / settings.samplingFreq;
caCodesTable = makeCaTable(settings); 

% === [修改] FFT设置：改为 8 倍补零 ===
% 原始分辨率 ~1kHz。
% 8倍补零后，分辨率 ~125Hz。栅栏效应损耗 < 0.05 dB。
fftNumPts = 8 * samplesPerCode; 
fftFreqStep = settings.samplingFreq / fftNumPts; 

% 计算IF对应的中心索引
centerFreqIdx = round(settings.IF / fftFreqStep) + 1; 
% 计算搜索带宽覆盖的索引范围
searchBandIdxHalf = round((settings.acqSearchBand * 1000 / 2) / fftFreqStep); 

fftIndices = (centerFreqIdx - searchBandIdxHalf) : (centerFreqIdx + searchBandIdxHalf);
% 确保索引不越界
fftIndices = fftIndices(fftIndices > 0 & fftIndices <= fftNumPts);

% 生成频率轴
frqBins = (fftIndices - 1) * fftFreqStep; 
numberOfFrqBins = length(frqBins);

% 0.5 码片步进
numberOfSteps = 1023 * 2; 

% 结果容器初始化
acqResults.carrFreq     = zeros(1, 32);
acqResults.codePhase    = zeros(1, 32);
acqResults.peakMetric   = zeros(1, 32);
debugResults.all_results = containers.Map('KeyType', 'double', 'ValueType', 'any');
debugResults.frqBins = frqBins;

fprintf('Parallel Freq Search (0.5 Chip + 8x ZeroPad): ('); 

%% 主循环
for PRN = settings.acqSatelliteList
    % 结果矩阵：行是频率(细分后)，列是码相位
    results = zeros(numberOfFrqBins, numberOfSteps);
    localCode0 = caCodesTable(PRN, :);
    
    % === 搜索循环 ===
    for stepIndex = 1 : numberOfSteps
        % 计算移位
        currentCodePhaseChips = (stepIndex - 1) * 0.5;
        shiftSamples = round(currentCodePhaseChips * samplesPerCode / 1023);
        
        shiftedCode = circshift(localCode0, [0, shiftSamples]);
        
        mix1 = signal1 .* shiftedCode;
        mix2 = signal2 .* shiftedCode;
        
        % === [关键] 8倍长度的 FFT ===
        fft1 = fft(mix1, fftNumPts);
        fft2 = fft(mix2, fftNumPts);
        
        mag1 = abs(fft1).^2;
        mag2 = abs(fft2).^2;
        
        % 提取搜索带宽内的能量
        if max(mag1(fftIndices)) > max(mag2(fftIndices))
            results(:, stepIndex) = mag1(fftIndices);
        else
            results(:, stepIndex) = mag2(fftIndices);
        end
    end 
    
    % === 峰值检测 ===
    [maxVal, maxIdx] = max(results(:));
    [frequencyBinIndex, stepIndexMax] = ind2sub(size(results), maxIdx);
    
    peakSize = maxVal;
    
    % === 排除范围处理 ===
    excludeMask = true(1, numberOfSteps);
    p = stepIndexMax;
    idx_to_exclude = p + (-2:2); 
    idx_to_exclude = mod(idx_to_exclude - 1, numberOfSteps) + 1;
    excludeMask(idx_to_exclude) = false;
    
    secondPeakSize = max(results(frequencyBinIndex, excludeMask));
    if secondPeakSize == 0, secondPeakSize = eps; end
    
    acqResults.peakMetric(PRN) = peakSize / secondPeakSize;
    debugResults.all_results(PRN) = results; 
    
    if (acqResults.peakMetric(PRN) > settings.acqThreshold)
        fprintf('%02d ', PRN); 
        
        coarseFreq = frqBins(frequencyBinIndex);
        
        % 恢复粗略码相位
        coarseCodePhaseChips = (stepIndexMax - 1) * 0.5;
        coarseCodePhaseSamples = round(coarseCodePhaseChips * samplesPerCode / 1023) + 1;
        
        %% === 局部精细化 (Local Refinement) ===
        timeAxis = (0 : samplesPerCode-1) * ts;
        carrSig = exp(-1i * 2 * pi * coarseFreq * timeAxis); 
        basebandSig = signal1 .* carrSig; 
        
        samplesPerChip = settings.samplingFreq / settings.codeFreqBasis;
        rangeWindow = ceil(1.0 * samplesPerChip); 
        
        searchIndices = (coarseCodePhaseSamples - rangeWindow) : (coarseCodePhaseSamples + rangeWindow);
        searchIndicesWrapped = mod(searchIndices - 1, samplesPerCode) + 1;
        
        localCorrelations = zeros(1, length(searchIndices));
        
        for i = 1:length(searchIndices)
            shiftAmt = searchIndicesWrapped(i) - 1; 
            shiftedLocalCode = circshift(localCode0, [0, shiftAmt]);
            localCorrelations(i) = abs(sum(basebandSig .* shiftedLocalCode));
        end
        
        [~, bestLocalIdx] = max(localCorrelations);
        refinedCodePhaseSamples = searchIndicesWrapped(bestLocalIdx);
        
        %% === 精细频率搜索 (10ms FFT) ===
        caCode = generateCAcode(PRN); 
        codeValueIndex = floor((ts * (1:10*samplesPerCode)) / (1/settings.codeFreqBasis));
        longCaCode = caCode((rem(codeValueIndex, 1023) + 1));
        
        idxStart = refinedCodePhaseSamples;
        idxEnd = idxStart + 10*samplesPerCode - 1;
        
        if idxEnd <= length(signal0DC)
            indices_10ms = mod((idxStart:idxEnd) - 1, length(signal0DC)) + 1;
            signalSegment = signal0DC(indices_10ms);
            xCarrier = signalSegment .* longCaCode;
            
            fftNumPtsFine = 8 * (2^(nextpow2(length(xCarrier))));
            fftxc = abs(fft(xCarrier, fftNumPtsFine)); 
            
            uniqFftPts = ceil((fftNumPtsFine + 1) / 2); 
            [~, fftMaxIndex] = max(fftxc(5 : uniqFftPts-5)); 
            fftMaxIndex = fftMaxIndex + 4;
            fftFreqBinsFine = (0 : uniqFftPts-1) * settings.samplingFreq / fftNumPtsFine;
            
            acqResults.carrFreq(PRN)  = fftFreqBinsFine(fftMaxIndex); 
            acqResults.codePhase(PRN) = refinedCodePhaseSamples; 
        else
            acqResults.carrFreq(PRN)  = coarseFreq;
            acqResults.codePhase(PRN) = refinedCodePhaseSamples;
        end
        
    else
        fprintf('. '); 
    end   
end    
fprintf(')\n');
end
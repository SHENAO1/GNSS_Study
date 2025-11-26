function [acqResults, debugResults, complexity] = acquisition_serial_metrics(longSignal, settings)
% acqResults = acquisition_serial_metrics(longSignal, settings)
%
%   新增输出:
%       complexity - 包含运行时间、理论FLOPs（浮点运算次数）和复杂度量级描述
%

%% 1. 启动计时器和初始化 =================================================
totalTimer = tic; % 记录总时间

% 计算每个扩频码的采样点数 (N)
samplesPerCode = round(settings.samplingFreq / ...
                        (settings.codeFreqBasis / settings.codeLength));
                        
% 准备信号
signal1 = longSignal(1 : samplesPerCode);                 
signal2 = longSignal(samplesPerCode+1 : 2*samplesPerCode);
signal0DC = longSignal - mean(longSignal); 

ts = 1 / settings.samplingFreq;
phasePoints = 2 * pi* (0 : (samplesPerCode-1)) * ts;
numberOfFrqBins = round(settings.acqSearchBand * 2) + 1;


% 生成C/A码表
caCodesTable = makeCaTable(settings); 

% 初始化结果矩阵
results     = zeros(numberOfFrqBins, samplesPerCode);
frqBins     = zeros(1, numberOfFrqBins);


% 初始化输出结构
acqResults.carrFreq     = zeros(1, 32);
acqResults.codePhase    = zeros(1, 32);
acqResults.peakMetric   = zeros(1, 32);
debugResults.all_results = containers.Map('KeyType', 'double', 'ValueType', 'any');
debugResults.frqBins = []; 

%% 2. 复杂度预估计算 (Complexity Estimation) ============================
% 这里的 N 是采样点数，M 是搜索频点数
N = samplesPerCode;
M = numberOfFrqBins;
NumSatellites = length(settings.acqSatelliteList);

% --- 串行搜索复杂度分析 ---
% 内层循环是点积 (Dot Product): N次乘法 + N次加法 = 2N ops
% 码相位循环次数: N 次
% 频率循环次数: M 次
% 卫星数量: S 个
% 还要处理 signal1 和 signal2 两次
%
% 总浮点运算量 (FLOPs) ≈ S * M * N * (2N) * 2(双块) 
estimatedFLOPs = NumSatellites * M * N * (2*N) * 2;

fprintf('======================================================\n');
fprintf('算法复杂度分析 (Theoretical Complexity Analysis)\n');
fprintf('------------------------------------------------------\n');
fprintf('搜索空间尺寸:\n');
fprintf('  - 采样点数 (N):       %d\n', N);
fprintf('  - 频点数量 (M):       %d\n', M);
fprintf('  - 待搜卫星数 (S):     %d\n', NumSatellites);
fprintf('------------------------------------------------------\n');
fprintf('计算量预估:\n');
fprintf('  - 复杂度级别:         O(S * M * N^2)\n');
fprintf('  - 预计浮点运算次数:   %.2e FLOPs (非常巨大)\n', estimatedFLOPs);
fprintf('======================================================\n');
fprintf('开始执行串行搜索...\n');


%% 3. 执行搜索循环 =====================================================
% 为了更精确衡量"纯算法"耗时，我们这里再开一个计时器
coreAlgoTimer = tic;

for PRN = settings.acqSatelliteList
    fprintf('PRN %02d: ', PRN);
    caCode = caCodesTable(PRN, :);
    
    for frqBinIndex = 1:numberOfFrqBins   
        if mod(frqBinIndex, 10) == 0, fprintf('.'); end
        
        % 生成载波 & 下变频
        frqBins(frqBinIndex) = settings.IF - (settings.acqSearchBand/2) * 1000 + 0.5e3 * (frqBinIndex - 1); 
        sinCarr = sin(frqBins(frqBinIndex) * phasePoints);
        cosCarr = cos(frqBins(frqBinIndex) * phasePoints);
        
        IQ_base1 = (sinCarr .* signal1) + 1i * (cosCarr .* signal1);
        IQ_base2 = (sinCarr .* signal2) + 1i * (cosCarr .* signal2);


        % === [核心瓶颈] 时域相关 ===
        % 复杂度：O(N^2) 
        for codePhaseIdx = 1:samplesPerCode
            shiftAmount = codePhaseIdx - 1;
            
            % 循环移位
            if shiftAmount == 0
                shiftedCode = caCode;
            else
                shiftedCode = [caCode(N-shiftAmount+1:end), caCode(1:N-shiftAmount)]; % 就是把后面的一段代码截下来，然后放到前面
            end
            
            % 相关运算 (点积) -> 2*N 次运算
            correlation1 = sum(IQ_base1 .* shiftedCode);
            correlation2 = sum(IQ_base2 .* shiftedCode);
            
            results(frqBinIndex, codePhaseIdx) = max(abs(correlation1)^2, abs(correlation2)^2);
        end 
        % =========================
    end 
    fprintf('\n');
    
    % (省略了部分无关的 Peak Finding 代码以节省篇幅，逻辑与前文一致)
    % ... [Peak Finding Code Here] ...
    % ... [Debug Saving Code Here] ...
    
    % --- 简化的结果处理用于演示 ---
    if isempty(debugResults.frqBins), debugResults.frqBins = frqBins; end
    [peakSize, frequencyBinIndex] = max(max(results, [], 2));
    [peakSize, codePhase] = max(max(results));
    debugResults.all_results(PRN) = results;
    
    % 简单的阈值判断 (不做精细搜索以聚焦粗捕获复杂度)
    samplesPerCodeChip = round(settings.samplingFreq / settings.codeFreqBasis);
   
    excludeIndices = mod((codePhase - samplesPerCodeChip : codePhase + samplesPerCodeChip) - 1, samplesPerCode) + 1;
    mask = true(1, samplesPerCode); mask(excludeIndices) = false;
    secondPeak = max(results(frequencyBinIndex, mask));
    acqResults.peakMetric(PRN) = peakSize/secondPeak;
    
    if (peakSize/secondPeak) > settings.acqThreshold
        acqResults.carrFreq(PRN) = frqBins(frequencyBinIndex);
        acqResults.codePhase(PRN) = codePhase;
    end
end

%% 4. 最终统计 =========================================================
elapsedTime = toc(totalTimer);
coreTime = toc(coreAlgoTimer);

% 填充 complexity 结构体
complexity.algorithmType = 'Serial Time Domain (Correlator)';
complexity.bigO_Notation = 'O(M * N^2)';
complexity.samplesN      = N;
complexity.freqBinsM     = M;
complexity.totalFLOPs    = estimatedFLOPs;
complexity.totalTimeSec  = elapsedTime;
complexity.flopsPerSec   = estimatedFLOPs / elapsedTime; % 衡量计算性能

fprintf('======================================================\n');
fprintf('性能统计完成\n');
fprintf('------------------------------------------------------\n');
fprintf('总耗时:             %.4f 秒\n', elapsedTime);
fprintf('核心算法耗时:       %.4f 秒\n', coreTime);
fprintf('平均每颗卫星耗时:   %.4f 秒\n', elapsedTime / NumSatellites);
fprintf('计算吞吐量:         %.2e FLOPs/s\n', complexity.flopsPerSec);
fprintf('======================================================\n');

end
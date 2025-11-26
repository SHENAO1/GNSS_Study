function [acqResults, debugResults] = acquisition_parallelCodePhaseSearch_v2(longSignal, settings)
% =========================================================================
%  功能：GPS L1 C/A 冷启动捕获（并行码相搜索 + 可调载波步长）
%  特点：
%    - 用户可在 settings.acqStep 自定义频率搜索步长 (Hz)
%    - 自动生成频率网格
%    - 保存所有 PRN 的二维相关矩阵 debugResults.all_results
% =========================================================================

%% =============== 一、参数准备 ============================

fs          = settings.samplingFreq;     % 采样率
codeFreq    = settings.codeFreqBasis;    % C/A 码频率 1.023 MHz
codeLength  = settings.codeLength;       % 1023
fIF         = settings.IF;               % 中频
stepHz      = settings.acqStep;          % ★用户可自定义频率步长（Hz）
searchBand  = settings.acqSearchBand*1000; % kHz → Hz

% 每毫秒采样点数
samplesPerCode = round(fs / (codeFreq / codeLength));

% 前两个毫秒
signal1 = longSignal(1 : samplesPerCode);
signal2 = longSignal(samplesPerCode+1 : 2*samplesPerCode);

% 去直流后的长信号（供后面精细频率搜索）
signal0DC = longSignal - mean(longSignal);

% 时间点
ts = 1/fs;
phasePoints = 2*pi*(0:(samplesPerCode-1))*ts;

%% =============== 二、生成频率网格 ============================

% 搜索范围：fIF ± searchBand/2
fMin = fIF - searchBand/2;
fMax = fIF + searchBand/2;

% 自动计算频率 bin 数
frqBins = fMin : stepHz : fMax;
numberOfFrqBins = length(frqBins);

fprintf("频率搜索范围 %.1f Hz ~ %.1f Hz，步长 %d Hz，总 %d 点。\n", ...
    fMin, fMax, stepHz, numberOfFrqBins);

%% =============== 三、生成 C/A 码频域表 ==========================

caCodesTable = makeCaTable(settings);

%% =============== 四、结果存储 =============================

results = zeros(numberOfFrqBins, samplesPerCode);

acqResults.carrFreq   = zeros(1, 32);
acqResults.codePhase  = zeros(1, 32);
acqResults.peakMetric = zeros(1, 32);

debugResults.all_results = containers.Map('KeyType','double','ValueType','any');
debugResults.frqBins = frqBins;

fprintf("(");

%% =============== 五、主循环：对每个 PRN 捕获 ==================

for PRN = settings.acqSatelliteList

    % --------- 1) C/A 码 FFT（共轭） --------------------
    caCodeFreqDom = conj(fft(caCodesTable(PRN, :)));

    % --------- 2) 遍历所有频点 -------------------------
    for fi = 1:numberOfFrqBins

        f = frqBins(fi);

        % 本地载波
        sinCarr = sin(f * phasePoints);
        cosCarr = cos(f * phasePoints);

        % 下变频
        I1 = sinCarr.*signal1;   Q1 = cosCarr.*signal1;
        I2 = sinCarr.*signal2;   Q2 = cosCarr.*signal2;

        % FFT
        IQ1 = fft(I1 + 1i*Q1);
        IQ2 = fft(I2 + 1i*Q2);

        % 频域相关
        acq1 = abs(ifft(IQ1 .* caCodeFreqDom)).^2;
        acq2 = abs(ifft(IQ2 .* caCodeFreqDom)).^2;

        % 选择更强 ms
        if max(acq1) > max(acq2)
            results(fi,:) = acq1;
        else
            results(fi,:) = acq2;
        end
    end

    % 保存 debug
    debugResults.all_results(PRN) = results;

    %% --------- 3) 峰值检测：寻找主峰与次峰 ------------------------

    % 主峰所在频率 bin
    [~, freqBinIdx] = max(max(results,[],2));

    % 主峰所在码相位
    [peakSize, codePhase] = max(max(results));

    % --- 构造 ±1 码片的排除区 ---
    samplesPerChip = round(fs/codeFreq);
    mask = true(1, samplesPerCode);
    rawIdx = (codePhase-samplesPerChip):(codePhase+samplesPerChip);
    rawIdx = mod(rawIdx-1, samplesPerCode)+1;
    mask(rawIdx) = false;

    % 同一频点下的次峰
    secondPeak = max(results(freqBinIdx, mask));

    % 峰值比
    peakMetric = peakSize/secondPeak;
    acqResults.peakMetric(PRN) = peakMetric;

    %% --------- 4) 判决是否通过门限 ------------------------
    if peakMetric < settings.acqThreshold
        fprintf(". ");
        continue;
    end

    fprintf("%02d ", PRN);

    %% --------- 5) 精细频率搜索（10ms FFT） --------------------

    % 生成 10ms 本地码
    ca = generateCAcode(PRN);
    codeIdx = floor((ts*(1:10*samplesPerCode)) / (1/codeFreq));
    longCode = ca(rem(codeIdx,1023)+1);

    % 去码
    x = signal0DC(codePhase : codePhase + 10*samplesPerCode - 1) .* longCode;

    % 高频分辨 FFT
    Nfft = 8 * 2^(nextpow2(length(x)));
    X = abs(fft(x, Nfft));
    uniq = ceil((Nfft+1)/2);

    [~, idx] = max(X(5:uniq-5));
    idx = idx + 4;

    faxis = (0:uniq-1)*fs/Nfft;

    acqResults.carrFreq(PRN) = faxis(idx);
    acqResults.codePhase(PRN) = codePhase;

end

fprintf(")\n");
end

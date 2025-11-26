function plot3DSingle(debugRes, prn, titleText, colorCode)
% 交换轴版本（X=Freq, Y=CodePhase）+ 超大号字体 + 正确 meshgrid

    %% 1. 数据读取
    results  = debugRes.all_results(prn);   % [freqBins × codePhaseSamples]
    freqBins = debugRes.frqBins;            % Hz

    [nFreq, nCode] = size(results);

    % 坐标轴向量
    freqAxis = freqBins / 1e6;              % MHz (length = nFreq)
    codeAxis = 1:nCode;                     % samples (length = nCode)

    %% 2. meshgrid（注意：X 对应 freq，Y 对应 code）
    [FREQ, CODE] = meshgrid(freqAxis, codeAxis);  % size = (nCode × nFreq)

    % Z 必须与 FREQ/CODE 的形状一致 → 转置
    Z = results';     % (nCode × nFreq)

    %% 3. 绘图
    s = surf(FREQ, CODE, Z);
    set(s, 'EdgeColor', 'none', 'FaceColor', 'interp');
    colormap(jet(256));
    axis tight;
    grid on;

    % 更美观的侧视角
    view(45, 25);

    %% 4. 坐标轴标签
    xlabel('Frequency (MHz)',       'FontSize', 18, 'FontWeight', 'bold');
    ylabel('Code Phase (samples)',  'FontSize', 18, 'FontWeight', 'bold');
    zlabel('Correlation Power',     'FontSize', 18, 'FontWeight', 'bold');

    set(gca, 'FontSize', 16, 'LineWidth', 1.8);

    %% 5. 标题
    title(titleText, 'FontSize', 22, 'FontWeight', 'bold', 'Color', colorCode);

    %% 6. 峰值标注（转置后注意 index 变化）
    [peakVal, ind] = max(Z(:));
    [codeIdx, freqIdx] = ind2sub(size(Z), ind);

    peakFreq = freqAxis(freqIdx);
    peakCode = codeAxis(codeIdx);

    hold on;
    plot3(peakFreq, peakCode, peakVal, 'o', ...
        'MarkerSize', 11, ...
        'MarkerFaceColor', colorCode, ...
        'MarkerEdgeColor', 'k');

    peakText = sprintf('Peak = %.3e', peakVal);
    text(peakFreq, peakCode, peakVal * 1.15, ...
        peakText, ...
        'FontSize', 22, 'FontWeight', 'bold', 'Color', colorCode);

    hold off;

end

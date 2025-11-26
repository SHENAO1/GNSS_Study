function plotAcq3DGrid(debugRes, prnList, settings, acqResults, panelTitle)
%PLOTACQ3DGRID  在一个 figure 中以子图方式展示多颗卫星的 3D 捕获结果
%
%   plotAcq3DGrid(debugRes, prnList, settings, acqResults, panelTitle)
%
%   输入：
%       debugRes   - acquisition_parallelCodePhaseSearch_Advanced 的 debugResults
%       prnList    - 要展示的 PRN 向量，如 [3 7 11 22]
%       settings   - settings 结构体，用于显示 partialType / partialRatio
%       acqResults - acquisition_parallelCodePhaseSearch_Advanced 的 acqResults
%                    （用于在命令行打印 codePhase / carrFreq / peakMetric）
%       panelTitle - 整个 figure 的标题（字符串）
%
%   功能：
%       ✓ 自动根据 PRN 数量选择子图布局（最多 3×3 比较舒服）
%       ✓ 每个子图调用 plot3DSingle，标出峰值
%       ✓ 命令行打印每颗星的峰值信息，便于比较不同实验的偏移

    if nargin < 5
        panelTitle = '';
    end

    numPRN = numel(prnList);
    if numPRN == 0
        warning('prnList 为空，未绘制任何图。');
        return;
    end

    %-----------------------------------
    % 1. 自动子图布局（最多 3×3 比较好看）
    %-----------------------------------
    if numPRN <= 3
        nRows = 1; nCols = numPRN;
    elseif numPRN <= 4
        nRows = 2; nCols = 2;
    elseif numPRN <= 6
        nRows = 2; nCols = 3;
    else
        nRows = 3; nCols = 3;   % 最多显示前 9 颗
        prnList = prnList(1:9);
        numPRN  = 9;
        warning('PRN 数量超过 9，仅绘制前 9 颗。');
    end

    %-----------------------------------
    % 2. 新建 figure 并加总标题
    %-----------------------------------
    figure;
    if ~isempty(panelTitle)
        sgtitle(panelTitle, 'FontSize', 16, 'FontWeight', 'bold');
    end

    % 根据 partialType / ratio 再打印一行说明
    if isfield(settings, 'partialType') && isfield(settings, 'partialRatio')
        fprintf('可视化模式: %s, ratio = %.2f, 阈值 = %.2f\n', ...
            settings.partialType, settings.partialRatio, settings.acqThreshold);
    end

    %-----------------------------------
    % 3. 遍历每个 PRN 子图绘制
    %-----------------------------------
    % 几个固定颜色轮换一下，防止全一色
    colorList = {
        [0 0.4470 0.7410], ... % 蓝
        [0.8500 0.3250 0.0980], ... % 橙
        [0.4660 0.6740 0.1880], ... % 绿
        [0.4940 0.1840 0.5560], ... % 紫
        [0.9290 0.6940 0.1250], ... % 黄
        [0.3010 0.7450 0.9330], ... % 青
        [0.6350 0.0780 0.1840], ... % 暗红
        [0 0 0], ...               % 黑
        [0.25 0.25 0.25]           % 深灰
        };

    fprintf('PRN | PeakMetric | CodePhase(samples) | CarrFreq(Hz)\n');
    fprintf('-----------------------------------------------------\n');

    for k = 1:numPRN
        prn = prnList(k);

        subplot(nRows, nCols, k);

        % 每个子图标题：包含 PRN 和 peakMetric（如果有）
        if nargin >= 4 && ~isempty(acqResults)
            pm = acqResults.peakMetric(prn);
            ttl = sprintf('PRN %d, PM=%.2f', prn, pm);
        else
            ttl = sprintf('PRN %d', prn);
        end

        colorIdx = mod(k-1, numel(colorList)) + 1;
        thisColor = colorList{colorIdx};

        plot3DSingle(debugRes, prn, ttl, thisColor);

        % 命令行打印该 PRN 的信息，便于和别的实验对比
        if nargin >= 4 && ~isempty(acqResults)
            fprintf('%3d | %9.3f | %18d | %11.2f\n', ...
                prn, ...
                acqResults.peakMetric(prn), ...
                acqResults.codePhase(prn), ...
                acqResults.carrFreq(prn));
        end
    end

end

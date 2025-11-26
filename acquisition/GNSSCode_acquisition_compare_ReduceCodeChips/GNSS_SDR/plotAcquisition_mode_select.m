function hFig = plotAcquisition_mode_select(acqV1, acqV2, settings)
% plotAcquisition_mode_select
% 用法1（原始）：hFig = plotAcquisition_mode_select(acqResults, settings);
% 用法2（对比）：hFig = plotAcquisition_mode_select(acqV1, acqV2, settings);
%
% - 如果只给 2 个输入：acqV1, settings    -> 只画一个大号条形图
% - 如果给 3 个输入：acqV1, acqV2, settings -> 一个窗口里 1 行 2 图对比

%% -------- 处理输入参数个数 --------
if nargin == 2
    % 调用方式：plotAcquisition_mode_select(acqResults, settings)
    settings = acqV2;
    acqV2    = [];      % 标记：没有第二个结果
elseif nargin == 3
    % 调用方式：plotAcquisition_mode_select(acqV1, acqV2, settings)
    % 什么都不用改
else
    error('用法: plotAcquisition_mode_select(acqResults, settings) 或 plotAcquisition_mode_select(acqV1, acqV2, settings)');
end

%% -------- 创建大图窗 --------
if isempty(acqV2)
    % 只有一个结果：一个子图
    hFig = figure('Color','w','Name','Acquisition Results', ...
                  'Position',[100 100 1700 700]);
    tiledlayout(1,1,'TileSpacing','compact','Padding','compact');
    nexttile;
    plotSingleAcqBar(acqV1, settings, '信号捕获结果');
else
    % 两个结果：一行两图
    hFig = figure('Color','w','Name','Acquisition Comparison', ...
                  'Position',[50 50 2200 800]);   % 超宽窗口
    tiledlayout(1,2,'TileSpacing','compact','Padding','compact');
    
    % 左：V1
    nexttile;
    plotSingleAcqBar(acqV1, settings, 'V1 标准版 (Benchmark)');
    
    % 右：V2
    nexttile;
    plotSingleAcqBar(acqV2, settings, 'V2 改进版 (Enhanced)');
end

end


%% =====================================================================
%                      子函数：画单个条形图
% =====================================================================
function plotSingleAcqBar(acqResults, settings, titleText)

metrics   = acqResults.peakMetric;
PRNs      = 1:32;
threshold = settings.acqThreshold;

%% 基础条形图（未捕获背景）
bar(PRNs, metrics, ...
    'FaceColor',[0.8 0.8 0.92], ...
    'EdgeColor','none', ...
    'BarWidth',0.75);
hold on;
grid on;

%% 绿色已捕获柱
acqIdx = find(metrics > threshold);
if ~isempty(acqIdx)
    bar(PRNs(acqIdx), metrics(acqIdx), ...
        'FaceColor',[0 0.75 0], ...
        'EdgeColor','none');
end

%% 阈值线
yline(threshold, '--r', 'LineWidth', 3);

%% 在绿色柱子上标数值
for k = acqIdx
    text(k, metrics(k)*1.02, sprintf('%.1f', metrics(k)), ...
        'HorizontalAlignment','center', ...
        'VerticalAlignment','bottom', ...
        'FontSize', 22, ...         % 数字也很大
        'Color',[0 0.35 0], ...
        'FontWeight','bold');
end

%% 坐标轴和标题（全部大号）
xlabel('卫星 PRN 号', 'FontSize', 26, 'FontWeight','bold');
ylabel('捕获度量值 (Peak Metric)', 'FontSize', 26, 'FontWeight','bold');
title(titleText, 'FontSize', 30, 'FontWeight','bold');

set(gca, 'FontSize', 22, ...    % 坐标轴刻度字号
         'LineWidth', 1.5, ...
         'XMinorTick','on', ...
         'YMinorTick','on');

legend({'未捕获/噪声', '已捕获信号', '判决阈值'}, ...
       'FontSize', 22, 'Location','best');

xlim([0 33]);
ylim([0, max(metrics)*1.2]);

hold off;
end

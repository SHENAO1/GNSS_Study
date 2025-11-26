function hFig = plotAcquisition(acqResults, settings)
% Function: plotAcquisition
% 功能: 
%   绘制信号捕获结果（捕获度量）的条形图。
%   会自动区分“已捕获”（绿色）和“未捕获”（浅蓝/灰色）的信号，
%   并绘制阈值线。
%
% 用法:
%   hFig = plotAcquisition(acqResults, settings)
%
% 输入:
%   acqResults - 包含 .peakMetric 字段的结构体
%   settings   - 包含 .acqThreshold 字段的设置结构体
% 输出:
%   hFig       - 图形窗口句柄 (用于后续调整位置)

%% 1. 初始化图形窗口 ===================================================
% 创建一个新的图形窗口，并返回句柄 hFig
hFig = figure('Color', 'w', 'Name', 'Acquisition Results');
% 获取坐标轴句柄
hAxes = axes('Parent', hFig);

% 获取关键数据
metrics = acqResults.peakMetric;
threshold = settings.acqThreshold;
PRNs = 1:32;

%% 2. 绘制基础条形图 (所有卫星) =========================================
% 先将所有卫星画成“未捕获”状态的颜色 (浅蓝灰色)
bar(hAxes, PRNs, metrics, 'FaceColor', [0.8 0.8 0.9], 'EdgeColor', 'none');
hold(hAxes, 'on');
grid(hAxes, 'on');

%% 3. 标记已成功捕获的信号 ==============================================
% 逻辑：只有当峰值比超过阈值时，才算捕获成功
acquiredIdx = find(metrics > threshold);

if ~isempty(acquiredIdx)
    % 在原图上叠加绿色的条形图
    bar(hAxes, PRNs(acquiredIdx), metrics(acquiredIdx), ...
        'FaceColor', [0 0.8 0], 'EdgeColor', 'none');
    
    % (可选) 在绿色柱子上方标注具体数值，方便对比两种算法的灵敏度
    for k = 1:length(acquiredIdx)
        idx = acquiredIdx(k);
        val = metrics(idx);
        text(hAxes, idx, val, sprintf('%.1f', val), ...
            'HorizontalAlignment', 'center', ...
            'VerticalAlignment', 'bottom', ...
            'FontSize', 8, 'Color', [0 0.5 0]);
    end
end

%% 4. 绘制阈值线 =======================================================
% 画一条红色的虚线表示判决阈值
yline(hAxes, threshold, '--r', 'LineWidth', 1.5);
% 或者使用 plot 命令兼容旧版本 MATLAB:
% plot(hAxes, [0 33], [threshold threshold], '--r', 'LineWidth', 1.5);

%% 5. 设置图表格式 =====================================================
% 设置坐标轴标签
xlabel(hAxes, '卫星 PRN 号');
ylabel(hAxes, '捕获度量值 (Peak Metric)');
% 标题通常在外部被 title() 覆盖，这里设置一个默认值
title(hAxes, '信号捕获结果');

% 设置坐标轴范围
xlim(hAxes, [0 33]);
% Y轴上限设为最大值的一点点上方，防止柱子顶格
maxY = max([max(metrics), threshold * 1.5]);
ylim(hAxes, [0, maxY * 1.1]);

% 开启X轴次刻度
set(hAxes, 'XMinorTick', 'on');
% 强制显示整数刻度 (如果拥挤可注释掉)
% xticks(hAxes, 1:32);

% 添加图例
legend(hAxes, {'未捕获/噪声', '已捕获信号', '判决阈值'}, ...
       'Location', 'best');

hold(hAxes, 'off');

end
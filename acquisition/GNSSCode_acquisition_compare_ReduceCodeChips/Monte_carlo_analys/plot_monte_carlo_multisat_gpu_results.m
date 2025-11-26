%% plot_monte_carlo_multisat_gpu_results.m
%
% 功能: 读取 'monte_carlo_multisat_gpu_20251126_0843.mat' 并生成出版级论文插图
% 输出: 1. 检测概率曲线 (Pd)
%       2. 相关峰值衰减曲线 (Metric Degradation)
%
% 修改: 全面增大了字号、线宽和标记点大小
%
% 功能: 彻底解决导出图片字体过小的问题
% 方法: 弃用像素单位，改用物理单位 (Centimeters) 锁定布局比例
%
%
% 功能: 解决图例遮挡问题，采用"外置图例" + "宽屏布局"
% 适用: 多条曲线、数据密集的学术插图
%
%
% 功能: 解决图例遮挡 + 全中文注记
% 字体: 统一使用 'Microsoft YaHei' 以确保中文显示完美
%
%
% 功能: 生成三张出版级图表 (含中文注记)
%       1. 捕获成功率
%       2. 归一化峰值衰减 (用于对比衰减趋势)
%       3. 绝对峰值强度 (用于对比真实信噪比余量)
%

clear; close all; clc;

%% 1. 加载数据
fileName = 'monte_carlo_multisat_gpu_20251126_0843.mat';
if ~isfile(fileName)
    error(['找不到文件: ', fileName]);
end
load(fileName); 

numSats = length(groundTruth);
colors = lines(numSats); 
xData = ratioList * 100;

% --- 统一绘图参数 (宽屏布局) ---
figWidth = 28;   % 厘米
figHeight = 14;  % 厘米
baseFontSize = 14; 
lineWidth = 2.0; 
markerSize = 9;
mainFont = 'Microsoft YaHei'; % 中文字体

% 预生成通用图例文字
legendStr = {};
for s = 1:numSats
    legendStr{end+1} = sprintf('卫星 %02d (初始强度: %.1f)', ...
                               groundTruth(s).PRN, groundTruth(s).initMetric);
end


%% ========================================================================
%  图表 1: 成功捕获概率 (Detection Probability)
% ========================================================================
f1 = figure('Units', 'centimeters', 'Position', [2, 2, figWidth, figHeight], ...
            'Color', 'w', 'Name', '检测概率');
t1 = tiledlayout(1, 1, 'Padding', 'compact', 'TileSpacing', 'compact');
ax1 = nexttile(t1);
hold(ax1, 'on'); grid(ax1, 'on'); box(ax1, 'on');

for s = 1:numSats
    plot(ax1, xData, Pd_Matrix(:, s)*100, '-o', ...
        'Color', colors(s,:), 'LineWidth', lineWidth, ...
        'MarkerFaceColor', colors(s,:), 'MarkerEdgeColor', 'w', 'MarkerSize', markerSize);
end

yline(ax1, 90, '--k', '90% 达标线', 'LabelHorizontalAlignment', 'left', ...
      'FontSize', baseFontSize-2, 'FontName', mainFont, 'LineWidth', 1.5);

title(ax1, '多星稀疏捕获鲁棒性分析 (成功率)', 'FontSize', baseFontSize+4, 'FontWeight', 'bold');
xlabel(ax1, '数据使用率 (%)', 'FontSize', baseFontSize+2, 'FontWeight', 'bold');
ylabel(ax1, '成功捕获概率 (%)', 'FontSize', baseFontSize+2, 'FontWeight', 'bold');

set(ax1, 'FontSize', baseFontSize, 'FontName', mainFont, 'LineWidth', 1.5);
xlim(ax1, [0, max(xData)+1]); ylim(ax1, [0, 105]);

% 图例 (外置)
lgd1 = legend(ax1, legendStr, 'Location', 'eastoutside');
title(lgd1, '卫星列表'); lgd1.FontSize = baseFontSize-2; lgd1.FontName = mainFont;


%% ========================================================================
%  图表 2: 归一化峰值衰减 (Normalized Degradation)
%  目的: 对比所有卫星是否遵循同样的物理衰减规律
% ========================================================================
f2 = figure('Units', 'centimeters', 'Position', [2, 18, figWidth, figHeight], ...
            'Color', 'w', 'Name', '归一化衰减');
t2 = tiledlayout(1, 1, 'Padding', 'compact', 'TileSpacing', 'compact');
ax2 = nexttile(t2);
hold(ax2, 'on'); grid(ax2, 'on'); box(ax2, 'on');

for s = 1:numSats
    baseMetric = groundTruth(s).initMetric;
    normMetric = AvgMetric_Matrix(:, s) / baseMetric;
    
    plot(ax2, xData, normMetric, '-s', ...
        'Color', colors(s,:), 'LineWidth', lineWidth, ...
        'MarkerFaceColor', 'w', 'MarkerEdgeColor', colors(s,:), 'MarkerSize', markerSize);
end

% 理论参考线
plot(ax2, [0, max(xData)], [0, 1], ':k', 'LineWidth', 1.5);
text(ax2, max(xData)/2, 0.45, '理论线性趋势', 'FontSize', baseFontSize-2, 'FontName', mainFont);

title(ax2, '相关峰值相对衰减趋势 (归一化)', 'FontSize', baseFontSize+4, 'FontWeight', 'bold');
xlabel(ax2, '数据使用率 (%)', 'FontSize', baseFontSize+2, 'FontWeight', 'bold');
ylabel(ax2, '归一化强度 (比率)', 'FontSize', baseFontSize+2, 'FontWeight', 'bold');

set(ax2, 'FontSize', baseFontSize, 'FontName', mainFont, 'LineWidth', 1.5);
lgd2 = legend(ax2, legendStr, 'Location', 'eastoutside');
title(lgd2, '卫星列表'); lgd2.FontSize = baseFontSize-2; lgd2.FontName = mainFont;


%% ========================================================================
%  图表 3 [新增]: 绝对峰值强度 (Absolute Metric)
%  目的: 展示真实信噪比余量，看看谁最先跌破捕获门限
% ========================================================================
f3 = figure('Units', 'centimeters', 'Position', [5, 10, figWidth, figHeight], ...
            'Color', 'w', 'Name', '绝对峰值强度');
t3 = tiledlayout(1, 1, 'Padding', 'compact', 'TileSpacing', 'compact');
ax3 = nexttile(t3);
hold(ax3, 'on'); grid(ax3, 'on'); box(ax3, 'on');

for s = 1:numSats
    % 直接绘制原始 Metric
    rawMetric = AvgMetric_Matrix(:, s);
    
    plot(ax3, xData, rawMetric, '-^', ...  % 使用三角形标记区分
        'Color', colors(s,:), 'LineWidth', lineWidth, ...
        'MarkerFaceColor', colors(s,:), 'MarkerEdgeColor', 'w', 'MarkerSize', markerSize);
end

% 添加捕获门限参考线 (假设一般门限是 2.0 或 2.5)
yline(ax3, 2.5, '--r', '典型捕获门限 (2.5)', 'LabelHorizontalAlignment', 'left', ...
      'FontSize', baseFontSize-2, 'FontName', mainFont, 'LineWidth', 1.5);

title(ax3, '相关峰值绝对强度 (真实信噪比)', 'FontSize', baseFontSize+4, 'FontWeight', 'bold');
xlabel(ax3, '数据使用率 (%)', 'FontSize', baseFontSize+2, 'FontWeight', 'bold');
ylabel(ax3, '相关峰值 (Ratio)', 'FontSize', baseFontSize+2, 'FontWeight', 'bold');

set(ax3, 'FontSize', baseFontSize, 'FontName', mainFont, 'LineWidth', 1.5);
% 确保 Y 轴从 0 开始，方便看绝对大小
currentYLim = ylim(ax3);
ylim(ax3, [0, currentYLim(2)*1.1]);

lgd3 = legend(ax3, legendStr, 'Location', 'eastoutside');
title(lgd3, '卫星列表'); lgd3.FontSize = baseFontSize-2; lgd3.FontName = mainFont;


%% 4. 保存所有结果
disp('>> 正在保存三张图片...');
exportgraphics(f1, 'Result_1_Pd.png', 'Resolution', 300);
exportgraphics(f2, 'Result_2_Metric_Norm.png', 'Resolution', 300);
exportgraphics(f3, 'Result_3_Metric_Abs.png', 'Resolution', 300);

disp('>> 全部完成！文件已生成:');
disp('   1. Result_1_Pd.png          (成功率)');
disp('   2. Result_2_Metric_Norm.png (相对衰减)');
disp('   3. Result_3_Metric_Abs.png  (绝对强度)');
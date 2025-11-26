%% plot_publication_quality.m
% 终极版：绝对尺寸控制 + 期刊级美化
% 专治"看起来不专业"、"字体比例失调"

clear; close all; clc;

%% 1. 数据准备
dataFileName = 'monte_carlo_results_20251125_2144.mat'; 
if exist(dataFileName, 'file')
    load(dataFileName);
else
    [file, path] = uigetfile('*.mat');
    if isequal(file,0), return; end
    load(fullfile(path, file));
end

%% 2. 核心设置：定义"物理尺寸" (关键步骤)
% 我们不按像素画，而是按厘米画。这样字号(12pt/14pt)才有确切的物理意义。
figWidth = 22;  % 画布宽 22 厘米
figHeight = 20; % 画布高 20 厘米
figure('Units', 'centimeters', 'Position', [5, 5, figWidth, figHeight], ...
       'Color', 'w', 'Name', 'Publication Quality Plot');

% 字体设置 (标准学术风格)
fontNameEn = 'Times New Roman'; % 英文标准
fontNameCn = 'SimSun';          % 中文标准 (宋体) -> 如果没安装，MATLAB会自动回退
fontSizeBase = 12;              % 基础字号
fontSizeLabel = 14;             % 标签字号
fontSizeTitle = 16;             % 标题字号

% 配色方案 (Hex 转 RGB)
colorBlue  = [0/255, 77/255, 133/255];   % 深海蓝
colorRed   = [198/255, 66/255, 33/255];  % 砖红
colorGreen = [89/255, 169/255, 90/255];  % 柔和绿
colorGrey  = [128/255, 128/255, 128/255];

% 布局
t = tiledlayout(2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');

%% === 子图 1: 检测概率 (P_d) ===
ax1 = nexttile;
hold on; box on; grid on;

% 绘制曲线 (加粗线宽，填充标记)
plot(ratioList*100, probDetection*100, '-o', ...
    'Color', colorBlue, 'LineWidth', 2.0, ...
    'MarkerSize', 8, 'MarkerFaceColor', colorBlue, 'MarkerEdgeColor', 'w');

% 参考线 (90%)
yline(90, '--', 'Color', colorGreen, 'LineWidth', 1.5);
% 使用 Text 代替 Label，位置更可控
text(max(ratioList)*100, 92, ' 90% 成功率 (KPI)', ...
    'Color', colorGreen, 'FontName', fontNameCn, 'FontSize', 10, ...
    'VerticalAlignment', 'bottom', 'HorizontalAlignment', 'right', 'FontWeight', 'bold');

% 参考线 (50%)
yline(50, '--', 'Color', [0.8 0.5 0.5], 'LineWidth', 1.5);
text(max(ratioList)*100, 52, ' 50% 临界点', ...
    'Color', [0.8 0.5 0.5], 'FontName', fontNameCn, 'FontSize', 10, ...
    'VerticalAlignment', 'bottom', 'HorizontalAlignment', 'right');

% 坐标轴修饰
ylabel('检测概率 P_d (%)', 'FontName', fontNameCn, 'FontSize', fontSizeLabel);
title(['(a) C/A 码稀疏捕获性能 (PRN ', num2str(targetPRN), ')'], ...
      'FontName', fontNameCn, 'FontSize', fontSizeTitle, 'FontWeight', 'bold');
set(gca, 'FontName', fontNameEn, 'FontSize', fontSizeBase, 'LineWidth', 1.2);
set(gca, 'XTickLabel', []); % 移除上图的 X 轴标签，减少冗余
ylim([0 110]);
xlim([0, 20.5]);

%% === 子图 2: 平均峰值 (Metric) ===
ax2 = nexttile;
hold on; box on; grid on;

% 绘制曲线
plot(ratioList*100, avgMetric, '-s', ...
    'Color', colorRed, 'LineWidth', 2.0, ...
    'MarkerSize', 8, 'MarkerFaceColor', colorRed, 'MarkerEdgeColor', 'w');

% 参考线
yline(2.5, '--', 'Color', colorGrey, 'LineWidth', 1.5);
text(max(ratioList)*100, 2.6, ' 捕获阈值 (2.5)', ...
    'Color', colorGrey, 'FontName', fontNameCn, 'FontSize', 10, ...
    'VerticalAlignment', 'bottom', 'HorizontalAlignment', 'right');

% 坐标轴修饰
xlabel('数据保留比例 / Data Usage Ratio (%)', 'FontName', fontNameCn, 'FontSize', fontSizeLabel);
ylabel('平均峰值比 / Peak Metric', 'FontName', fontNameCn, 'FontSize', fontSizeLabel);
title('(b) 成功捕获情况下的信号强度', ...
      'FontName', fontNameCn, 'FontSize', fontSizeTitle, 'FontWeight', 'bold');

set(gca, 'FontName', fontNameEn, 'FontSize', fontSizeBase, 'LineWidth', 1.2);
ylim([1, max(avgMetric)*1.15]);
xlim([0, 20.5]);

%% === 全局微调 ===
linkaxes([ax1, ax2], 'x');

% 这一步是为了让中英文字体混排更自然
% 遍历所有 Text 对象，尝试修正字体 (可选)
allAxes = findall(gcf, 'type', 'axes');
for i = 1:length(allAxes)
    allAxes(i).GridAlpha = 0.15; % 让网格更淡雅，突出数据
    allAxes(i).MinorGridAlpha = 0.05;
end

%% === 3. 高清导出 (核心步骤) ===
% 导出为 600 DPI 的 PNG，就像印刷品一样清晰
exportName = 'Publication_Result_Final.png';
fprintf('正在渲染高清图: %s ...\n', exportName);
exportgraphics(gcf, exportName, 'Resolution', 600);
disp('完成。请打开生成的 PNG 文件查看最终效果。');
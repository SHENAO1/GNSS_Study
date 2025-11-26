function plotAcquisition(acqResults)
% Function: plotAcquisition
% 功能: 
%   绘制信号捕获结果（捕获度量）的条形图。对于未包含在搜索列表
%   中的卫星，将不会显示条形。
%
% 用法:
%   plotAcquisition(acqResults)
%
% 输入:
%   acqResults - 一个结构体，包含了来自 acquisition 函数的捕获结果。
%                通常包含 .peakMetric 和 .carrFreq 等字段。


%% 绘制所有结果 =======================================================
% 创建或激活编号为 101 的图形窗口
figure(101);

% 获取当前图形的坐标轴句柄，为绘图做准备。这是一种良好的编程习惯，
% 可以确保后续的绘图命令作用于正确的坐标轴。
hAxes = newplot();

% 绘制条形图，显示所有被搜索卫星的捕获度量（默认为蓝色）。
% acqResults.peakMetric 是一个向量，其索引对应卫星的PRN号，值是相关峰值。
bar(hAxes, acqResults.peakMetric);

% 设置图表标题和坐标轴标签
title (hAxes, '信号捕获结果 (Acquisition results)');
xlabel(hAxes, '卫星PRN号 (无条形图表示该卫星未在搜索列表中)');
ylabel(hAxes, '捕获度量值 (Acquisition Metric)');

% 获取当前坐标轴的范围 [xmin, xmax, ymin, ymax]
oldAxis = axis(hAxes);
% 重新设置坐标轴范围：
% X轴范围设为 0 到 33，以完整显示GPS系统的1-32号卫星。
% Y轴范围设为 0 到原始图的最大高度，确保所有条形图可见。
axis  (hAxes, [0, 33, 0, oldAxis(4)]);

% 开启X轴的次刻度线和Y轴的网格线，以增强可读性
set   (hAxes, 'XMinorTick', 'on');
set   (hAxes, 'YGrid', 'on');

%% 标记已成功捕获的信号 ==================================================

% 识别成功捕获的卫星。
% 判断标准是：估算出的载波频率 (carrFreq) 大于 0。
% 一个有效的、大于0的载波频率是成功捕获的标志。
% (acqResults.carrFreq > 0) 会生成一个逻辑数组 (值为 0 或 1)。
% 通过逐元素相乘，`acquiredSignals` 向量中只有成功捕获的卫星才保留其 `peakMetric` 值，
% 其余的都变为 0。
acquiredSignals = acqResults.peakMetric .* (acqResults.carrFreq > 0);

% 保持当前图形，准备在上面叠加新的条形图
hold(hAxes, 'on');

% 绘制一个新的条形图，数据为 `acquiredSignals`。
% 因为只有成功捕获的卫星才有非零值，所以这个命令只会在这些卫星的位置绘制条形图。
% 'FaceColor', [0 0.8 0] 将条形图的颜色设置为亮绿色。
% 效果是：用绿色条形图覆盖掉原图中代表成功捕获的蓝色条形图。
bar (hAxes, acquiredSignals, 'FaceColor', [0 0.8 0]);

% 关闭图形保持状态
hold(hAxes, 'off');

% 添加图例，说明不同颜色的含义。
% MATLAB会根据绘图顺序来匹配标签。第一个 bar 命令对应第一个标签，第二个对应第二个标签。
% 从视觉上看，最终留下的蓝色条是未捕获的，绿色条是已捕获的。
legend(hAxes, '未捕获的信号', '已捕获的信号');


function plotParalCodeSearch(results, frqBins, PRN)

% 变量 "results" 来自于函数 "acquisition.m"。
% 该函数在执行到需要判断是否存在GNSS信号（即if语句）的位置时被中断。
%
% 此脚本可用于绘制串行搜索算法的结果。
% 串行搜索的源代码未包含在内。



[xsize, ysize] = size(results);

s=surf(1:ysize, frqBins(1:xsize)/1e6, results);
set(s,'EdgeColor','none','Facecolor','interp');
%xlabel('Code phase\newline    [chips]');
xlabel('Code phase\newline  [samples]');
ylabel('Frequency\newline   [MHz]');
zlabel('Magnitude');
text=sprintf('PRN %i', PRN);
title(text);
axis tight;

% view(az, el);
% colormap(fig69colormap);

% fig69colormap = colormap;
% [az, el] = view;
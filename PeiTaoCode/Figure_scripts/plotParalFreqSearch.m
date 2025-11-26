% 本脚本用于绘制并行频率搜索的结果。
% 源代码未包含在此处。
% 该搜索算法需要大量的计算资源，并会产生海量数据，因此仅绘制了全部结果中的一小部分：
%   - 频率范围 5-15 MHz 是完整搜索范围 0-19 MHz 的一个子集。
%   - 码搜索范围为 1-500 码片，而不是完整的 1-1023 码片范围。


s=surf(5.001:0.001:15.000, 1:500, result);
set(s,'EdgeColor','none');
ylabel('Code phase\newline   [chips]');
xlabel('Frequency\newline   [MHz]');
zlabel('Magnitude');
text=sprintf('PRN %i',svnum);
title(text);
ha = gca();
zlim(ha, myZlim);
axis tight
view(-49,25);
set(ha, 'zminortick', 'on');
% caxis(ha, myCaxis)
% colormap(ha, myColormap);

% This is a trick to replace the data inside of the plot. It does not
% update any of the plot properties (axes, limits, view angle etc.).
%
% set(get(gca,'children'),'zdata',result2)

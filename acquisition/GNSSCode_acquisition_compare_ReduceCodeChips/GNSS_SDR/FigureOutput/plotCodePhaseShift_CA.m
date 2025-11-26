function plotCodePhaseShift_CA(searchMatrix, freqBins, prn)
%PLOTCODEPHASESHIFT_CA 绘制频率-码相位的二维曲面图。
%   清晰地展示了频率和码相位两个维度上的相关峰。
%
%   输入:
%     searchMatrix: 来自 acquisition_2 的二维搜索矩阵 (频率 x 码相位)
%     freqBins: 频率搜索范围 (Hz)
%     prn: 卫星的 PRN 号
    
    % --- 准备数据 ---
    [xsize, ysize] = size(searchMatrix); % xsize 是频率点数，ysize 是码相位点数
    
    % Y轴: 频率 (MHz)
    freqAxis_MHz = freqBins(1:xsize) / 1e6;
    
    % X轴: 码相位 (采样点)
    codePhaseAxis = 1:ysize;
    
    % --- 可选: 裁剪码相位轴 ---
    % 完整的码相位轴很长 (例如 > 38000)，我们只绘制前 N 个采样点以便观察
    maxPlotSamples = 2000; 
    if maxPlotSamples > length(codePhaseAxis)
        plotSamplesEndIndex = length(codePhaseAxis);
    else
        plotSamplesEndIndex = maxPlotSamples;
    end

    plotCodePhaseAxis = codePhaseAxis(1:plotSamplesEndIndex);
    plotSearchMatrix = searchMatrix(:, 1:plotSamplesEndIndex);

    % --- 绘图 ---
    figure; % 创建新的图形窗口
    
    % 绘制曲面图 (Surf Plot)
    s = surf(plotCodePhaseAxis, ...  % X轴: 码相位
             freqAxis_MHz, ...       % Y轴: 频率
             plotSearchMatrix);      % Z轴: 相关幅度

    % 设置图形样式
    set(s,'EdgeColor','none','Facecolor','interp'); 

    xlabel(['码相位\newline  [采样点, 1:', num2str(plotSamplesEndIndex), ']']);
    ylabel('频率\newline   [MHz]');
    zlabel('相关幅度');

    plotTitle = sprintf('PRN %i - C/A 码/相位 2D 相关曲面', prn);
    title(plotTitle);

    ha = gca; 
    axis tight; 
    view(2); % 2D 顶视图 (对于查看相关峰值最有用)
    % view(-49, 25); % 3D 视图
    
    % 尝试禁用科学记数法 (如主脚本 Section 6 的修改)
    if verLessThan('matlab', '9.7') % R2019b 之前
         set(ha, 'XTickLabelMode', 'auto', 'XTick', round(linspace(1, plotSamplesEndIndex, 10)));
    else
         ha.XAxis.TickLabelFormat = '%.0f';
    end

    colorbar; 
    grid on;

end
function plotNavigation(navSolutions, settings)
% ======================== 函数功能总述 ========================
% 该函数用于绘制导航解算结果，包括坐标随时间的变化图和三维位置图。
% 它在UTM（通用横轴墨卡托）坐标系中绘制接收机坐标。如果提供了真实的UTM接收机坐标，
% 则函数会绘制计算位置与真实位置之间的坐标偏移量（即误差）。
%
% plotNavigation(navSolutions, settings)
%
%   输入参数:
%       navSolutions    - 导航解算函数的结果。它包含测量伪距和计算出的接收机坐标等信息。
%       settings        - 接收机设置。真实的接收机坐标包含在这个结构体中。


%% 检查是否存在有效的导航解数据，如果存在则开始绘图 ==============================
if (~isempty(navSolutions))

    %% 如果没有提供参考位置，则将计算出的位置平均值设为参考位置
    if isnan(settings.truePosition.E) || isnan(settings.truePosition.N) ...
                                      || isnan(settings.truePosition.U)

        %=== 计算平均值 ========================================== 
        % 在计算平均值之前，必须移除NaN（非数字）值，否则mean函数的输出将是NaN。
        refCoord.E = mean(navSolutions.E(~isnan(navSolutions.E)));
        refCoord.N = mean(navSolutions.N(~isnan(navSolutions.N)));
        refCoord.U = mean(navSolutions.U(~isnan(navSolutions.U)));

        % 同时，将大地坐标（经纬度）的平均值转换为度:分:秒的格式，以便显示
        meanLongitude = dms2mat(deg2dms(...
            mean(navSolutions.longitude(~isnan(navSolutions.longitude)))), -5);
        meanLatitude  = dms2mat(deg2dms(...
            mean(navSolutions.latitude(~isnan(navSolutions.latitude)))), -5);

        % 创建图例中用于显示平均位置的文本
        refPointLgText = ['Mean Position\newline  Lat: ', ...
                            num2str(meanLatitude(1)), '{\circ}', ...
                            num2str(meanLatitude(2)), '{\prime}', ...
                            num2str(meanLatitude(3)), '{\prime}{\prime}', ...
                         '\newline Lng: ', ...
                            num2str(meanLongitude(1)), '{\circ}', ...
                            num2str(meanLongitude(2)), '{\prime}', ...
                            num2str(meanLongitude(3)), '{\prime}{\prime}', ...
                         '\newline Hgt: ', ...
                            num2str(mean(navSolutions.height(~isnan(navSolutions.height))), '%+6.1f')];
    else
        % 如果提供了真实的参考位置，则直接使用该位置
        refPointLgText = 'Reference Position'; % 图例文本设为“参考位置”
        refCoord.E = settings.truePosition.E;
        refCoord.N = settings.truePosition.N;
        refCoord.U = settings.truePosition.U;      
    end  
   
    % 设置一个固定的图形窗口编号
    figureNumber = 300;
    % 选择300是为了方便处理打开的图形窗口，避免在多次关闭和重新打开图形时，
    % 此函数“覆盖”用户自己打开的、使用自动编号的图形窗口。
 
    %=== 选择（或创建）并清空指定的图形窗口 ==========================
    figure(figureNumber);
    clf(figureNumber);
    set(figureNumber, 'Name', 'Navigation solutions'); % 设置窗口标题
 
    %--- 创建子图布局 --------------------------------------------------------
    % 将图形窗口划分为4行2列的网格。
    handles(1, 1) = subplot(4, 2, 1 : 4);     % 第一个子图，占据顶部两行（位置1,2,3,4）
    handles(3, 1) = subplot(4, 2, [5, 7]);    % 第二个子图，占据左下角（位置5,7）
    handles(3, 2) = subplot(4, 2, [6, 8]);    % 第三个子图，占据右下角（位置6,8）
 
%% 绘制所有图形 =======================================================
 
    %--- 1. 绘制UTM坐标系下的坐标差异（随时间变化） -----------------------------
    % 绘制 E, N, U 三个方向上的坐标与参考位置的差值
    plot(handles(1, 1), [(navSolutions.E - refCoord.E)', ...
                         (navSolutions.N - refCoord.N)',...
                         (navSolutions.U - refCoord.U)']);
 
    title (handles(1, 1), 'Coordinates variations in UTM system'); % 标题
    legend(handles(1, 1), 'E', 'N', 'U'); % 图例
    xlabel(handles(1, 1), ['Measurement period: ', ...
                                    num2str(settings.navSolPeriod), 'ms']); % X轴标签：测量周期
    ylabel(handles(1, 1), 'Variations (m)'); % Y轴标签：变化量（米）
    grid  (handles(1, 1)); % 显示网格
    axis  (handles(1, 1), 'tight');    % 紧凑坐标轴范围
 
    %--- 2. 绘制UTM坐标系下的位置图 --------------------------------------
    % 绘制三维位置散点图，显示计算位置与参考位置的偏差
    plot3 (handles(3, 1), navSolutions.E - refCoord.E, ...
                          navSolutions.N - refCoord.N, ... 
                          navSolutions.U - refCoord.U, '+');
    hold  (handles(3, 1), 'on'); % 保持当前图形，以便在其上添加新元素
  
    % 在图中标出参考点（即原点(0,0,0)）
    plot3 (handles(3, 1), 0, 0, 0, 'r+', 'LineWidth', 1.5, 'MarkerSize', 10);
    hold  (handles(3, 1), 'off'); % 关闭图形保持
  
    % 设置视角为俯视图（方位角0度，仰角90度）
    view  (handles(3, 1), 0, 90);
    axis  (handles(3, 1), 'equal'); % 设置各坐标轴比例相同，确保图形不会变形
    grid  (handles(3, 1), 'minor');    % 显示次网格线
  
    legend(handles(3, 1), 'Measurements', refPointLgText); % 图例
 
    title (handles(3, 1), 'Positions in UTM system (3D plot)'); % 标题
    xlabel(handles(3, 1), 'East (m)'); % X轴标签：东向（米）
    ylabel(handles(3, 1), 'North (m)'); % Y轴标签：北向（米）
    zlabel(handles(3, 1), 'Upping (m)'); % Z轴标签：天向（米）
  
    %--- 3. 绘制卫星天空图 -----------------------------------------------
    % 调用 skyPlot 函数，传入方位角、仰角和卫星PRN号
    skyPlot(handles(3, 2), ...
            navSolutions.channel.az, ...
            navSolutions.channel.el, ...
            navSolutions.channel.PRN(:, 1));
      
    % 设置标题，并显示平均PDOP（位置精度因子）值
    title (handles(3, 2), ['Sky plot (mean PDOP: ', ...
                               num2str(mean(navSolutions.DOP(2,:))), ')']);
                         
else
    % 如果没有导航解数据，则在命令行窗口显示一条消息
    disp('plotNavigation: No navigation data to plot.');
end % if (~isempty(navSolutions))
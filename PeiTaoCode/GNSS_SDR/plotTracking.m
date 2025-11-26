function plotTracking(channelList, trackResults, settings)
%plotTracking - 绘制指定通道的跟踪结果
%
% 用法:
%   plotTracking(channelList, trackResults, settings)
%
% 输入:
%   channelList     - 需要绘制的通道列表 (一个包含通道号的向量).
%   trackResults    - 由跟踪函数返回的跟踪结果结构体数组.
%   settings        - 接收机设置结构体.


% 安全保护 - 确保channelList中的通道号是有效的，防止索引越界
% intersect函数返回两个集合的交集，这里用于过滤掉无效的通道号
channelList = intersect(channelList, 1:settings.numberOfChannels);

%=== 遍历所有指定的通道 ==============================================
for channelNr = channelList

%% 选择（或创建）并清空一个图窗 ================================
    % 加上200这个数字是为了方便管理打开的图窗窗口，
    % 避免与用户手动打开的图窗（通常是从1开始编号）发生冲突。
    % 这样，即使用户关闭并重新打开多个图窗，此函数也不会“覆盖”用户自己的图窗。

    figure(channelNr + 200); % 为每个通道创建一个独立的图窗
    clf(channelNr + 200);    % 清空当前图窗的内容
  
    % 设置图窗的标题，显示通道号和该通道跟踪到的卫星PRN号
    set(channelNr + 200, 'Name', ['通道 ', num2str(channelNr), ...
                                 ' (PRN ', ...
                                 num2str(trackResults(channelNr).PRN), ...
                                 ') 跟踪结果']);

%% 绘制坐标轴（创建子图网格） ==============================================================
        % 创建一个3x3的子图网格，并获取每个子图的句柄
        % 第一行
        handles(1, 1) = subplot(3, 3, 1);       % 1x1的子图
        handles(1, 2) = subplot(3, 3, [2 3]);   % 1x2的子图，占据第2和第3个位置
        % 第二行
        handles(2, 1) = subplot(3, 3, 4);       % 1x1的子图
        handles(2, 2) = subplot(3, 3, [5 6]);   % 1x2的子图，占据第5和第6个位置
        % 第三行
        handles(3, 1) = subplot(3, 3, 7);       % 1x1的子图
        handles(3, 2) = subplot(3, 3, 8);       % 1x1的子图
        handles(3, 3) = subplot(3, 3, 9);       % 1x1的子图

%% 绘制所有子图 =======================================================

        % 创建时间轴，单位为秒 (假设每1ms处理一次)
        timeAxisInSeconds = (1:settings.msToProcess)/1000;

        %----- 1. 离散时间散点图 (I/Q星座图) ---------------------------------
        plot(handles(1, 1), trackResults(channelNr).I_P,...
                            trackResults(channelNr).Q_P, ...
                            '.'); % 使用点来绘制散点图

        grid  (handles(1, 1));                      % 添加网格
        axis  (handles(1, 1), 'equal');             % 设置坐标轴比例相等
        title (handles(1, 1), 'I/Q 星座图 (即时支路)');
        xlabel(handles(1, 1), 'I_P (同相分量)');
        ylabel(handles(1, 1), 'Q_P (正交分量)');

        %----- 2. 导航电文比特 ---------------------------------------------------
        % 载波剥离后，I_P分量承载了导航电文数据
        plot  (handles(1, 2), timeAxisInSeconds, ...
                              trackResults(channelNr).I_P);

        grid  (handles(1, 2));                      % 添加网格
        title (handles(1, 2), '导航电文比特流 (I_P分量)');
        xlabel(handles(1, 2), '时间 (s)');
        axis  (handles(1, 2), 'tight');             % 紧凑显示坐标轴

        %----- 3. 原始PLL鉴别器输出 --------------------------------
        plot  (handles(2, 1), timeAxisInSeconds, ...
                              trackResults(channelNr).pllDiscr, 'r'); % 红色线条   

        grid  (handles(2, 1));
        axis  (handles(2, 1), 'tight');
        xlabel(handles(2, 1), '时间 (s)');
        ylabel(handles(2, 1), '幅度');
        title (handles(2, 1), '原始PLL鉴别器输出');

        %----- 4. 相关峰幅度 ------------------------------------------------
        % 绘制超前(E), 即时(P), 滞后(L)三个相关器的幅度
        plot(handles(2, 2), timeAxisInSeconds, ...
                            [sqrt(trackResults(channelNr).I_E.^2 + ... % 超前(E)支路幅度
                                  trackResults(channelNr).Q_E.^2)', ...
                             sqrt(trackResults(channelNr).I_P.^2 + ... % 即时(P)支路幅度
                                  trackResults(channelNr).Q_P.^2)', ...
                             sqrt(trackResults(channelNr).I_L.^2 + ... % 滞后(L)支路幅度
                                  trackResults(channelNr).Q_L.^2)'], ...
                            '-*'); % 使用线和星号标记

        grid  (handles(2, 2));
        title (handles(2, 2), '相关峰幅度');
        xlabel(handles(2, 2), '时间 (s)');
        axis  (handles(2, 2), 'tight');
      
        % 创建图例，并使用LaTeX格式显示数学公式
        hLegend = legend(handles(2, 2), '$\sqrt{I_{E}^2 + Q_{E}^2}\text{ (超前)}$', ...
                                                '$\sqrt{I_{P}^2 + Q_{P}^2}\text{ (即时)}$', ...
                                                '$\sqrt{I_{L}^2 + Q_{L}^2}\text{ (滞后)}$');
                                
        set(hLegend, 'Interpreter', 'tex');

        %----- 5. 滤波后的PLL鉴别器输出 ----------------------------------
        plot  (handles(3, 1), timeAxisInSeconds, ...
                              trackResults(channelNr).pllDiscrFilt, 'b'); % 蓝色线条

        grid  (handles(3, 1));
        axis  (handles(3, 1), 'tight');
        xlabel(handles(3, 1), '时间 (s)');
        ylabel(handles(3, 1), '幅度');
        title (handles(3, 1), '滤波后的PLL鉴别器输出');

        %----- 6. 原始DLL鉴别器输出 --------------------------------
        plot  (handles(3, 2), timeAxisInSeconds, ...
                              trackResults(channelNr).dllDiscr, 'r'); % 红色线条

        grid  (handles(3, 2));
        axis  (handles(3, 2), 'tight');
        xlabel(handles(3, 2), '时间 (s)');
        ylabel(handles(3, 2), '幅度');
        title (handles(3, 2), '原始DLL鉴别器输出');

        %----- 7. 滤波后的DLL鉴别器输出 ----------------------------------
        plot  (handles(3, 3), timeAxisInSeconds, ...
                              trackResults(channelNr).dllDiscrFilt, 'b'); % 蓝色线条

        grid  (handles(3, 3));
        axis  (handles(3, 3), 'tight');
        xlabel(handles(3, 3), '时间 (s)');
        ylabel(handles(3, 3), '幅度');
        title (handles(3, 3), '滤波后的DLL鉴别器输出');

end % 结束对 channelList 的循环
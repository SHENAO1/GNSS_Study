function [navSolutions, eph] = postNavigation(trackResults, settings)
% Function: postNavigation
%
% 简介:
%   该函数用于计算接收机的导航解（伪距、位置）。在解算过程的最后，它会将
%   WGS84坐标系下的坐标转换为UTM、大地坐标或其他坐标系。
%
% 用法:
%   [navSolutions, eph] = postNavigation(trackResults, settings)
%
% 输入:
%   trackResults    - 跟踪函数(tracking)的输出结果（结构体数组）。
%   settings        - 接收机设置（结构体）。
%
% 输出:
%   navSolutions    - 包含测量伪距、接收机钟差、多种坐标系下的接收机坐标
%                     （至少包含ECEF和UTM）的解算结果。
%   eph             - 所有可用卫星的广播星历（结构体数组）。


%% 检查是否有足够的数据来获取任何导航解 ===========================
% 至少需要3个子帧（1、2和3）来计算卫星坐标，进而才能解算接收机位置。
% 此函数要求全部5个子帧，因为跟踪可能从任意时间点开始，所以最先接收到的
% 子帧可能是5个中的任意一个。
% 一个子帧长度为6秒，因此我们需要至少30秒长的数据记录 (5 * 6 = 30秒 = 30000毫秒)。
% 我们额外增加几秒作为缓冲，以应对跟踪从子帧中间开始的情况。

if (settings.msToProcess < 36000) || (sum([trackResults.status] ~= '-') < 4)
    % 显示错误信息并退出
    disp('记录时间太短或跟踪到的卫星太少。正在退出！');
    navSolutions = [];
    eph          = [];
    return
end

%% 找到前导码（Preamble）的起始位置 ==========================================
% findPreambles函数会寻找每个通道导航电文的同步头，并返回同步头开始的采样点索引
% 以及成功找到同步头的活跃通道列表。
[subFrameStart, activeChnList] = findPreambles(trackResults, settings);

%% 解码星历 =====================================================

for channelNr = activeChnList % 对每个活跃通道进行循环

    %=== 将跟踪输出转换为导航电文比特 =======================

    %--- 从跟踪结果中复制5个子帧长度的记录 (5*300=1500比特, 20采样点/比特) ---
    % I_P 是跟踪环路的同相支路(In-phase Prompt)输出，它包含了导航电文数据
    navBitsSamples = trackResults(channelNr).I_P(subFrameStart(channelNr) - 20 : ...
                               subFrameStart(channelNr) + (1500 * 20) -1)';

    %--- 将每20个采样点（代表1个比特）重塑为一列 ---
    navBitsSamples = reshape(navBitsSamples, ...
                             20, (size(navBitsSamples, 1) / 20));

    %--- 对每个比特的所有采样点求和，以获得最佳估计（软判决到硬判决的积分步骤）---
    navBits = sum(navBitsSamples);

    %--- 进行门限判决，将结果转换为0和1（硬判决）---
    % 表达式 (navBits > 0) 返回一个数组，如果满足条件则元素为1，否则为0。
    navBits = (navBits > 0);

    %--- 将十进制数组转换为二进制字符串形式 ---
    % ephemeris 函数需要二进制形式的输入。在Matlab中，这是一个只包含"0"和"1"的字符数组。
    navBitsBin = dec2bin(navBits);
  
    %=== 解码星历和第一个子帧的TOW (Time Of Week) ================
    % navBitsBin(2:1501)' 对应5个子帧的300*5=1500个比特数据
    % navBitsBin(1) 是TLM字的最后一个比特，用于判断奇偶校验
    [eph(trackResults(channelNr).PRN), TOW] = ...
                            ephemeris(navBitsBin(2:1501)', navBitsBin(1));

    %--- 如果卫星没有必要的导航数据，则将其排除 ---
    % IODC/IODE 是星历和星钟的数据期号，必须匹配才能保证数据的一致性
    if (isempty(eph(trackResults(channelNr).PRN).IODC) || ...
        isempty(eph(trackResults(channelNr).PRN).IODE_sf2) || ...
        isempty(eph(trackResults(channelNr).PRN).IODE_sf3))

        %--- 从活跃通道列表中排除该通道（不参与后续处理） ---
        activeChnList = setdiff(activeChnList, channelNr);
    end  
end

%% 再次检查卫星数量是否仍然多于3颗 =====================
% 至少需要4颗卫星才能进行3D定位
if (isempty(activeChnList) || (size(activeChnList, 2) < 4))
    % 显示错误信息并退出
    disp('拥有星历数据的卫星太少，无法进行位置计算。正在退出！');
    navSolutions = [];
    eph          = [];
    return
end

%% 初始化 =========================================================

% 将卫星仰角数组初始化为无穷大(inf)，以确保在首次计算接收机位置时，所有卫星都被纳入计算。
% 因为此时还没有接收机位置的估计值，无法计算仰角。
satElev  = inf(1, settings.numberOfChannels);

% 保存已准备好的通道列表。该列表包含已跟踪并拥有所需星历数据的卫星。
% 在后续步骤中，实际使用的卫星列表将取决于每颗卫星随时间变化的仰角。
readyChnList = activeChnList;

% 初始化信号发射时间，使用从导航电文中解码出的TOW。
transmitTime = TOW;

%##########################################################################
%#          开始进行卫星和接收机位置的循环计算                          #
%##########################################################################

%% 初始化当前测量值的循环 ==================================
% 循环次数取决于总处理时间、导航电文同步时间和导航解算周期
for currMeasNr = 1:fix((settings.msToProcess - max(subFrameStart)) / ...
                                                     settings.navSolPeriod)

    % 根据仰角掩码（elevationMask）排除低于设定仰角的卫星
    activeChnList = intersect(find(satElev >= settings.elevationMask), ...
                              readyChnList);

    % 保存用于本次位置计算的卫星PRN号列表
    navSolutions.channel.PRN(activeChnList, currMeasNr) = ...
                                        [trackResults(activeChnList).PRN]; 

    % 这两行有助于skyPlot函数。因仰角掩码而被排除的卫星
    % 在天空图上不会突然跳到(0,0)的位置。先将所有通道的仰角和方位角设为NaN。
    navSolutions.channel.el(:, currMeasNr) = ...
                                         NaN(settings.numberOfChannels, 1);
    navSolutions.channel.az(:, currMeasNr) = ...
                                         NaN(settings.numberOfChannels, 1);

%% 计算原始伪距 ======================================================
    % 调用 calculatePseudoranges 函数计算当前时刻的伪距
    navSolutions.channel.rawP(:, currMeasNr) = calculatePseudoranges(...
            trackResults, ...
            subFrameStart + settings.navSolPeriod * (currMeasNr-1), ...
            activeChnList, settings);

%% 计算卫星位置和卫星钟差 =======================
    % 调用 satpos 函数，根据发射时间、卫星PRN和星历，计算卫星在地心地固坐标系(ECEF)下的位置和钟差
    [satPositions, satClkCorr] = satpos(transmitTime, ...
                                        [trackResults(activeChnList).PRN], ...
                                        eph, settings);

%% 计算接收机位置 =================================================

    % 只有当可用卫星数量大于3时（即至少4颗），才能计算3D位置
    if size(activeChnList, 2) > 3

        %=== 使用最小二乘法计算接收机位置 ===
        % 输入：卫星位置，经卫星钟差修正后的伪距
        % 输出：接收机位置(x,y,z)和接收机钟差(dt)，卫星的仰角(el)和方位角(az)，以及精度因子(DOP)
        [xyzdt, ...
         navSolutions.channel.el(activeChnList, currMeasNr), ...
         navSolutions.channel.az(activeChnList, currMeasNr), ...
         navSolutions.DOP(:, currMeasNr)] = ...
            leastSquarePos(satPositions, ...
                           navSolutions.channel.rawP(activeChnList, currMeasNr)' + satClkCorr * settings.c, ...
                           settings);

        %--- 保存结果 ---
        navSolutions.X(currMeasNr)  = xyzdt(1); % ECEF X 坐标
        navSolutions.Y(currMeasNr)  = xyzdt(2); % ECEF Y 坐标
        navSolutions.Z(currMeasNr)  = xyzdt(3); % ECEF Z 坐标
        navSolutions.dt(currMeasNr) = xyzdt(4); % 接收机钟差（以米为单位）

        % 更新卫星仰角矢量，用于下一次迭代时根据仰角掩码筛选卫星
        satElev = navSolutions.channel.el(:, currMeasNr);

        %=== 根据接收机钟差和卫星钟差校正伪距 ===
        navSolutions.channel.correctedP(activeChnList, currMeasNr) = ...
                navSolutions.channel.rawP(activeChnList, currMeasNr) + ...
                satClkCorr' * settings.c + navSolutions.dt(currMeasNr);

%% 坐标转换 ==================================================

        %=== 转换为大地坐标（经度、纬度、高程） ===
        [navSolutions.latitude(currMeasNr), ...
         navSolutions.longitude(currMeasNr), ...
         navSolutions.height(currMeasNr)] = cart2geo(...
                                            navSolutions.X(currMeasNr), ...
                                            navSolutions.Y(currMeasNr), ...
                                            navSolutions.Z(currMeasNr), ...
                                            5); % 5是WGS84椭球模型的代号

        %=== 转换为UTM（通用横轴墨卡托）坐标系 ===
        navSolutions.utmZone = findUtmZone(navSolutions.latitude(currMeasNr), ...
                                           navSolutions.longitude(currMeasNr));
      
        [navSolutions.E(currMeasNr), ...
         navSolutions.N(currMeasNr), ...
         navSolutions.U(currMeasNr)] = cart2utm(xyzdt(1), xyzdt(2), ...
                                                xyzdt(3), ...
                                                navSolutions.utmZone);
      
    else % 如果可用卫星数量不足4颗
        %--- 没有足够的卫星来解算3D位置 ---
        disp(['   测量历元 No. ', num2str(currMeasNr), ...
                       ': 信息不足，无法进行位置解算。']);

        %--- 将缺失的解设置为NaN。这些结果将在所有绘图中被自动排除。
        % 对于DOP，使用0更容易处理。在后续的某些处理中，可能需要手动排除NaN值以获得正确结果。
        navSolutions.X(currMeasNr)           = NaN;
        navSolutions.Y(currMeasNr)           = NaN;
        navSolutions.Z(currMeasNr)           = NaN;
        navSolutions.dt(currMeasNr)          = NaN;
        navSolutions.DOP(:, currMeasNr)      = zeros(5, 1);
        navSolutions.latitude(currMeasNr)    = NaN;
        navSolutions.longitude(currMeasNr)   = NaN;
        navSolutions.height(currMeasNr)      = NaN;
        navSolutions.E(currMeasNr)           = NaN;
        navSolutions.N(currMeasNr)           = NaN;
        navSolutions.U(currMeasNr)           = NaN;

        navSolutions.channel.az(activeChnList, currMeasNr) = ...
                                             NaN(1, length(activeChnList));
        navSolutions.channel.el(activeChnList, currMeasNr) = ...
                                             NaN(1, length(activeChnList));

        % TODO: 已知问题。如果卫星因仰角掩码被排除，其位置将不会被更新。
        % 因此，正在升起的卫星即使在某个时刻超过了仰角掩码，也可能不会被重新纳入计算。
        % 这里是一个更新被排除卫星位置的好地方。
    end % 结束 if size(activeChnList, 2) > 3

    %=== 更新发射时间（即测量时间），为下一次计算做准备 ===
    transmitTime = transmitTime + settings.navSolPeriod / 1000;

end % 结束 for currMeasNr... 循环
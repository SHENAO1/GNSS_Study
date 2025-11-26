function settings = initSettings()
% 功能: 初始化并保存软件接收机的各项设置。
%
% 描述:
%   这个函数是 SoftGNSS 软件接收机的核心配置文件。它创建并返回一个名为
%   'settings' 的结构体，其中包含了信号处理所需的所有参数。用户可以直接
%   修改此文件中的值，或者通过命令行、专用的GUI界面("setSettings")来更新设置。
%   函数代码内部对所有设置项都有详细的英文描述。
%
% 用法:
%   settings = initSettings()
%
% 输入:
%   无
%
% 输出:
%   settings - 包含接收机所有设置的结构体。

%% 处理设置 =================================================================
% 要处理的数据时长(毫秒)。设置为36000毫秒（36秒）以上是为了确保能够解码出
% 至少一个完整的导航电文子帧（一个子帧时长6秒，一个导航电文页共5个子帧，需要30秒）。
settings.msToProcess        = 37000;        % [单位: 毫秒 ms]

% 用于信号处理的通道数量。每个通道可以独立跟踪一颗卫星。
settings.numberOfChannels   = 8;

% 从数据文件的起始位置跳过的字节数。
% 这允许从数据记录的任意点开始处理，对于长时数据记录非常有用。
% 函数内部使用 fseek 实现，因此是基于字节的跳转。
settings.skipNumberOfBytes     = 0;

%% 原始信号文件及相关参数 =================================================
% 默认的原始信号数据文件名。这是接收机在后处理模式下使用的数据源。
% settings.fileName           = ...
%    'E:\BaiduSyncdisk\CUC\Code_Online\MATLAB_code_Gongwei\GNSS\data\GPSdata-DiscreteComponents-fs38_192-if9_55.bin';

settings.fileName           = ...
   'E:\BaiduSyncdisk\CUC\Code_Online\MATLAB_code_Gongwei\GNSS\data\GNSS_signal_records\GPS_and_GIOVE_A-NN-fs16_3676-if4_1304.bin';


% 文件中存储单个采样点的数据类型。'int8' 表示8位有符号整数。
settings.dataType           = 'int8';

% 中频、采样频率和码率
settings.IF                 = 9.548e6;      % 中频 (Intermediate Frequency) [单位: 赫兹 Hz]
settings.samplingFreq       = 38.192e6;     % ADC的采样频率 [单位: 赫兹 Hz]
settings.codeFreqBasis      = 1.023e6;      % GPS L1 C/A 码的基本码率（码片速率） [单位: 赫兹 Hz]

% 定义一个C/A码周期内的码片数量。
settings.codeLength         = 1023;

%% 捕获设置 =================================================================
% 如果设置为 1, 则在主脚本 postProcessing.m 中跳过信号捕获阶段。
% 这在已知卫星信号参数，希望直接进入跟踪阶段时很有用。
settings.skipAcquisition    = 0;

% 要搜索的卫星列表（PRN号）。可以排除某些卫星以加快捕获速度。
% settings.acqSatelliteList   = 1:3;         % [PRN 编号]
settings.acqSatelliteList   = 1:32;         % [PRN 编号]

% 围绕中频(IF)进行信号搜索的频率范围（单边带宽）。
% 这个值取决于卫星信号可能的最大多普勒频移。14kHz 覆盖了典型的多普勒范围。
settings.acqSearchBand      = 14;           % [单位: 千赫兹 kHz]

% 信号存在判决的门限值。通常是相关峰值与噪声基底或第二峰值的比值。
% 高于此门限，则认为成功捕获到卫星信号。
settings.acqThreshold       = 2.5;

%% 跟踪环路设置 =============================================================
% 码跟踪环路 (DLL - Delay-Locked Loop) 参数
settings.dllDampingRatio         = 0.7;     % 延迟锁定环的阻尼比，控制环路的瞬态响应
settings.dllNoiseBandwidth       = 2;       % 延迟锁定环的等效噪声带宽 [单位: 赫兹 Hz]，决定了环路的滤波特性
settings.dllCorrelatorSpacing    = 0.5;     % 早-迟相关器的间距 [单位: 码片 chip]，影响跟踪精度和稳定性

% 载波跟踪环路 (PLL - Phase-Locked Loop) 参数
settings.pllDampingRatio         = 0.7;     % 锁相环的阻尼比
settings.pllNoiseBandwidth       = 25;      % 锁相环的等效噪声带宽 [单位: 赫兹 Hz]，通常比DLL的带宽宽以适应更高的动态

%% 导航解算设置 =============================================================

% 计算伪距和进行定位解算的周期。
settings.navSolPeriod       = 500;          % [单位: 毫秒 ms]，500ms 即 2Hz 的更新率

% 卫星仰角掩码。用于排除仰角过低的卫星信号，因为这些信号更容易受到
% 多路径和大气延迟误差的影响。
settings.elevationMask      = 10;           % [单位: 度 degrees, 范围 0-90]

% 是否启用对流层延迟校正。
settings.useTropCorr        = 1;            % 0 - 关闭 (Off)
                                            % 1 - 开启 (On)

% 天线在UTM坐标系下的真实位置（如果已知）。
% 如果未知，则全部输入NaN，程序将使用计算出的平均位置作为参考。
% 这主要用于评估定位精度。
settings.truePosition.E     = nan;  % 东向坐标
settings.truePosition.N     = nan;  % 北向坐标
settings.truePosition.U     = nan;  % 高程

%% 绘图设置 =================================================================
% 是否为每个通道绘制跟踪结果图。
settings.plotTracking       = 1;            % 0 - 关闭 (Off)
                                            % 1 - 开启 (On)

%% 常量 =====================================================================

settings.c                  = 299792458;    % 光速 [单位: 米/秒 m/s]
settings.startOffset        = 68.802;       % 初始信号传播时间的估计值 [单位: 毫秒 ms]

end % function initSettings

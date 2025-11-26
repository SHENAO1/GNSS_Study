function [eph, TOW] = ephemeris(bits, D30Star)
% 该函数从给定的GPS导航电文比特流中解码出星历(ephemeris)和周内时(TOW)。
% 输入参数 BITS 必须包含1500个比特（即5个连续的子帧）。
% 数组的第一个元素必须是某个子帧的第一个比特。第一个子帧的ID是几并不重要。
%
% 注意：本函数不执行奇偶校验！
%
% [eph, TOW] = ephemeris(bits, D30Star)
%
%   输入:
%       bits        - 导航电文的比特流 (包含5个子帧)。
%                   类型为字符数组，且只应包含 '0' 或 '1'。
%       D30Star     - 前一个导航字(word)的最后一个比特。用于数据比特的极性校正。
%                   更多细节请参考GPS接口控制文件 ICD (IS-GPS-200D)。
%                   参数类型为字符，且只应包含 '0' 或 '1'。
%   输出:
%       TOW         - 比特流中第一个子帧的周内时 (单位：秒)。
%       eph         - 解码出的卫星星历参数结构体。

%% 检查输入数据是否足够 ==========================================
if length(bits) < 1500
    error('输入参数 BITS 必须包含 1500 个比特!');
end

%% 检查输入参数是否为字符串 ====================================
if ~ischar(bits)
    error('输入参数 BITS 必须是字符数组!');
end

if ~ischar(D30Star)
    error('输入参数 D30Star 必须是字符!');
end

% GPS坐标系中使用的Pi值
gpsPi = 3.1415926535898; 

%% 解码全部5个子帧 ================================================
for i = 1:5

    %--- "切割"出当前子帧的300个比特 ---------------------------------------
    subframe = bits(300*(i-1)+1 : 300*i);

    %--- 对全部10个字(word)中的数据比特进行极性校正 ----------------
    % GPS信号解调可能存在180度相位模糊，导致比特流反相。
    % checkPhase函数利用前一个字的最后一个比特(D30Star)来检测并纠正当前字的极性。
    for j = 1:10
        % 调用 checkPhase 函数对每个字（30比特）进行处理
        [subframe(30*(j-1)+1 : 30*j)] = ...
            checkPhase(subframe(30*(j-1)+1 : 30*j), D30Star);
        
        % 更新 D30Star，用于下一个字的极性校正
        D30Star = subframe(30*j);
    end

    %--- 解码子帧ID ------------------------------------------
    % 子帧ID位于第2个字（交接字HOW）的第2-4位，即整个子帧的第50-52位。
    % 更多关于子帧内容的细节，请参考 GPS IS-GPS-200D。
    subframeID = bin2dec(subframe(50:52));

    %--- 根据子帧ID解码子帧内容 ----------------------
    % 任务是选择必要的比特位，并将它们转换为十进制数。
    % 所有参数的比特位置、编码方式（有/无符号）和缩放因子都严格遵循 IS-GPS-200D 文档。
    switch subframeID
        case 1  %--- 这是子帧1 -------------------------------------
            % 包含：GPS周数(WN), 卫星时钟校正参数, 卫星健康状态和精度。
            eph.weekNumber  = bin2dec(subframe(61:70)) + 1024; % GPS周数(WN)。+1024是为了处理1999年8月发生的周数翻转问题。
            eph.accuracy    = bin2dec(subframe(73:76));        % 用户测距精度(URA)的指数
            eph.health      = bin2dec(subframe(77:82));        % 卫星健康状态 (6比特)
            eph.T_GD        = twosComp2dec(subframe(197:204)) * 2^(-31); % 卫星设备群延迟差 (T_GD)，单位：秒
            eph.IODC        = bin2dec([subframe(83:84) subframe(197:204)]); % 数据发布期数（时钟）
            eph.t_oc        = bin2dec(subframe(219:234)) * 2^4; % 时钟数据参考时刻 (t_oc)，单位：秒
            eph.a_f2        = twosComp2dec(subframe(241:248)) * 2^(-55); % 卫星时钟漂移率 (a_f2)，单位：秒/秒^2
            eph.a_f1        = twosComp2dec(subframe(249:264)) * 2^(-43); % 卫星时钟漂移 (a_f1)，单位：秒/秒
            eph.a_f0        = twosComp2dec(subframe(271:292)) * 2^(-31); % 卫星时钟偏差 (a_f0)，单位：秒

        case 2  %--- 这是子帧2 -------------------------------------
            % 包含第一部分星历参数
            eph.IODE_sf2    = bin2dec(subframe(61:68));      % 数据发布期数（星历），子帧2
            eph.C_rs        = twosComp2dec(subframe(69: 84)) * 2^(-5);    % 轨道半径正弦谐波校正振幅 (C_rs)，单位：米
            eph.deltan      = twosComp2dec(subframe(91:106)) * 2^(-43) * gpsPi; % 平近点角与计算值之差的校正量 (delta n)，单位：弧度/秒
            eph.M_0         = twosComp2dec([subframe(107:114) subframe(121:144)]) * 2^(-31) * gpsPi; % 参考时刻的平近点角 (M_0)，单位：弧度
            eph.C_uc        = twosComp2dec(subframe(151:166)) * 2^(-29); % 纬度幅角余弦谐波校正振幅 (C_uc)，单位：弧度
            eph.e           = bin2dec([subframe(167:174) subframe(181:204)]) * 2^(-33); % 轨道偏心率 (e)，无单位
            eph.C_us        = twosComp2dec(subframe(211:226)) * 2^(-29); % 纬度幅角正弦谐波校正振幅 (C_us)，单位：弧度
            eph.sqrtA       = bin2dec([subframe(227:234) subframe(241:264)]) * 2^(-19); % 轨道长半轴的平方根 (sqrt(A))，单位：米^(1/2)
            eph.t_oe        = bin2dec(subframe(271:286)) * 2^4; % 星历参考时刻 (t_oe)，单位：秒

        case 3  %--- 这是子帧3 -------------------------------------
            % 包含第二部分星历参数
            eph.C_ic        = twosComp2dec(subframe(61:76)) * 2^(-29);  % 轨道倾角余弦谐波校正振幅 (C_ic)，单位：弧度
            eph.omega_0     = twosComp2dec([subframe(77:84) subframe(91:114)]) * 2^(-31) * gpsPi; % GPS周开始时刻的升交点赤经 (Omega_0)，单位：弧度
            eph.C_is        = twosComp2dec(subframe(121:136)) * 2^(-29); % 轨道倾角正弦谐波校正振幅 (C_is)，单位：弧度
            eph.i_0         = twosComp2dec([subframe(137:144) subframe(151:174)]) * 2^(-31) * gpsPi; % 参考时刻的轨道倾角 (i_0)，单位：弧度
            eph.C_rc        = twosComp2dec(subframe(181:196)) * 2^(-5);  % 轨道半径余弦谐波校正振幅 (C_rc)，单位：米
            eph.omega       = twosComp2dec([subframe(197:204) subframe(211:234)]) * 2^(-31) * gpsPi; % 近地点角距 (omega)，单位：弧度
            eph.omegaDot    = twosComp2dec(subframe(241:264)) * 2^(-43) * gpsPi; % 升交点赤经变化率 (Omega Dot)，单位：弧度/秒
            eph.IODE_sf3    = bin2dec(subframe(271:278));      % 数据发布期数（星历），子帧3
            eph.iDot        = twosComp2dec(subframe(279:292)) * 2^(-43) * gpsPi; % 轨道倾角变化率 (i Dot)，单位：弧度/秒

        case 4  %--- 这是子帧4 -------------------------------------
            % 包含：历书、电离层模型、UTC参数、部分卫星健康状态（PRN 25-32）等。
            % 本代码目前未解码。

        case 5  %--- 这是子帧5 -------------------------------------
            % 包含：大部分卫星的历书和健康状态（PRN 1-24）、历书参考周数和时刻。
            % 本代码目前未解码。

    end % switch subframeID 结束

end % 5个子帧的 for 循环结束

%% 计算数据块中第一个子帧的周内时 (TOW) ============================
% 此时，变量 subframe 包含的是最后一个子帧（第5个子帧）的比特。
% HOW字中的TOW字段(位于子帧的31-47比特)给出的是 *下一个* 子帧的起始时刻。
% 每个子帧传输6秒，因此该TOW值乘以6得到以秒为单位的时间。
% 为了得到本数据块 *第一个* 子帧的起始时刻，需要从最后一个子帧解码出的TOW中，
% 减去5个子帧的总时长 (5 * 6 = 30秒)。
TOW = bin2dec(subframe(31:47)) * 6 - 30;

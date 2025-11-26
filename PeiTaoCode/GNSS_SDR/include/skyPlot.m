function hpol = skyPlot(varargin)
% Function: skyPlot
% --------------------------------------------------------------------------
% 功能：从接收机的视角绘制“天空图”。
% 天空图显示了在指定时间内，可见卫星在天空中的位置和轨迹。
%
% 调用格式:
% h = skyPlot(AZ, EL, PRN, line_style)
%
%   输入参数:
%       AZ              - 卫星方位角矩阵 (单位: 度)。
%                         是一个二维矩阵，每一行代表一颗卫星的数据，
%                         每一列代表一个时间点的计算值。
%       EL              - 卫星仰角矩阵 (单位: 度)。
%                         维度与AZ相同，每一行代表一颗卫星的数据。
%       PRN             - 卫星的PRN号 (伪随机噪声码编号)。
%                         是一个行向量，包含了对应AZ/EL矩阵中各行的卫星编号。
%       line_style      - (可选) 绘图的线型字符串。所有卫星轨迹将使用相同的样式。
%                         例如 'r-.' (红色点划线)。
%
%   输出参数:
%       h               - 绘图对象的句柄，可用于后续修改图形属性。
%
% --------------------------------------------------------------------------


%% 1. 检查和解析输入参数 ===================================================
% axescheck是MATLAB内置函数，用于检查第一个参数是否为坐标轴句柄，并分离出数据参数
[hAxis, args, nargs] = axescheck(varargin{:});

% 检查数据参数的数量是否正确
if nargs < 3 || nargs > 4
    error('需要 3 或 4 个数据参数。') % 如果参数数量不对，则报错
elseif nargs == 3 % 如果只有3个参数
    % 将参数分配给变量az, el, prn
    [az, el, prn]   = deal(args{1:3});
    % 设置线型为'auto'，让MATLAB自动选择颜色和样式
    line_style      = 'auto';    
else % 如果有4个参数
    % 将所有4个参数分配给相应变量
    [az, el, prn, line_style] = deal(args{1:4});
end

% 检查输入是否为数值类型
if ischar(az) || ischar(el) || ischar(prn)
    error('输入参数 AZ, EL 和 PRN 必须是数值类型。');
end

% 检查方位角和仰角矩阵的维度是否一致
if ~isequal(size(az), size(el))
    error('AZ 和 EL 矩阵的维度必须相同。');
end

%% 2. 准备坐标轴和背景 =====================================================
% newplot函数会准备一个用于绘图的坐标轴。如果hAxis为空，则创建一个新的。
hAxis = newplot(hAxis);

% 获取坐标轴的X轴颜色，以便让网格线颜色与之匹配
tc = get(hAxis, 'xcolor');

% 保持当前图形，以便后续绘图命令叠加在当前图形上，而不是覆盖它
hold(hAxis, 'on');

% --- 绘制白色的圆形背景 ---
% 使用rectangle函数画一个曲率为[1 1]的矩形，这实际上会画出一个完美的圆形
% 位置[-90, -90, 180, 180]定义了一个以(0,0)为中心，半径为90的区域
rectangle('position', [-90, -90, 180, 180], ...
          'Curvature', [1 1], ...
          'facecolor', 'white', ...
          'edgecolor', tc);

%% 3. 绘制方位角网格线 (Spokes / 辐条) =====================================

% --- 计算辐条的角度 ---
% 仅需6条线即可将圆分为12个扇区（每个30度）
th = (1:6) * 2*pi / 12; % 角度 (弧度制)

% --- 将辐条端点的极坐标转换为笛卡尔坐标 ---
cst = cos(th); snt = sin(th);
cs = [cst; -cst]; % 组合一条线的两个端点的y坐标
sn = [snt; -snt]; % 组合一条线的两个端点的x坐标

% --- 绘制辐条线 ---
% 绘制6条穿过圆心的灰色虚线作为方位角网格
line(90*sn, 90*cs, 'linestyle', ':', 'color', tc, 'linewidth', 0.5, ...
    'handlevisibility', 'off'); % 'handlevisibility','off' 使其不在图例中显示

%% 4. 标注方位角刻度 (单位: 度) =========================================
% 设置标签的半径，使其位于主圆的稍外侧
rt = 1.1 * 90;

% 循环为每个辐条添加角度标签
for i = 1:max(size(th))

    % --- 在圆的上半部分（或右半部分）添加标签 (30, 60, 90...) ---
    text(rt*snt(i), rt*cst(i), int2str(i*30), ...
        'horizontalalignment', 'center', 'handlevisibility', 'off');

    % 准备圆的下半部分（或左半部分）的标签
    if i == max(size(th)) % 对应180度的对面是0/360度，这里标为0
        loc = int2str(0);
    else % 其他角度，例如30度的对面是210度 (180 + 30)
        loc = int2str(180 + i*30);
    end

    % --- 在圆的另一半添加标签 (210, 240, 270...) ---
    text(-rt*snt(i), -rt*cst(i), loc, ...
        'handlevisibility', 'off', 'horizontalalignment', 'center');
end

%% 5. 绘制仰角网格线 (同心圆) ===========================================

% --- 定义一个高分辨率的单位圆作为模板 ---
th = 0 : pi/50 : 2*pi;
xunit = cos(th);
yunit = sin(th);

% --- 绘制仰角网格线并添加刻度标签 ---
% 循环遍历仰角值，从0度（地平线）到90度（天顶），每隔15度一个圆
for elevation = 0 : 15 : 90
    % 这是核心变换：将仰角转换为绘图半径。
    % 仰角90度(天顶) -> cos(90)=0 -> 半径=0 (中心点)
    % 仰角0度(地平线) -> cos(0)=1 -> 半径=90 (最外圈)
    elevationSpherical = 90*cos((pi/180) * elevation);

    % 绘制代表该仰角的同心圆（灰色虚线）
    line(yunit * elevationSpherical, xunit * elevationSpherical, ...
        'lineStyle', ':', 'color', tc, 'linewidth', 0.5, ...
        'handlevisibility', 'off');

    % 在该同心圆的顶部添加仰角数值标签
    text(0, elevationSpherical, num2str(elevation), ...
        'BackgroundColor', 'white', 'horizontalalignment','center', ...
        'handlevisibility', 'off');
end

% --- 设置视图为二维俯视图 ---
view(0, 90);

% --- 设置坐标轴范围 ---
% 留出一些空间给标题和方位角标签
axis([-95 95 -90 101]);

%% 6. 转换卫星数据坐标并绘图 =============================================

% --- 将卫星的仰角转换为绘图半径 ---
% 应用与网格线相同的变换公式
elSpherical = 90*cos(el * pi/180);

% --- 将卫星的极坐标(方位角, 半径)转换为笛卡尔坐标(x, y) ---
% 注意：方位角0度(北)在Y轴正方向，90度(东)在X轴正方向，所以 x=r*sin(az), y=r*cos(az)
yy = elSpherical .* cos(az * pi/180);
xx = elSpherical .* sin(az * pi/180);

%% 7. 在网格上绘制卫星轨迹数据 ========================================

% 检查用户是否指定了线型
if strcmp(line_style, 'auto')
    % --- 使用MATLAB的默认线型和颜色自动绘制 ---
    % plot默认将矩阵的每一列作为一条线，而我们的数据是每行一颗卫星，因此需要转置(xx', yy')
    hpol = plot(hAxis, xx', yy', '.-');
else
    % --- 使用用户指定的线型绘制 ---
    % 所有卫星将使用相同的线型和颜色
    hpol = plot(hAxis, xx', yy', line_style);
end

% --- 标记每颗卫星的最后一个位置 ---
% 在每条轨迹的末尾画一个圆圈，表示卫星的当前位置
plot(hAxis, xx(:,end)', yy(:,end)', 'o', 'MarkerSize', 7);

% --- 在卫星的最新位置旁边放置其PRN号 ---
for i = 1:length(prn)
    if(prn(i) ~= 0) % 检查PRN号是否有效
        % 在最新位置(xx(i,end), yy(i,end))旁添加PRN号文本
        % 前面的'  '空格是为了让文本与标记点有一点偏移，避免重叠
        text(xx(i, end), yy(i, end), ['  ', int2str(prn(i))], 'color', 'b');
    end
end

%% 8. 最后的格式化调整 =================================================

% --- 确保X轴和Y轴的单位长度相同，使圆形不被压扁成椭圆 ---
axis(hAxis, 'equal');

% --- 关闭标准的笛卡尔坐标轴框和刻度，因为我们已经自绘了网格 ---
axis(hAxis, 'off');


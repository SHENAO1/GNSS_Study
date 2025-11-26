function probeData(varargin)
% Function: probeData
% 功能：绘制原始数据信息，包括：时域图、频域图和直方图。
%
% 该函数有两种调用方式：
%   probeData(settings)
% 或
%   probeData(fileName, settings)
%
% 输入:
%       fileName        - 数据文件的名称。如果未提供此参数，则从 settings 结构体中读取文件名。
%
%       settings        - 接收机设置的结构体。其中指定了数据文件类型、采样频率和默认文件名等信息。



%% 检查输入参数的数量 ======================================================
if (nargin == 1)
    % 如果只有一个输入参数，则假定该参数是 settings 结构体
    settings = deal(varargin{1});
    % 从 settings 结构体中获取文件名
    fileNameStr = settings.fileName;
   
elseif (nargin == 2)
    % 如果有两个输入参数，则第一个是文件名，第二个是 settings 结构体
    [fileNameStr, settings] = deal(varargin{1:2});
    % 检查文件名是否为字符串类型
    if ~ischar(fileNameStr)
        error('文件名必须是字符串 (File name must be a string)');
    end
else
    % 如果参数数量不是1或2，则报错
    error('不正确的参数数量 (Incorect number of arguments)');
end
    
%% 生成原始数据图表 ========================================================
% 以只读二进制模式 ('rb') 打开数据文件
[fid, message] = fopen(fileNameStr, 'rb');

if (fid > 0)
    % 如果文件成功打开 (fid > 0)
    
    % 移动文件指针到处理的起始点。这可以用于从数据记录的任意点开始信号处理（例如，对于非常大的文件）。
    % 'bof' 表示从文件开头 (beginning of file) 计算偏移量。
    fseek(fid, settings.skipNumberOfBytes, 'bof');    
    
    % 计算每个C/A码周期（1毫秒）的采样点数。
    % GPS C/A码的码率为 1.023 Mcps，码长为 1023 chips，因此码周期为 1ms。
    % (settings.codeFreqBasis / settings.codeLength) 实际上就是码重复频率，即 1kHz。
    samplesPerCode = round(settings.samplingFreq / ...
                           (settings.codeFreqBasis / settings.codeLength));
                      
    % 读取 10 毫秒 (10个码周期) 的信号数据
    % fread(文件ID, [行数, 列数], 数据类型)
    [data, count] = fread(fid, [1, 10*samplesPerCode], settings.dataType);
    
    % 关闭文件
    fclose(fid);
    
    % 检查是否成功读取了足够的数据
    if (count < 10*samplesPerCode)
        % 如果实际读取的样本数少于期望的样本数
        error('无法从数据文件中读取足够的数据 (Could not read enough data from the data file.)');
    end
    
    %--- 初始化绘图窗口 ---------------------------------------------------
    figure(100); % 创建或激活编号为100的图形窗口
    clf(100);    % 清除该窗口的内容
    
    % 创建一个时间轴，单位为秒，长度为 5 毫秒
    timeScale = 0 : 1/settings.samplingFreq : 5e-3;    
    
    %--- 绘制时域图 -------------------------------------------------
    subplot(2, 2, 1); % 在 2x2 的子图网格中，选择第 1 个位置
    % 为了看得更清楚，只绘制一小部分数据（1/50 个码周期，约 0.02ms）
    plot(1000 * timeScale(1:round(samplesPerCode/50)), ...
         data(1:round(samplesPerCode/50)));
     
    axis tight; % 紧缩坐标轴，使其刚好包裹住数据
    grid on;    % 显示网格
    title ('时域图 (Time domain plot)');
    xlabel('时间 (ms)'); 
    ylabel('幅度 (Amplitude)');
    
    %--- 绘制频域图 --------------------------------------------
    subplot(2,2,2); % 选择第 2 个子图位置
    % 使用 pwelch 函数计算并绘制功率谱密度（Welch方法）
    % data-mean(data)：在进行傅里叶变换前移除直流分量，可以使频谱图的零频部分更清晰
    % 16384, 1024, 2048：分别是窗函数长度、重叠样本数、FFT点数
    % settings.samplingFreq/1e6：将采样频率单位转换为 MHz，以便与X轴标签匹配
    pwelch(data-mean(data), 16384, 1024, 2048, settings.samplingFreq/1e6)
    
    axis tight; % 紧缩坐标轴
    grid on;    % 显示网格
    title ('频域图 (Frequency domain plot)');
    xlabel('频率 (MHz)'); 
    ylabel('幅度 (Magnitude)');
    
    %--- 绘制直方图 --------------------------------------------------------
    subplot(2, 2, 3.5); % 选择第 3 和第 4 个子图位置（横跨底部）
    % 绘制数据样本值的直方图，将数据分到 -128 到 128 的区间（bins）中
    % 这个范围强烈暗示原始数据是8位有符号整数 (int8)
    hist(data, -128:128)
    
    dmax = max(abs(data)) + 1; % 找到数据绝对值的最大值并加1，用于设置坐标轴范围
    axis tight;
    adata = axis; % 获取当前坐标轴范围
    axis([-dmax dmax adata(3) adata(4)]); % 设置对称的X轴范围
    grid on; % 显示网格
    title ('直方图 (Histogram)'); 
    xlabel('采样值 (Bin)'); 
    ylabel('数量 (Number in bin)');
else
    %=== 打开数据文件时出错 ================================
    error('无法读取文件 %s: %s.', fileNameStr, message);
end % if (fid > 0)

function caCodesTable = makeCaTable(settings)
%
% 功能: 根据提供的 "settings" 结构体中的参数，为所有32颗卫星生成C/A码。
%       生成的C/A码会根据 "settings" 中指定的采样频率进行数字化。
%       在输出的 "caCodesTable" 矩阵中，每一行代表一个卫星的C/A码，行号即为其PRN号。
%
% 用法: caCodesTable = makeCaTable(settings)
%
%   输入:
%       settings        - 包含接收机设置的结构体，需要包含以下字段：
%                         - settings.samplingFreq: 接收机的采样频率 (Hz)
%                         - settings.codeFreqBasis: C/A码的码片速率 (对于GPS C/A码，通常是 1.023e6 Hz)
%                         - settings.codeLength: C/A码的长度 (对于GPS C/A码，是 1023)
%   输出:
%       caCodesTable    - 一个矩阵，包含了所有卫星PRN的数字化C/A码。
%                         维度为 (32, samplesPerCode)。

%--- 计算每个C/A码周期内的采样点数 ------------------------------------
% C/A码的重复频率 = 码片速率 / 码长 (1.023e6 / 1023 = 1000 Hz)
% 每个码周期的采样点数 = 采样频率 / C/A码重复频率
samplesPerCode = round(settings.samplingFreq / ...
                           (settings.codeFreqBasis / settings.codeLength));

%--- 预分配输出矩阵内存，以提高函数执行速度 ---------------------------
% 创建一个 32 行 x samplesPerCode 列的全零矩阵
% 每一行将用来存储一颗卫星 (PRN 1-32) 的数字化C/A码
caCodesTable = zeros(32, samplesPerCode);
 
%--- 计算相关的时间常数 ------------------------------------------------
ts = 1 / settings.samplingFreq;   % ADC的采样周期 (秒)，即两个采样点之间的时间间隔
tc = 1 / settings.codeFreqBasis;  % C/A码单个码片的持续时间 (秒)
 
%=== 遍历所有32个卫星的PRN号 ...
for PRN = 1:32
    %--- 为给定的PRN号生成原始的C/A码 -----------------------------------
    % 调用一个外部函数来生成标准的1023个码片的C/A码序列
    caCode = generateCAcode(PRN);
 
    %% === 开始进行数字化/上采样过程 =======================================
    
    %% --- 创建一个索引数组，用于从原始C/A码中读取码片值 -----------------
    % 索引数组的长度取决于采样频率，即一个C/A码周期(1毫秒)内的采样点数。
    % 对于每个采样点，计算出它在时间上属于原始C/A码的第几个码片。
    % (ts * (1:samplesPerCode)) 计算出每个采样点的绝对时间戳。
    % ... / tc 将时间戳转换为以“码片周期”为单位的相对位置。
    % ceil(...) 向上取整，将每个采样点映射到其所属的码片索引。
    codeValueIndex = ceil((ts * (1:samplesPerCode)) / tc);
    
    %% --- 修正最后一个索引值（处理因浮点数舍入误差导致的问题）-----------
    % 由于计算误差，最后一个采样点的索引可能被计算为1024，这会超出
    % caCode 数组的边界(1-1023)。这里强制将其设为1023以避免错误。
    codeValueIndex(end) = 1023;
    
    %% --- 生成数字化（上采样后）的C/A码 ----------------------------------
    % 利用刚刚生成的索引数组 (codeValueIndex) 从原始的 caCode 码序列中“提取”值。
    % 这就相当于将1023个码片“拉伸”成了 samplesPerCode 个采样点。
    caCodesTable(PRN, :) = caCode(codeValueIndex);
    
end % for PRN = 1:32 循环结束

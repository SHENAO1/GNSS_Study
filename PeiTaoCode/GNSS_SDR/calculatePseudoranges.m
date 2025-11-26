function [pseudoranges] = calculatePseudoranges(trackResults, ...
                                                msOfTheSignal, ...
                                                channelList, settings)
%calculatePseudoranges 寻找在指定处理信号毫秒处，CHANNNELLIST 中列出的所有卫星的相对伪距。
% 伪距包含未知的接收机时钟偏移。它可以通过最小二乘定位搜索程序找到。
%
%[pseudoranges] = calculatePseudoranges(trackResults, msOfTheSignal, ...
%                                       channelList, settings)
%
%   Inputs:
%       trackResults    - 跟踪函数的输出
%       msOfTheSignal   - 伪距测量点（毫秒），在 trackResults 结构体中
%       channelList     - 要处理的通道列表
%       settings        - 接收机设置
%
%   Outputs:
%       pseudoranges    - 到卫星的相对伪距。


% %--- 设置初始传播时间为无穷大 ----------------------------------
% % travelTime = inf(1, settings.numberOfChannels);
% % 代码后面将选择最短的伪距。因此，未跟踪通道的伪距必须是最长的，例如无穷大。
% travelTime = inf(1, settings.numberOfChannels);
% 
% % 寻找每个扩频码的采样点数
% samplesPerCode = round(settings.samplingFreq / ...
%                         (settings.codeFreqBasis / settings.codeLength));
% 
% %--- 对于列表中的所有通道 ...
% for channelNr = channelList
% 
%     %--- 计算传播时间 -----------------------------------------
%     travelTime(channelNr) = ...
%         trackResults(channelNr).absoluteSample(msOfTheSignal(channelNr)) / samplesPerCode;
% end
% 
% %--- 截断传播时间并计算伪距 -------------------------------------
% % 找到传播时间中的最小值并向下取整
% minimum         = floor(min(travelTime));
% % 减去最小值并加上起始偏移量，进行相对化处理
% travelTime      = travelTime - minimum + settings.startOffset;
% 
% %--- 将传播时间转换为距离 ------------------------------------
% % pseudoranges    = travelTime * (settings.c / 1000);
% % 光速必须从米/秒转换为米/毫秒。
% pseudoranges    = travelTime * (settings.c / 1000);
%--- 设置初始传播时间为无穷大 ---
% travelTime = inf(1, settings.numberOfChannels);
% 代码后面将选择最短的伪距。因此，未跟踪通道的伪距必须是最长的，例如无穷大。
travelTime = inf(1, settings.numberOfChannels);
% 寻找每个扩频码的采样点数
samplesPerCode = round(settings.samplingFreq / ...
                        (settings.codeFreqBasis / settings.codeLength));

%--- 对于列表中的所有通道 ...
% 这个循环是解决问题的关键。它确保 channelNr 在每次迭代中都是一个标量。


% 把 channelList 强制转换成“行向量”，避免 for 一次取一整列////////////

    channelList = channelList(:).';   % 新增这一行

for channelNr = channelList
    % 在这个循环内部：
    % channelNr 是一个单一的数字，例如 5
    % trackResults(channelNr) 是 trackResults 数组中的第 5 个元素（一个结构体）
    % trackResults(channelNr).absoluteSample 是一个向量
    % msOfTheSignal(channelNr) 是 msOfTheSignal 向量中的第 5 个元素（一个标量索引）
    % 因此，下面的索引操作是合法的：vector(scalar_index)
    %--- 计算传播时间 -----------------------------------------
    travelTime(channelNr) = ...
        trackResults(channelNr).absoluteSample(msOfTheSignal(channelNr)) / samplesPerCode;
end
%--- 截断传播时间并计算伪距 -------------------------------------
% 找到传播时间中的最小值并向下取整
% 注意：这里需要忽略 inf 值，否则 min(travelTime) 总是有限值
finiteTravelTimes = travelTime(isfinite(travelTime));
if isempty(finiteTravelTimes)
    minimum = 0; % 如果所有通道都无效，避免 min 对空数组报警
else
    minimum = floor(min(finiteTravelTimes));
end
% 减去最小值并加上起始偏移量，进行相对化处理
travelTime = travelTime - minimum + settings.startOffset;
%--- 将传播时间转换为距离 ------------------------------------
% 光速必须从米/秒转换为米/毫秒。
pseudoranges = travelTime * (settings.c / 1000);
end

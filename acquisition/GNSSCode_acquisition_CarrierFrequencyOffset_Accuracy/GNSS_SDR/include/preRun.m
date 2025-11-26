function [channel] = preRun(acqResults, settings)
% Function initializes tracking channels from acquisition data. The acquired
% signals are sorted according to the signal strength. This function can be
% modified to use other satellite selection algorithms or to introduce
% acquired signal properties offsets for testing purposes.
%
% [channel] = preRun(acqResults, settings)
%
%   Inputs:
%       acqResults  - results from acquisition. (捕获阶段的结果)
%       settings    - receiver settings (接收机设置)
%
%   Outputs:
%       channel     - structure contains information for each channel (like
%                   properties of the tracked signal, channel status etc.). 
%                   (包含了每个通道信息的结构体数组)

%% Initialize all channels ================================================
% 初始化所有通道

channel                 = [];   % 清空并创建一个空的 channel 结构体

channel.PRN             = 0;    % 跟踪卫星的PRN号 (伪随机噪声码编号)
channel.acquiredFreq    = 0;    % 捕获到的载波频率，将用作数控振荡器(NCO)的中心频率
channel.codePhase       = 0;    % C/A码的起始位置（码相位）

channel.status          = '-';  % 跟踪通道的模式/状态
                                % "-" - "off" - 关闭，无信号可跟踪
                                % "T" - "Tracking" - 跟踪状态

%--- Copy initial data to all channels ------------------------------------
%--- 将上述定义的单个通道模板复制，以创建所有通道 -------------------------
channel = repmat(channel, 1, settings.numberOfChannels); % 使用 repmat 函数创建 settings.numberOfChannels 个通道

%% Copy acquisition results ===============================================
% 拷贝捕获结果到通道中

%--- Sort peaks to find strongest signals, keep the peak index information
%--- 对捕获结果的峰值度量(信号强度)进行降序排序，以找到最强的信号
[~, PRNindexes] = sort(acqResults.peakMetric, 2, 'descend');
% 第一个输出参数是排序后的峰值，这里不需要，用~忽略。
% 第二个输出参数 PRNindexes 存储了排序后各峰值对应的原始索引。
% 由于 acqResults 中的数据是按PRN号顺序存储的，这个索引其实就代表了PRN号。
% 例如，如果 PRNindexes(1) = 15, 说明 PRN 为 15 的卫星信号最强。

%--- Load information about each satellite --------------------------------
%--- 将最强卫星的信息加载到通道中 ----------------------------------------

% 确定要初始化的通道数量。数量取 "设置的最大通道数" 和 "成功捕获到的卫星数" 中的较小值。
% sum(acqResults.carrFreq > 0) 用来计算成功捕获的卫星数（通常捕获失败的卫星频率为0）。
for ii = 1:min([settings.numberOfChannels, sum(acqResults.carrFreq > 0)])
    
    % 将第 ii 个最强信号的PRN号存入第 ii 个通道
    channel(ii).PRN          = PRNindexes(ii);
    
    % 将该卫星对应的捕获载波频率存入通道
    channel(ii).acquiredFreq = acqResults.carrFreq(PRNindexes(ii));
    
    % 将该卫星对应的捕获码相位存入通道
    channel(ii).codePhase    = acqResults.codePhase(PRNindexes(ii));
    
    % 将此通道的状态设置为 'T' (Tracking)，表示该通道已激活并准备开始跟踪
    channel(ii).status       = 'T';
end

% 循环结束后，信号最强的几个卫星被分配到了通道 1, 2, 3...
% 剩下的通道状态仍然是初始的 '-' (关闭/空闲)。

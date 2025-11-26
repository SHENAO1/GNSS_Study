function [firstSubFrame, activeChnList] = findPreambles(trackResults, ...
                                                        settings)
% findPreambles 函数的功能是在每个通道的比特流中找到第一个出现的前导码。
% 通过检查前导码之间的时间间隔（6秒）以及子帧中前两个字的奇偶校验来验证前导码的有效性。
% 同时，该函数返回一个通道列表，这些通道处于跟踪状态并且在导航数据流中找到了有效的前导码。
%
% [firstSubFrame, activeChnList] = findPreambles(trackResults, settings)
%
%   输入:
%       trackResults    - 跟踪函数的输出结果结构体数组
%       settings        - 接收机设置
%
%   输出:
%       firstSubframe   - 包含每个通道第一个前导码位置的数组。该位置是从跟踪开始计数的毫秒数。
%                         如果在该通道中未检测到有效的前导码，则对应的值将设置为0。
%       activeChnList   - 包含有效前导码的通道列表。


% 可以将前导码搜索延迟到跟踪结果的稍后时间点，以避免因跟踪环路瞬态响应引起的噪声。
% 0 表示从头开始搜索。
searchStartOffset = 0;

%--- 初始化 firstSubFrame 数组 ---------------------------------------------
% 创建一个全零数组，长度为总通道数。0表示尚未找到前导码。
firstSubFrame = zeros(1, settings.numberOfChannels);

%--- 生成前导码模式 -----------------------------------------------------
% GPS L1 C/A 导航电文的前导码是 8位 的固定模式: 10001011。
% 这里使用 -1 代表 1，+1 代表 0（或相反，这取决于跟踪环路的输出极性）。
% abs() 函数会在后面处理极性模糊问题。
preamble_bits = [1 -1 -1 -1 1 -1 1 1]; 

% "上采样"前导码 - GPS导航数据每比特持续20ms。
% 假设跟踪结果是每1ms一个样本，因此每个比特对应20个样本。
% kron函数将preamble_bits中的每个元素重复20次，生成一个160个样本长的标准前导码波形。
preamble_ms = kron(preamble_bits, ones(1, 20));

%--- 创建一个不包括未跟踪通道的通道列表 ---------------------------------
% trackResults.status 不等于 '-' 表示该通道正在成功跟踪卫星信号。
activeChnList = find([trackResults.status] ~= '-');

%=== 对所有正在跟踪的通道进行处理 ...
for channelNr = activeChnList

%% 将跟踪输出与前导码进行互相关 ================================
    % 读取跟踪的输出。这里包含了解调后的导航比特。
    % 为了避开跟踪环路建立初期的瞬态噪声，可以跳过记录的开头部分。
    bits = trackResults(channelNr).I_P(1 + searchStartOffset : end);

    % 对输出进行门限判决，将其转换为 -1 和 +1 的硬判决比特。
    bits(bits > 0)  =  1;
    bits(bits <= 0) = -1;

    % 将硬判决后的比特流与标准前导码波形进行互相关。
    % 相关峰值出现的位置就是疑似前导码的位置。
    tlmXcorrResult = xcorr(bits, preamble_ms);

%% 找到所有疑似前导码模式的起始点 ================================
    clear index
    clear index2

    % 计算互相关结果的长度，其中心点是零延迟位置。
    xcorrLength = (length(tlmXcorrResult) +  1) /2;

    %--- 寻找前导码开始的索引/毫秒数 ------------------------
    % 在互相关结果的后半部分寻找峰值。
    % abs()用于处理180度相位模糊（即比特反转），这样无论前导码是正的还是反的都能找到。
    % 153 是一个门限值。理想情况下，一个完美的160个样本的匹配相关峰值为160。
    % 153 允许约4%的错误（160*0.956 ≈ 153），以适应噪声环境。
    % index 存储了所有疑似前导码的起始时间（单位：毫秒）。
    index = find(...
        abs(tlmXcorrResult(xcorrLength : xcorrLength * 2 - 1)) > 153)' + ...
        searchStartOffset;

%% 分析检测到的疑似前导码模式 ================================
    for i = 1:size(index, 1) % 对每一个疑似位置

        %--- 计算当前疑似位置与所有其他疑似位置之间的时间差。
        % 如果时间差为6000毫秒（一个GPS子帧的长度），则通过校验两个GPS字的奇偶性进行进一步验证。
        
        index2 = index - index(i);

        % 检查是否存在时间差恰好为6000ms的另一个疑似前导码。
        % 这是验证前导码真实性的强力证据。
        if (~isempty(find(index2 == 6000, 1)))

            %=== 重新读取比特值以进行前导码验证 ==============
            % 前导码的出现通过检查子帧中前两个字的奇偶性来验证。
            % 此时假定比特边界已知。因此，将20ms内的比特值相加（积分），以提高在噪声信号下的接收机性能。
            % 总共需要读取62个比特：
            % 前一个子帧的最后2个比特用于奇偶校验；
            % 后面跟着的60个比特是前两个30比特的字（TLM遥测字和HOW交接字）。
            % index(i) 指向TLM字的开始，所以向前推40ms（2比特）来获取前一个字的最后两位。
            bits = trackResults(channelNr).I_P(index(i)-40 : ...
                                               index(i) + 20 * 60 -1)';

            %--- 将每个比特的20个采样值进行积分 ------------------------
            % 将一维向量重塑为 20xN 的矩阵，其中每列代表一个比特。
            bits = reshape(bits, 20, (size(bits, 1) / 20));
            % 对每列求和，实现“积分与倾泄”，得到每个比特的“软”值，抗噪能力更强。
            bits = sum(bits);

            % 现在对积分后的值进行门限判决，得到 -1 和 +1 的硬判决比特。
            bits(bits > 0)  = 1;
            bits(bits <= 0) = -1;

            %--- 检查TLM和HOW字的奇偶性 ----------------
            % navPartyChk 是一个执行GPS奇偶校验的函数。
            % 检查第一个字（前一字的最后2比特 + TLM字的30比特）。
            % 并且检查第二个字（TLM字的最后2比特 + HOW字的30比特）。
            if (navPartyChk(bits(1:32)) ~= 0) && ...
               (navPartyChk(bits(31:62)) ~= 0)
                % 奇偶校验通过。记录此前导码的起始位置。
                % 跳过该通道剩余的疑似前导码检查，处理下一个通道。
                
                firstSubFrame(channelNr) = index(i);
                break; % 成功找到，跳出内层循环
            end % if 奇偶校验通过 ...
            
        end % if (~isempty(find(index2 == 6000)))
    end % for i = 1:size(index)

    % 如果没有检测到有效的序言，则将通道从活动通道列表中排除
    if firstSubFrame(channelNr) == 0
        
        % 将通道从后续处理中排除。因为它不包含任何有效的前导码，
        % 因此无法为其进行后续操作（如导航电文解码）。
        activeChnList = setdiff(activeChnList, channelNr);
        
        % 在控制台显示提示信息
        disp(['在通道 ', num2str(channelNr), ' 中未找到有效的前导码!']);
    end
    
end % for channelNr = activeChnList (结束所有通道的循环)

function showChannelStatus(channel, settings)
% 作用: 在命令行窗口中以表格形式打印所有通道的状态。
%
% 调用格式:
% showChannelStatus(channel, settings)
%
% 输入参数:
%       channel     - 结构体数组，包含每个通道的数据。它在初始化和信号处理（跟踪部分）时被使用。
%       settings    - 结构体，包含接收机的全局设置。


% 使用 fprintf 函数打印表格的顶部边框和标题行
fprintf('\n*=========*=====*===============*===========*=============*========*\n');
fprintf(  '| Channel | PRN |   Frequency   |  Doppler  | Code Offset | Status |\n');
fprintf(  '*=========*=====*===============*===========*=============*========*\n');

% 遍历 settings.numberOfChannels 中定义的所有通道
for channelNr = 1 : settings.numberOfChannels
    
    % 检查通道状态。如果状态不是'-'，说明该通道是活动的或正在处理信号。
    if (channel(channelNr).status ~= '-')
        % 如果通道是活动的，则格式化并打印该通道的详细信息。
        fprintf('|      %2d | %3d |  %2.5e |   %5.0f   |    %6d   |     %1s  |\n', ...
                channelNr, ...                                % %2d: 通道号
                channel(channelNr).PRN, ...                   % %3d: 卫星的PRN号 (伪随机噪声码)，即卫星ID
                channel(channelNr).acquiredFreq, ...          % %2.5e: 捕获到的信号频率 (Hz)，包含多普勒频移
                channel(channelNr).acquiredFreq - settings.IF, ... % %5.0f: 多普勒频移 (Hz)，通过捕获频率减去中频计算得出
                channel(channelNr).codePhase, ...             % %6d: C/A码相位偏移 (单位是码片)
                channel(channelNr).status);                   % %1s: 通道状态 (例如 'T' 代表跟踪 Tracking)
    else
        % 如果通道状态是'-'，则表示该通道处于关闭或非活动状态。
        % 打印一行占位符，表示该通道已关闭 ("Off")。
        fprintf('|      %2d | --- |  ------------ |   -----   |    ------   |   Off  |\n', ...
                channelNr);
    end
end

% 打印表格的底部边框，并添加两个换行符以美化输出格式。
fprintf('*=========*=====*===============*===========*=============*========*\n\n');

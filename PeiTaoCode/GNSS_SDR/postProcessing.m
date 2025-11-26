% 脚本 postProcessing.m 用于处理来自指定数据文件（在 settings 中设置）的原始信号，
% 它以37秒的数据块为单位进行操作。
%
% 首先，它运行捕获代码，识别文件中的卫星。
% 然后，对每颗卫星的码和载波进行跟踪，并存储每1毫秒的累加结果。
% 在处理完37秒数据块中的所有卫星后，调用 postNavigation 函数。
% 该函数计算伪距并尝试进行位置解算。最后，为该数据块绘制结果图。

%
% 1.1) 打开用于处理的数据文件，并将文件指针移动到期望的起始点。
%
% 2.1) 捕获卫星
%
% 3.1) 初始化通道 (通过 preRun.m)。
% 3.2) 将通道结构体和文件标识符传递给跟踪函数。跟踪函数将读取并处理数据。
% 跟踪结果存储在 trackResults 结构体中。可以按如下方式访问结果
% (结果是每毫秒存储一次的):
% trackResults(通道号).XXX(起始毫秒 : 结束毫秒),
% 其中 XXX 是结果的字段名 (例如 I_P, codePhase 等)。


% 4) 将跟踪结果传递给导航解算函数。该函数将解码导航电文，计算卫星位置，
% 测量伪距，并最终解算出接收机位置。


% 5) 绘制结果图。

%% Initialization =========================================================
% %% 初始化 ===============================================================
disp ('Starting processing...');
disp ('开始处理...');

% --- 打开在 settings 中指定的数据文件 ---
% 'rb' 表示以二进制只读模式打开
[fid, message] = fopen(settings.fileName, 'rb');

% If success, then process the data
% 如果文件成功打开 (fid > 0)，则处理数据
if (fid > 0)
  
    % 移动处理的起始点。这可以用于从数据记录的任意点开始信号处理
    % (例如，对于长记录或分块处理信号很有用)。
    % 'bof' 表示从文件开头开始计算偏移量。
    fseek(fid, settings.skipNumberOfBytes, 'bof');

%% 信号捕获 ==============================================================

    % Do acquisition if it is not disabled in settings or if the variable
    % acqResults does not exist.
    % 如果 settings 中未禁用捕获 (skipAcquisition == 0)，或者工作区中不存在 
    % acqResults 变量，则执行捕获。
    % 这样可以避免在重复运行时重复捕获。
    if ((settings.skipAcquisition == 0) || ~exist('acqResults', 'var'))
      
        % Find number of samples per spreading code
        % 计算每个C/A码周期（1毫秒）的采样点数
        samplesPerCode = round(settings.samplingFreq / ...
                           (settings.codeFreqBasis / settings.codeLength));
      
        % Read data for acquisition. 11ms of signal are needed for the fine
        % frequency estimation
        % 读取用于捕获的数据。精细频率估计需要11毫秒的信号长度。
        data = fread(fid, 11*samplesPerCode, settings.dataType)';

        %--- Do the acquisition -------------------------------------------
        %--- 执行捕获 -------------------------------------------------------
        disp ('   Acquiring satellites...');
        disp ('   正在捕获卫星...');
        acqResults = acquisition(data, settings);

        % --- 绘制捕获结果 ---
        plotAcquisition(acqResults);
    end

    %% 初始化通道并准备运行 ================================================

    % Start further processing only if a GNSS signal was acquired (the
    % field FREQUENCY will be set to 0 for all not acquired signals)
    % 仅当至少捕获到一个GNSS信号时，才开始后续处理。
    % 对于未捕获到的信号，其载波频率(carrFreq)字段将被设置为0。
    if (any(acqResults.carrFreq))
        % --- 根据捕获结果初始化跟踪通道 ---
        channel = preRun(acqResults, settings);
        % --- 显示已初始化通道的状态 ---
        showChannelStatus(channel, settings);
    else
        % No satellites to track, exit
        % 没有卫星可跟踪，退出程序
        disp('No GNSS signals detected, signal processing finished.');
        disp('未检测到GNSS信号，信号处理结束。');
        trackResults = [];
        return;
    end

%% Track the signal =======================================================
% %% 信号跟踪 ==============================================================
    startTime = now; % 记录开始时间
    disp (['   Tracking started at ', datestr(startTime)]);
    disp (['   跟踪开始于 ', datestr(startTime)]);

    % Process all channels for given data block
    % 对给定数据块的所有通道进行跟踪处理
    [trackResults, channel] = tracking(fid, channel, settings);

    % Close the data file
    % 关闭数据文件
    fclose(fid);
  
    % 显示跟踪所花费的时间, 格式为 HH:MM:SS
    disp(['   Tracking is over (elapsed time ', ...
                                        datestr(now - startTime, 13), ')'])
    disp(['   跟踪结束 (耗时 ', datestr(now - startTime, 13), ')'])   

    % Auto save the acquisition & tracking results to a file to allow
    % running the positioning solution afterwards.
    % 自动将捕获和跟踪结果保存到文件中，以便之后可以直接运行定位解算部分。
    disp('   Saving Acq & Tracking results to file "trackingResults.mat"')
    disp('   正在将捕获和跟踪结果保存到 "trackingResults.mat" 文件中')
    save('trackingResults', ...
                      'trackResults', 'settings', 'acqResults', 'channel');                

%% Calculate navigation solutions =========================================
% %% 计算导航解 ============================================================
    disp('   Calculating navigation solutions...');
    disp('   正在计算导航解...');
    navSolutions = postNavigation(trackResults, settings);

    disp('   Processing is complete for this data block');
    disp('   此数据块处理完毕');

%% Plot all results ===================================================
% %% 绘制所有结果 =========================================================
    disp ('   Ploting results...');
    disp ('   正在绘制结果...');
  
    % --- 如果设置为 true, 则绘制跟踪结果 ---
    if settings.plotTracking
        plotTracking(1:settings.numberOfChannels, trackResults, settings);
    end

    % --- 绘制导航结果 ---
    plotNavigation(navSolutions, settings);

    disp('Post processing of the signal is over.');
    disp('信号后处理全部结束。');

else
    % Error while opening the data file.
    % 打开数据文件时出错。
    error('无法读取文件 %s: %s.', settings.fileName, message);
end % if (fid > 0)
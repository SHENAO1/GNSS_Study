function plotCodePhaseShift(searchMatrix, codePhaseIdx, prn)
%   绘制围绕捕获到的码相位峰值的一维相关器输出。
%   这通常会显示一个三角形或近似Sinc函数形状的峰值。
%
%   输入:
%     searchMatrix: 来自 acquisition_2 的二维搜索矩阵 (频率 x 码相位)
%     codePhaseIdx: 捕获到的码相位索引
%     prn: 卫星的 PRN 号

    % --- 确定绘制范围 ---
    % 我们希望绘制峰值左右各 50 个采样点 (例如，总共 101 个点)
    halfRange = 50;
    
    % 确保绘制范围在矩阵边界内
    startIdx = max(1, codePhaseIdx - halfRange);
    endIdx = min(size(searchMatrix, 2), codePhaseIdx + halfRange);
    
    % 如果捕获到的频率索引大于 0，我们假设它是一个被捕获的频率。
    % 绘制捕获频率行上的相关幅度。
    % 注意: 在 acqResults 中，我们只存储了峰值频率。
    % 这里我们绘制整个搜索矩阵中最大的那个峰值频率行。
    
    % 1. 找到该矩阵中的最大相关值和它的索引 (freqIdx)
    [~, maxRowIdx] = max(max(searchMatrix, [], 2));
    
    % 2. 提取该频率行的数据
    corrVector = searchMatrix(maxRowIdx, :);
    
    % 3. 提取用于绘图的子集
    plotData = corrVector(startIdx:endIdx);
    
    % 4. 码相位轴 (以采样点为单位)
    codePhaseAxis = startIdx:endIdx;

    % --- 绘图 ---
    figure;
    
    % 绘制一维相关曲线
    plot(codePhaseAxis, plotData, 'b-');
    
    % 标记捕获到的峰值位置
    hold on;
    scatter(codePhaseIdx, corrVector(codePhaseIdx), 50, 'r', 'filled');
    hold off;
    
    % 添加标签和标题
    xlabel('码相位 [采样点]');
    ylabel('相关幅度');
    title(sprintf('PRN %i - 码相位位移相关峰', prn));
    grid on;
    axis tight;
    
end
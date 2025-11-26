function intNumber = twosComp2dec(binaryNumber)
% TWOSCOMP2DEC(binaryNumber) 将一个二进制补码转换为十进制整数。
% 输入的 BINNUMBER 是一个字符串类型（例如 '1011'），表示一个二进制数。
%
% 语法:
% intNumber = twosComp2dec(binaryNumber)
%
% 输出:
% intNumber: 转换后的十进制整数。

%--- 检查输入是否为字符串 -------------------------------------------------
% MATLAB 中推荐使用 ischar，但 isstr 也可以工作
if ~ischar(binaryNumber) && ~isstring(binaryNumber)
    error('输入必须是字符数组或字符串 (Input must be a character array or a string).');
end

%--- 将二进制字符串转换为无符号十进制数 ---------------------------------
% bin2dec 函数总是将输入看作一个无符号数来进行转换。
% 例如，bin2dec('1111') 会得到 15。
intNumber = bin2dec(binaryNumber);

%--- 如果这是一个负数（即最高位为1），则进行修正 -------------------------
% 在二进制补码表示法中，最高有效位（Most Significant Bit, MSB）为 '1' 代表负数。
if binaryNumber(1) == '1'
    % 获取二进制数的位数 (N)
    numBits = strlength(binaryNumber); % 使用 strlength 更现代，也适用于 char 和 string
    
    % 修正公式: 正确的负数值 = (无符号数值) - 2^N
    % 这是利用了负数的补码等于 2^N 减去其绝对值这一数学原理反推得到的。
    intNumber = intNumber - 2^numBits;
end

% 函数结束，intNumber 中已存储了最终结果。

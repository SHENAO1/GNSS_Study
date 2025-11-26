function result = invert(data)
% Inverts the binary input-string so that 0 becomes 1 and 1 becomes 0.
%
% result = invert(data)

% --- 开始分析 ---

% 1. 获取输入二进制字符串的长度。
% 例如，如果 data 是 '10110'，那么 dataLength 就是 5。
dataLength = length(data);

% 2. 创建一个临时字符数组(字符串)，其长度与输入数据相同，并且所有字符都是 '1'。
% 这一步是为了生成一个“掩码”(mask)。
% 例如，如果 dataLength 是 5，那么 temp 就是 '11111'。
temp(1:dataLength) = '1';

% 3. 将这个全'1'的字符串转换为一个十进制整数。这个数将作为我们的“反转掩码”。
% bin2dec 是 "binary to decimal" 的缩写。
% 例如，'11111' 转换为十进制是 31。所以 invertMask 的值是 31。
invertMask = bin2dec(char(temp));

% 4. 这是核心操作步骤。
%    a. bin2dec(data): 首先，将输入的二进制字符串'data'也转换为十进制数。
%       例如，'10110' 转换为十进制是 22。
%    b. bitxor(..., invertMask): 然后，对两个十进制数进行按位异或(XOR)操作。
%       异或(XOR)的规则是：相同为0，不同为1。
%       当一个位与'1'进行异或时，会发生翻转：0 XOR 1 = 1, 1 XOR 1 = 0。
%       这正是我们想要的效果！
%       例如 (二进制表示):
%         10110  (十进制 22)
%       XOR 11111  (十进制 31, 我们的掩码)
%       -------
%       = 01001  (十进制 9)
%    c. dec2bin(..., dataLength): 最后，将异或操作得到的结果（一个十进制数）转换回二进制字符串。
%       第二个参数 dataLength 至关重要，它确保输出的字符串长度与输入一致，
%       如果结果的位数不足，会在前面补上'0'。
%       例如，dec2bin(9) 的结果是 '1001'，但因为 dataLength 是 5，
%       所以最终结果是 '01001'。
result = dec2bin(bitxor(bin2dec(data), invertMask), dataLength);

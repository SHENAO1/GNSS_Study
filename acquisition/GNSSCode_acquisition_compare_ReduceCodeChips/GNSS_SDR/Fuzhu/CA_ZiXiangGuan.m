clc; clear; close all;

%% 1. 参数定义
N = 1023;           % 序列长度 (例如 m序列的周期 N)
Tc = 1;           % 码片宽度 (Chip duration)
T_period = N * Tc; % 整个序列的周期

% 定义时间轴 tau
% 我们画 3 个周期，以便观察其周期性
tau = -1.5*T_period : 0.01 : 1.5*T_period;

%% 2. 计算自相关函数 r_p(tau)
% 核心思路：由于公式中包含与 delta 函数串的卷积，这意味着函数是周期的。
% 我们只需要计算 tau 距离最近的“整数倍周期”的距离，代入三角函数即可。

% 计算 tau 距离最近的峰值中心 (0, T, -T, 2T...) 的绝对距离
% round(tau/T_period) 找到也就是第几个周期 m
distance_to_peak = abs(tau - round(tau/T_period) * T_period);

% 定义三角函数 r_Lambda (范围在 -Tc 到 Tc 之间为三角形，其余为0)
% r_Lambda = 1 - |tau|/Tc, 且仅在 |tau| < Tc 时有效
r_lambda = max(0, 1 - distance_to_peak/Tc);

% 代入完整公式
% r_p = -1/N + ((N+1)/N) * r_lambda
r_p = -1/N + ((N+1)/N) * r_lambda;

%% 3. 绘图
figure('Color', 'w');
plot(tau, r_p, 'b', 'LineWidth', 2); hold on;

% 添加辅助线
yline(1, '--g', 'Peak = 1');                % 理论峰值
yline(-1/N, '--r', ['Side-lobe = -1/' num2str(N)]); % 旁瓣值
xline(0, ':k');

% 格式美化
grid on;
title(['周期性自相关函数 r_p(\tau) (N=' num2str(N) ')']);
xlabel('时延 \tau (Chips)');
ylabel('幅值');
ylim([-0.2 1.2]); % 设置Y轴范围以便观察

% 标注关键点
legend('自相关函数', '峰值 (1)', '旁瓣 (-1/N)');
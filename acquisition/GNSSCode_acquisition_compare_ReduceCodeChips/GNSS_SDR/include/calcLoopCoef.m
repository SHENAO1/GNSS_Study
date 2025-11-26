function [tau1, tau2] = calcLoopCoef(LBW, zeta, k)
% Function: calcLoopCoef
% 功能：计算锁相环(PLL)或锁数环(DLL)的环路滤波器系数。
%
% 描述：
% 这个函数根据给定的环路性能指标（噪声带宽、阻尼比）和环路增益，
% 计算出二阶环路中比例积分(PI)滤波器的两个关键时间常数 tau1 和 tau2。
% 这些系数用于实际的电路或算法设计中，以实现期望的环路动态响应和噪声性能。
%
% 函数调用格式：
% [tau1, tau2] = calcLoopCoef(LBW, zeta, k)
%
%   输入参数 (Inputs):
%       LBW           - 环路噪声带宽 (Loop Noise Bandwidth)，单位通常是 rad/s (弧度/秒)。
%                       它衡量了环路的带宽，决定了环路对相位变化的跟踪速度和对噪声的抑制能力。
%       zeta          - 阻尼比 (Damping Ratio)，无量纲。
%                       它决定了环路阶跃响应的瞬态特性（如超调和振荡）。
%                       通常取值在 0.707 附近。
%       k             - 环路总增益 (Loop Gain)，由鉴相器增益、电荷泵增益、VCO增益等串联而成。
%
%   输出参数 (Outputs):
%       tau1, tau2    - 环路滤波器的系数 (时间常数)。
%                       对于一个传递函数为 F(s) = (1 + s*tau2) / (s*tau1) 的无源PI滤波器，
%                       或者相关的有源PI滤波器结构：
%                       - tau2 决定了零点位置 (-1/tau2)，与比例路径相关。
%                       - tau1 决定了积分器增益 (1/tau1)，与积分路径相关。
 


% 步骤1: 求解自然角频率 (Solve for natural frequency, Wn)
% 这是一个经典的近似公式，它建立了环路噪声带宽(LBW)、阻尼比(zeta)和自然频率(Wn)之间的关系。
% 该公式来源于二阶系统的噪声带宽积分近似：B_L = (Wn/2) * (zeta + 1/(4*zeta))。
% 这里是反过来，根据期望的 B_L (即LBW) 和 zeta 来求解 Wn。
% 注意：这里的 LBW 单位应为 rad/s。如果输入的是 Hz，需要先乘以 2*pi。
Wn = LBW * 8 * zeta / (4 * zeta^2 + 1);

% 步骤2: 求解环路滤波器时间常数 tau1 和 tau2 (solve for t1 & t2)

% 根据二阶PLL的特征方程与标准二阶系统对比，可以得到 Wn^2 = k / tau1。
% 从此关系式可以求解 tau1。tau1 主要与环路中的积分部分相关。
tau1 = k / (Wn * Wn);

% 同样，通过对比可以得到 2 * zeta * Wn = k * tau2 / tau1。
% 结合上一步的 Wn^2 = k / tau1，可以消去 k 和 tau1，得到 tau2 = 2 * zeta / Wn。
% tau2 主要与环路中的比例部分相关，它在频率响应中引入一个零点，以保证环路稳定。
tau2 = 2.0 * zeta / Wn;

% 函数结束

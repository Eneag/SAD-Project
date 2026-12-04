%% 6 Digital Fine Sun Sensor (nanoSSOC-D60: sigma < 0.1 deg, 3sigma < 0.5 deg)
clear; clc; close all;

model_name = 'FineSunSensValidation';
load_system(model_name);

% Sun Sensor & Orbit Parameters
Ts_sun    = 0.1;
N_bit_sun = 12;
FSR_sun   = 2;
LSB_sun   = FSR_sun / (2^N_bit_sun);
noise_seed = [101; 202; 303];

rng(42);

mis_max   = deg2rad(0.15);
theta_mis = (2*rand(3,1) - 1) * mis_max;
theta_skew = [  0           -theta_mis(3)  theta_mis(2);
               theta_mis(3)  0            -theta_mis(1);
              -theta_mis(2)  theta_mis(1)  0          ];
A_eps = eye(3) - theta_skew;

bias_max = deg2rad(0.18);
b_sun    = (2*rand(3,1) - 1) * bias_max;

sigma_sun = deg2rad(0.05);

R_earth = 6371.2;
h_orb   = 575;
R_orb   = R_earth + h_orb;
w_sun   = 2*pi / (365.25*86400);
eps_ecl     = deg2rad(23.44); % rad
lambda_sun0 = 0;   % [rad] Initial solar ecliptic longitude at t=0 
                   % 0 == Vernal Equinox; pi/2 == summer solstice;
                   % pi == autumn;        3*pi/2 == winter;   


%% Test 1: Boresight Pointing (0 deg)
r_N_in  = [R_orb; 0; 0];
A_BN_in = eye(3);

simOut1 = sim(model_name, 'StopTime', '20');
[t_1, s_id_1, s_ms_1] = extract_ts(simOut1, Ts_sun);

dot_1 = max(-1, min(1, sum(s_id_1 .* s_ms_1, 1)));
err_1 = rad2deg(acos(dot_1));

%% Test 2: Corner Worst-Case (54.7 deg)
r_N_in  = [R_orb; 0; 0];
psi_c   = deg2rad(45);
theta_c = -asin(1/sqrt(3));
R_z     = [cos(psi_c) sin(psi_c) 0; -sin(psi_c) cos(psi_c) 0; 0 0 1];
R_y     = [cos(theta_c) 0 -sin(theta_c); 0 1 0; sin(theta_c) 0 cos(theta_c)];
A_BN_in = R_z * R_y;

simOut2 = sim(model_name, 'StopTime', '20');
[t_2, s_id_2, s_ms_2] = extract_ts(simOut2, Ts_sun);

dot_2 = max(-1, min(1, sum(s_id_2 .* s_ms_2, 1)));
err_2 = rad2deg(acos(dot_2));

%% Test 3: Eclipse Check
r_N_in  = [-R_orb; 0; 0];
A_BN_in = eye(3);

simOut3 = sim(model_name, 'StopTime', '10');
[~, s_id_3, s_ms_3] = extract_ts(simOut3, Ts_sun);

%% Test 4: Ideal vs Measured Comparison (100 s)
r_N_in = [0; R_orb; 0];
yaw    = deg2rad(25);
pitch  = deg2rad(15);
roll   = deg2rad(-10);

Rz = [cos(yaw) sin(yaw) 0; -sin(yaw) cos(yaw) 0; 0 0 1];
Ry = [cos(pitch) 0 -sin(pitch); 0 1 0; sin(pitch) 0 cos(pitch)];
Rx = [1 0 0; 0 cos(roll) sin(roll); 0 -sin(roll) cos(roll)];
A_BN_in = Rx * Ry * Rz;

simOut4 = sim(model_name, 'StopTime', '100');
[t_4, s_id_4, s_ms_4] = extract_ts(simOut4, Ts_sun);

dot_4 = max(-1, min(1, sum(s_id_4 .* s_ms_4, 1)));
err_4 = rad2deg(acos(dot_4));

%% Test 5: Full-Sphere Statistical Sweep (300 random attitudes)
r_N_in = [R_orb; 0; 0];
N_runs = 300;

all_light_angles = [];
all_errors_deg   = [];
all_norm_id      = [];
all_norm_ms      = [];

for k = 1:N_runs
    [Q, R] = qr(randn(3));
    Q = Q * diag(sign(diag(R)));
    if det(Q) < 0, Q(:,1) = -Q(:,1); end
    A_BN_in = Q;

    simOut_k = sim(model_name, 'StopTime', '1');
    [~, s_id_k, s_ms_k] = extract_ts(simOut_k, Ts_sun);

    dp_k  = max(-1, min(1, sum(s_id_k .* s_ms_k, 1)));
    err_k = rad2deg(acos(dp_k));
    la_k  = rad2deg(acos(min(1, max(abs(s_id_k), [], 1))));

    all_light_angles = [all_light_angles, la_k];
    all_errors_deg   = [all_errors_deg, err_k];
    all_norm_id      = [all_norm_id, vecnorm(s_id_k, 2, 1)];
    all_norm_ms      = [all_norm_ms, vecnorm(s_ms_k, 2, 1)];
end

p997_err = prctile(all_errors_deg, 99.7);

%% Validation Report
fprintf('               FINE SUN SENSOR (nanoSSOC-D60) VALIDATION            \n');

fprintf('\n[1] UNIT VECTOR (VERSOR) INTEGRITY CHECK (Sunlit Phase)\n');
fprintf('    - Ideal vector norm    : min = %.6f | max = %.6f (Expected: 1.000000)\n', min(all_norm_id), max(all_norm_id));
fprintf('    - Measured vector norm : min = %.6f | max = %.6f (Expected: 1.000000)\n', min(all_norm_ms), max(all_norm_ms));

fprintf('\n[2] POINTING ERROR BY OPERATING CONDITION\n');
fprintf('    - Test 1 (Boresight, 0 deg)  : Mean = %.3f deg | Std (Precision) = %.3f deg | Max = %.3f deg\n', mean(err_1), std(err_1), max(err_1));
fprintf('    - Test 2 (Corner, 54.7 deg)  : Mean = %.3f deg | Std = %.3f deg | Max = %.3f deg\n', mean(err_2), std(err_2), max(err_2));
fprintf('    - Test 4 (Generic attitude)  : Mean = %.3f deg | Std = %.3f deg | Max = %.3f deg\n', mean(err_4), std(err_4), max(err_4));

fprintf('\n[3] ECLIPSE LOGIC CHECK (Test 3 - Earth Shadow)\n');
fprintf('    - Ideal vector norm    : %.6f\n', max(vecnorm(s_id_3, 2, 1)));
fprintf('    - Measured vector norm : %.6f (Expected: 0.000000)\n', max(vecnorm(s_ms_3, 2, 1)));

fprintf('\n[4] GLOBAL 4*PI STERADIAN PERFORMANCE vs. DATASHEET (%d samples)\n', numel(all_errors_deg));
fprintf('    - Mean Error (Accuracy)      : %.3f deg\n', mean(all_errors_deg));
fprintf('    - Static Precision (Test 1)  : %.3f deg (Datasheet Precision: < 0.100 deg)\n', std(err_1));
fprintf('    - 99.7%% Bound (3-sigma)      : %.3f deg (Datasheet Accuracy : < 0.500 deg)\n', p997_err);

%% Plots
figure('Color', 'w');
labels = {'s_{B,x} [-]', 's_{B,y} [-]', 's_{B,z} [-]'};
for i = 1:3
    subplot(3, 1, i);
    plot(t_4, s_id_4(i,:), 'k-', 'LineWidth', 1.4); hold on;
    stairs(t_4, s_ms_4(i,:), 'r--', 'LineWidth', 1.0);
    grid on; ylabel(labels{i});
    if i == 1
        title('Ideal vs. Measured Sun Direction');
        legend('Ideal', 'Measured', 'Location', 'best');
    end
end
xlabel('Time [s]');

figure('Color', 'w');
plot(t_1, err_1, 'b-', 'LineWidth', 1.2); hold on;
plot(t_2, err_2, 'Color', [0.85 0.33 0.10], 'LineWidth', 1.2);
yline(0.5, '--r', 'LineWidth', 1.5, 'Label', 'Datasheet Limit (0.5 deg)');
grid on;
xlabel('Time [s]'); ylabel('Pointing Error [deg]');
title('Pointing Error: Boresight vs. Corner');
legend('0 deg (Boresight)', '54.7 deg (Corner)', 'Location', 'best');
ylim([0 0.7]);

figure('Color', 'w');
scatter(all_light_angles, all_errors_deg, 10, [0.10 0.25 0.48], 'filled', 'MarkerFaceAlpha', 0.45);
hold on; grid on;
yline(0.5, '--r', 'LineWidth', 1.5, 'Label', 'Datasheet Limit (0.5 deg, 3\sigma)', ...
      'LabelHorizontalAlignment', 'right', 'LabelVerticalAlignment', 'top');
yline(p997_err, ':k', 'LineWidth', 1.3, ...
      'Label', sprintf('Simulated 99.7%% = %.3f deg', p997_err), ...
      'LabelHorizontalAlignment', 'left', 'LabelVerticalAlignment', 'bottom');
xlabel('Light Angle [deg]');
ylabel('Measurement Error [deg]');
title('Measurement Error vs. Light Angle');
xlim([0 56]); ylim([0 0.7]);

figure('Color', 'w');
histogram(all_errors_deg, 35, 'Normalization', 'pdf', 'FaceColor', [0.78 0.78 0.78], 'EdgeColor', 'k');
hold on; grid on;
xline(mean(all_errors_deg), '-b', 'LineWidth', 2, ...
      'Label', sprintf('Mean = %.3f deg', mean(all_errors_deg)));
xline(p997_err, '--r', 'LineWidth', 2, ...
      'Label', sprintf('99.7%% = %.3f deg', p997_err));
xlabel('Measurement Error [deg]');
ylabel('Probability Density [-]');
title('FSS Error Distribution');

%% Helper Function
function [t_grid, s_id, s_ms] = extract_ts(simOut, Ts)
    ts_id = simOut.s_B_ideal_out;
    ts_ms = simOut.s_B_meas_out;
    
    t_grid = (0:Ts:ts_ms.Time(end)).';
    ts_id_r = resample(ts_id, t_grid);
    ts_ms_r = resample(ts_ms, t_grid, 'zoh');
    
    s_id = squeeze(ts_id_r.Data);
    s_ms = squeeze(ts_ms_r.Data);
    
    if size(s_id, 1) ~= 3, s_id = s_id.'; end
    if size(s_ms, 1) ~= 3, s_ms = s_ms.'; end
    t_grid = t_grid.';
end
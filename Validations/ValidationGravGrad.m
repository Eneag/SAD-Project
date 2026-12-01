clear; clc; close all;

mu_earth = 398600.435507;   % [km^3/s^2]
R_earth  = 6371.2;  % E [km]
Altitude = 575;  %  [km]
R = R_earth + Altitude;%  [km]
e = 0.001;%  [-]
i_inc = deg2rad(97.7);  %  [rad]


Ix = 0.0067;
Iy = 0.0333;
Iz = 0.0350;

model = 'GravGradValidation';
load_system(model);

% Backup 
e0 = e; i0 = i_inc; Ix0 = Ix; Iy0 = Iy; Iz0 = Iz;
atol = 1e-18;
rtol = 1e-12;

% Circular equatorial reference orbit (e = 0, i = 0, w = 0, RAAN = 0, theta = 0)
e = 0; i_inc = 0;
w_in = 0; RAAN_in = 0; theta_in = 0;

test_names = { ...
    '1. Radial Alignment (c=[1;0;0])', ...
    '2. Spherical Body (Ix=Iy=Iz)', ...
    '3. Pure Pitch Tilt (+10 deg)', ...
    '4. Pure Roll Tilt (+10 deg)', ...
    '5. Pure Yaw Tilt (+10 deg)', ...
    '6. Elliptic Orbit (e=0.05, th=45)'};

n_tests  = length(test_names);
tau_ref_tests = zeros(3, n_tests);
tau_sim_tests = zeros(3, n_tests);
passed   = false(1, n_tests);

% Test 1: Principal axis X aligned with local vertical -> Torque must be zero
A_BN_in = eye(3);
tau_ref_tests(:, 1) = [0; 0; 0];
tau_sim_tests(:, 1) = run_gg(model);

% Test 2: Spherical inertia (Ix = Iy = Iz) with arbitrary attitude -> Torque must be zero
Ix = 0.02; Iy = 0.02; Iz = 0.02;
alpha = deg2rad(35);
A_BN_in = [cos(alpha) sin(alpha) 0; -sin(alpha) cos(alpha) 0; 0 0 1];
tau_ref_tests(:, 2) = [0; 0; 0];
tau_sim_tests(:, 2) = run_gg(model);

% Restore nominal spacecraft inertias
Ix = Ix0; Iy = Iy0; Iz = Iz0;

%  Test 3: Pure Pitch perturbation (+10 deg around Y_B)
% A_BN = R2(+10 deg) -> c = A_BN * [1;0;0] = [cos(10); 0; -sin(10)]
% tau_y = (3*mu/R^3)*(Ix - Iz)*c1*c3 > 0? 
pitch = deg2rad(10);
A_BN_in = [cos(pitch) 0 -sin(pitch); 0 1 0; sin(pitch) 0 cos(pitch)];
c_test3 = A_BN_in(:, 1); % [cos(pitch); 0; sin(pitch)]
tau_ref_tests(:, 3) = (3*mu_earth/R^3) * [ ...
    (Iz - Iy)*c_test3(2)*c_test3(3); ...
    (Ix - Iz)*c_test3(1)*c_test3(3); ...
    (Iy - Ix)*c_test3(1)*c_test3(2) ];
tau_sim_tests(:, 3) = run_gg(model);

% Test 4: Pure Roll perturbation (+10 deg around X_B) -> c still [1;0;0] -> Torque = 0
roll = deg2rad(10);
A_BN_in = [1 0 0; 0 cos(roll) sin(roll); 0 -sin(roll) cos(roll)];
tau_ref_tests(:, 4) = [0; 0; 0];
tau_sim_tests(:, 4) = run_gg(model);

% Test 5: Pure Yaw perturbation (+10 deg around Z_B)
% A_BN = R3(+10 deg) -> c = [cos(10); -sin(10); 0]
yaw = deg2rad(10);
A_BN_in = [cos(yaw) sin(yaw) 0; -sin(yaw) cos(yaw) 0; 0 0 1];
c_test5 = A_BN_in(:, 1);
tau_ref_tests(:, 5) = (3*mu_earth/R^3) * [ ...
    (Iz - Iy)*c_test5(2)*c_test5(3); ...
    (Ix - Iz)*c_test5(1)*c_test5(3); ...
    (Iy - Ix)*c_test5(1)*c_test5(2) ];
tau_sim_tests(:, 5) = run_gg(model);

%  Test 6: Non-circular orbit check (e = 0.05, theta = 45 deg, general 3-2-1 attitude)
e = 0.05;
theta_in = deg2rad(45);
w_in = deg2rad(20);
RAAN_in = deg2rad(30);
i_inc = deg2rad(50);

A_BN_in = angle2dcm_custom(deg2rad(15), deg2rad(-25), deg2rad(40));
tau_ref_tests(:, 6) = analytical_gg(w_in, theta_in, RAAN_in, i_inc, A_BN_in, R, e, mu_earth, Ix, Iy, Iz);
tau_sim_tests(:, 6) = run_gg(model);

% Evaluate and print analytical test results
fprintf('=== GRAVITY GRADIENT ANALYTICAL TESTS ===\n');
for k = 1:n_tests
    err_k = norm(tau_sim_tests(:, k) - tau_ref_tests(:, k));
    passed(k) = err_k <= atol + rtol * norm(tau_ref_tests(:, k));
    fprintf('%-34s | Error = %.3e Nm | Pass = %d\n', test_names{k}, err_k, passed(k));
end

% Bar chart comparing Analytical vs Simulink
figure('Color', 'w');
bar(1:n_tests, [tau_ref_tests; tau_sim_tests]');
set(gca, 'XTick', 1:n_tests, 'XTickLabel', test_names);
xtickangle(20);
ylabel('Torque [Nm]');
legend('Ref X', 'Ref Y', 'Ref Z', 'Sim X', 'Sim Y', 'Sim Z', 'Location', 'best');
title('Analytical vs Simulink Gravity Gradient Torque (Isolated Tests)');
grid on;

% Ellipticity Verification (Perigee vs Apogee Scaling)
% Proves that r(theta) = R*(1-e^2)/(1+e*cos(theta)) is used instead of constant R
e = 0.05; i_inc = 0; w_in = 0; RAAN_in = 0;
A_BN_in = [cos(pitch) 0 -sin(pitch); 0 1 0; sin(pitch) 0 cos(pitch)];

theta_in = 0; % Perigee: r_p = R*(1 - e)
tau_perigee = norm(run_gg(model));

theta_in = pi; % Apogee: r_a = R*(1 + e)
tau_apogee = norm(run_gg(model));

ratio_sim = tau_perigee / tau_apogee;
ratio_ref = ((1 + e) / (1 - e))^3;
fprintf('\n=== ELLIPTICITY SCALING CHECK (e = 0.05) ===\n');
fprintf('Perigee/Apogee torque ratio: Sim = %.8f | Analytical = %.8f | Error = %.3e\n', ...
    ratio_sim, ratio_ref, abs(ratio_sim - ratio_ref));

% Full Nominal Orbit Verification (Sun-Synchronous, Dawn-Dusk Sun-Pointing)
e = e0; i_inc = i0; Ix = Ix0; Iy = Iy0; Iz = Iz0;
w_in = 0; RAAN_in = 0;

% Constant inertial dawn-dusk sun-pointing attitude
R1_i = [1 0 0; 0 cos(i_inc) sin(i_inc); 0 -sin(i_inc) cos(i_inc)];
xB = R1_i(3, :)'; % Orbit normal in ECI (for RAAN = 0)
yB = [1; 0; 0];  % PQW X-axis in ECI
zB = cross(xB, yB);
A_BN_in = [xB'; yB'; zB'];

theta_deg = 0:5:360;
N_pts     = length(theta_deg);
tau_ref   = zeros(3, N_pts);
tau_sim   = zeros(3, N_pts);

for k = 1:N_pts
    theta_in = deg2rad(theta_deg(k));
    tau_ref(:, k) = analytical_gg(w_in, theta_in, RAAN_in, i_inc, A_BN_in, R, e, mu_earth, Ix, Iy, Iz);
    tau_sim(:, k) = run_gg(model);
end

err      = vecnorm(tau_sim - tau_ref);
ref_norm = vecnorm(tau_ref);
limit    = atol + rtol * ref_norm;
valid    = ref_norm > atol;
rel_err  = nan(size(err));
rel_err(valid) = 100 * err(valid) ./ ref_norm(valid);

fprintf('\n=== FULL NOMINAL ORBIT VERIFICATION (73 POINTS) ===\n');
fprintf('Peak GG torque magnitude: %.3e Nm\n', max(ref_norm));
fprintf('Max absolute error:       %.3e Nm\n', max(err));
if any(valid)
    fprintf('Max relative error:       %.3e %%\n', max(rel_err(valid)));
end
fprintf('Orbit points passed:      %d/%d\n', sum(err <= limit), N_pts);
fprintf('All analytical tests passed: %d\n', all(passed));

% Plot 1: Torque components over one full orbit
figure('Color', 'w');
labels = {'\tau_x [Nm]', '\tau_y [Nm]', '\tau_z [Nm]'};
for j = 1:3
    subplot(3, 1, j);
    plot(theta_deg, tau_ref(j, :), 'k-', 'LineWidth', 1.2); hold on;
    plot(theta_deg, tau_sim(j, :), 'r.', 'MarkerSize', 8);
    ylabel(labels{j});
    xlim([0 360]); grid on;
    if j == 1
        legend('MATLAB (Analytical)', 'Simulink', 'Location', 'best');
        title('Gravity Gradient Torque over One Full Orbit (Inertial Sun-Pointing)');
    end
end
xlabel('True Anomaly \theta [deg]');

% Plot 2: Absolute error vs Tolerance threshold
figure('Color', 'w');
plot(theta_deg, err, 'b-', 'LineWidth', 1.2); hold on;
plot(theta_deg, limit, 'k--', 'LineWidth', 1.2);
xlabel('True Anomaly \theta [deg]');
ylabel('Absolute Error [Nm]');
legend('Simulink Error', 'Tolerance Threshold', 'Location', 'best');
title('Gravity Gradient Verification Error across Full Orbit');
xlim([0 360]); grid on;

%% Helper Functions
function tau = analytical_gg(w, th, RAAN, inc, A_BN, R, e, mu, Ix, Iy, Iz)
    u = w + th;
    R3_u = [cos(u) sin(u) 0; -sin(u) cos(u) 0; 0 0 1];
    R1_i = [1 0 0; 0 cos(inc) sin(inc); 0 -sin(inc) cos(inc)];
    R3_W = [cos(RAAN) sin(RAAN) 0; -sin(RAAN) cos(RAAN) 0; 0 0 1];
    
    A_LN = R3_u * R1_i * R3_W;
    A_BL = A_BN * A_LN';
    c    = A_BL(:, 1);
    
    r = R * (1 - e^2) / (1 + e * cos(th));
    tau = (3 * mu / r^3) * [ ...
        (Iz - Iy) * c(2) * c(3); ...
        (Ix - Iz) * c(1) * c(3); ...
        (Iy - Ix) * c(1) * c(2) ];
end

function dcm = angle2dcm_custom(yaw, pitch, roll)
    Rz = [cos(yaw) sin(yaw) 0; -sin(yaw) cos(yaw) 0; 0 0 1];
    Ry = [cos(pitch) 0 -sin(pitch); 0 1 0; sin(pitch) 0 cos(pitch)];
    Rx = [1 0 0; 0 cos(roll) sin(roll); 0 -sin(roll) cos(roll)];
    dcm = Rx * Ry * Rz;
end

function tau = run_gg(model)
    out = sim(model, 'StopTime', '1', 'ReturnWorkspaceOutputs', 'on');
    raw = out.tau_out;
    if isa(raw, 'timeseries')
        tau = squeeze(getdatasamples(raw, numel(raw.Time)));
    elseif isstruct(raw)
        tau = raw.signals.values(end, :)';
    else
        tau = raw(end, :)';
    end
    tau = tau(:);
    assert(numel(tau) == 3 && all(isfinite(tau)), 'Invalid torque output');
end
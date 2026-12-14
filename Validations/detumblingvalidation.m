%% Detumbling Simulation & Validation Script
clearvars -except out; clc;

% 1. Load spacecraft & VACCO C-POD parameters
init;
mdl = 'Detumbling';
load_system(mdl);

% Detumbling controller: u = -kD*omega - k2*sgn(omega)
% Gain from LQR with max-value weights 
% Plant per axis (linearised Euler eq.):  I_i * w_dot = u   ->  A = 0, B = 1/I_i
% Cost:  J = integral( Q*w^2 + R*u^2 ) dt
Tmax = 2*fNom*y0;            % max torque per axis, one nozzle pair [N*m]
wMax = 0.5*pi/180;           % detumbling threshold = max allowed rate [rad/s]

Qd = 1/wMax^2;               % state weight   (1/x_max^2)
Rd = 1/Tmax^2;               % control weight (1/u_max^2)

Iax = [Ix Iy Iz];
P   = Iax*sqrt(Qd*Rd);       % Riccati solution, A=0:  0 = Q - P^2*B^2/R
kAx = (1/Rd)*(1./Iax).*P;    % K = R^-1 * B' * P  ( = sqrt(Qd/Rd) )
kD  = diag(kAx);             % = Tmax/wMax ≈ 0.103 N*m*s/rad on every axis

% Robust term (|d|max = Ds*Bmax)
dMax = Ds*B_max;             % magnetic disturbance bound ≈ 4e-7 [N*m]
k2   = 1e-4;                 % dMax < k2 < relay switch-on (≈ fNom*y0 = 4.5e-4) [N*m]

% 2. Set initial tumbling angular velocity [rad/s] and target threshold
wThreshDeg = 0.1;                     % Detumbling completion threshold [deg/s]
wThreshRad = deg2rad(wThreshDeg);     % [rad/s]
T_orb  = 2 * pi * sqrt(a^3 / mu_earth);  % Orbital period [s]
tSimDet  = 20;
   


simIn = Simulink.SimulationInput(mdl);
simIn = simIn.setModelParameter( ...
    'Solver',     'ode5', ...
    'SolverType', 'Fixed-step', ...
    'FixedStep',  num2str(tsRcs), ... % 0.05 s (compatibile con tsRcs e Ts_sun)
    'StopTime',   num2str(tSimDet) ...
    );
simIn = simIn.setVariable('wB0', wB0);

% 3. Run simulation using simIn
simOut = sim(simIn);

% 4. Extract logged signals (Timeseries format)
t     = simOut.omega_true.Time;
omega = squeeze(simOut.omega_true.Data);
if size(omega, 1) == 3 && size(omega, 2) ~= 3
    omega = omega';                   % Ensure [N_samples x 3]
end
omegaDeg = rad2deg(omega);
omegaNormDeg = vecnorm(omegaDeg, 2, 2);

% 5. Compute detumbling time (first time |omega| stays below threshold)
belowIdx = find(omegaNormDeg <= wThreshDeg, 1, 'first');
if ~isempty(belowIdx)
    tDetumble = t(belowIdx);
    fprintf('Detumbling completed in %.2f s (threshold: %.2f deg/s)\n', tDetumble, wThreshDeg);
else
    tDetumble = NaN;
    fprintf('Warning: |omega| did not reach %.2f deg/s within %.0f s.\n', wThreshDeg, tSimDet);
end

% Check propellant consumption if logged
if isprop(simOut, 'm_prop') || isfield(simOut, 'm_prop')
    mUsedGrams = simOut.m_prop.Data(end) * 1000;
    fprintf('Propellant consumed: %.3f g (out of 474 g available in C-POD)\n', mUsedGrams);
end

% 6. Plot angular rate components & norm
figure('Color', 'w', 'Name', 'Detumbling Validation');
subplot(2,1,1);
plot(t, omegaDeg(:,1), 'LineWidth', 1.4, 'DisplayName', '\omega_x'); hold on;
plot(t, omegaDeg(:,2), 'LineWidth', 1.4, 'DisplayName', '\omega_y'); 
plot(t, omegaDeg(:,3), 'LineWidth', 1.4, 'DisplayName', '\omega_z');
yline( wThreshDeg, 'k--', 'LineWidth', 1.0, 'DisplayName', 'Threshold');
yline(-wThreshDeg, 'k--', 'LineWidth', 1.0, 'HandleVisibility', 'off');
grid on;
ylabel('Angular Rate [rad/s]');
title('Spacecraft Body Angular Rates during Detumbling');
legend('Location', 'northeast');

subplot(2,1,2);
plot(t, omegaNormDeg, 'b', 'LineWidth', 1.6, 'DisplayName', '||\omega||'); hold on;
yline(wThreshDeg, 'r--', 'LineWidth', 1.2, 'DisplayName', sprintf('Threshold (%.1f deg/s)', wThreshDeg));
if ~isnan(tDetumble)
    xline(tDetumble, 'g-.', 'LineWidth', 1.4, 'DisplayName', sprintf('t_{det} = %.1f s', tDetumble));
end
grid on;
xlabel('Time [s]');
ylabel('||\omega|| [rad/s]');
title('Angular Rate Norm');
legend('Location', 'northeast');

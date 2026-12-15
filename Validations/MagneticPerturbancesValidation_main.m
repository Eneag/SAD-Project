clc
clear all
init

J = [1 0 0];
A_NB = eye(3);


mdl = 'MagneticPerturbancesValidation';
load_system(mdl);

simIn = Simulink.SimulationInput(mdl);
simIn = simIn.setModelParameter( ...
    'Solver', 'ode5', ...
    'SolverType', 'Fixed-step', ...
    'FixedStep', num2str(1), ...
    'StopTime', num2str(t_stop) ...
    );

out = sim(simIn);

t = out.tout;

%% ==================== VALIDATION TESTS ====================
% Replace these with your actual To Workspace signal names:
r_sim   = out.r_N;     % [N x 3] Inertial position [km] (or divide by 1e3 if in [m])
B_sim   = out.B_B;     % [N x 3] Magnetic field in Body frame [T]
Tau_sim = out.T_mag;   % [N x 3] Magnetic disturbance torque in Body frame [N*m]

%% ==================== EXACT B-FIELD VALIDATION (IGRF / WMM) ====================
idx = 1:60:length(t); % Sample every 60 seconds
B_igrf_N = zeros(length(idx), 3);

for k = 1:length(idx)
    i = idx(k);
    % 1. Rotate ECI position to ECEF
    gmst = n_earth * t(i);
    R_N_to_E = [cos(gmst) sin(gmst) 0; -sin(gmst) cos(gmst) 0; 0 0 1];
    r_ecef = (R_N_to_E * r_sim(i,:).') * 1e3; % [m]

    % 2. Convert ECEF to Geodetic [lat, lon, alt]
    lla = ecef2lla(r_ecef.');

    % 3. Call WMM/IGRF (returns B in nT in NED frame)
    [B_ned_nT, ~, ~, ~, ~] = wrldmagm(lla(3), lla(1), lla(2), decyear(2026,1,1));
    B_ned = B_ned_nT(:).' * 1e-9; % [T]

    % 4. Rotate NED -> ECEF -> ECI
    lat = deg2rad(lla(1)); lon = deg2rad(lla(2));
    R_NED_to_E = [-sin(lat)*cos(lon), -sin(lon), -cos(lat)*cos(lon);
        -sin(lat)*sin(lon),  cos(lon), -cos(lat)*sin(lon);
        cos(lat),           0,        -sin(lat)];
    B_igrf_N(k,:) = (R_N_to_E.' * R_NED_to_E * B_ned.').';
end

fprintf('Max |B_sim - B_IGRF|: %.3e T\n', max(vecnorm(B_sim(idx,:) - B_igrf_N, 2, 2)));
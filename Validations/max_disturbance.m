% Orbital Maximum External Disturbance Torques
clear; clc;

%% 1. Orbital Parameters
mu_earth  = 3.986e14;       % Earth gravitational parameter [m^3/s^2]
R_earth   = 6378e3;         % Earth mean radius [m]
h         = 575e3;          % Orbital altitude [m]
e         = 0.0011;         % Eccentricity
i_deg     = 97.75;              % Inclination [deg]
i_rad     = deg2rad(i_deg);     % Inclination [rad]
LTDN      = NaN;                % Local Time on Descending Node [hr]

R     = R_earth + h;             % Nominal semi-major axis / radius [m]
V     = sqrt(mu_earth / R);       % Nominal circular orbital speed [m/s]
T_orb = 2*pi*sqrt(R^3/mu_earth);  % Orbital period [s]
n     = sqrt(mu_earth / R^3);     % Mean motion [rad/s]

%% 2. Spacecraft Inertia & Geometry
Ix = 0.044; Iy = 0.022; Iz = 0.017;   % Principal inertia [kg*m^2]
delta_I     = max([Ix, Iy, Iz]) - min([Ix, Iy, Iz]);
As          = 0.03;                 % Max cross-sectional area [m^2]
offset      = 0.015;                % CoP - CoM offset for drag & SRP [m]

%% 3. Environmental Parameters
rho   = 1.315e-11;          % Atmospheric density [kg/m^3] (575 km specific)
CD    = 2.2;                % Drag coefficient
Ds    = 0.01;               % Residual magnetic dipole [A*m^2]
B_max = 4e-5;               % Max geomagnetic field [T]
Ps    = 9.12e-6;            % Solar radiation pressure [N/m^2]
q     = 0.6;                % Reflectivity factor

%% 4. Maximum Disturbance Torques [N*m]
T_aero_max = 0.5 * rho * (V^2) * As * CD * offset;
T_mag_max  = Ds * B_max;
T_gg_max   = (3 * mu_earth / (2 * R^3)) * delta_I;
T_srp_max  = Ps * As * (1 + q) * offset;

%% 5. Display Summary
torques = [T_aero_max, T_mag_max, T_gg_max, T_srp_max];
labels  = {'Aerodynamic Drag', 'Magnetic Field', 'Gravity Gradient', 'Solar Radiation Pressure'};
[sorted_T, idx] = sort(torques, 'descend');

for k = 1:numel(torques)
    fprintf('%d. %-26s : %.4e N*m\n', k, labels{idx(k)}, sorted_T(k));
end
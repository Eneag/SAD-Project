% IN THIS FILE ONLY CONSTANTS CAN BE SET (OR CONSTANT-RELATED BRIEF CALCS)

%% Orbital Constants [only part that uses Km]
G = 6.6743e-20;             % km^3*kg^-1*s^-2
M_earth = 5.97*10^24;       % Kg
mu_earth = 398600.435507;   % Km^3/s^2
R_earth = 6371.2;           % Km
n_earth = 7.292115e-5;      % rad/s
w_sun   = 2*pi / (365.25*86400); % rad/s
eps_ecl     = deg2rad(23.44); % rad
lambda_sun0 = 0;   % [rad] Initial solar ecliptic longitude at t=0 
                   % 0 == Vernal Equinox; pi/2 == summer solstice;
                   % pi == autumn;        3*pi/2 == winter;   


Altitude = 575;             % [km]
R = R_earth + Altitude;     % [km]  ?semi-major axis or Rp?
a = R;
n = sqrt(mu_earth/R^3);


RAAN = 0; % CHANGES OVER TIME WITH J2 [rad]
arg_pericentre = 0; %CHANGES OVER TIME WITH J2 [rad] 
i_inc = deg2rad(97.7); % [rad]
e = 0.001; % e.g.

true_anomaly_0 = 0; %starting true anomaly at 0

% Rotation Matrix from perifocal to inertial
R3_W = [cos(RAAN) -sin(RAAN) 0; sin(RAAN) cos(RAAN) 0; 0 0 1];
R1_i = [1 0 0; 0 cos(i_inc) -sin(i_inc); 0 sin(i_inc) cos(i_inc)];
R3_arg_pericentre = [cos(arg_pericentre) -sin(arg_pericentre) 0; sin(arg_pericentre) cos(arg_pericentre) 0; 0 0 1];
R_PQW_to_N = R3_W * R1_i * R3_arg_pericentre;


%% SATELLITE PARAMETERS FOR DRAG CALCULATIONS


usaOffsetCM = true;
r_CM = [0;0;0];
if usaOffsetCM
    r_CM = [0.002;0;0.001];
end
r_CM_mat = repmat(r_CM,1,10);

% body and panels
Lx = 0.10; Ly = 0.10; Lz = 0.30;
px = 0.002;
py = 0.10;pz = 0.30;

d_panel = Ly/2 + py/2;
A_panel = py*pz;
N_surf = [1 0 0; 0 1 0; 0 0 1; -1 0 0; 0 -1 0; 0 0 -1; ...
    1 0 0; -1 0 0; 1 0 0; -1 0 0];
A_surf = [Ly*Lz;Lx*Lz;Lx*Ly;Ly*Lz;Lx*Lz;Lx*Ly; ...
    A_panel;A_panel;A_panel;A_panel];
R_CP_geom = [ Lx/2 0 0; 0 Ly/2 0; 0 0 Lz/2; ...
    -Lx/2 0 0; 0 -Ly/2 0; 0 0 -Lz/2; ...
    0 d_panel 0; 0 d_panel 0; 0 -d_panel 0; 0 -d_panel 0]';



%% Environmental parameters [from now on, SI units]

% AIR DRAG
rho   = 1.315e-13;          % Atmospheric density [kg/m^3] (575 km specific)
CD    = 2.2;                % Drag coefficient
Ds    = 0.01;               % Residual magnetic dipole [A*m^2]
B_max = 4e-5;               % Max geomagnetic field [T] (value for 575km passing over the poles)
Ps    = 4.56e-6;            % Solar radiation pressure [N/m^2]
q     = 0.6;                % Reflectivity factor

% MAGNETIC

J = [0.015 0.008 0.010]; % Am^2

%% Simulation parameters
T_orb  = 2 * pi * sqrt(a^3 / mu_earth);     % Orbital period [s]
t_stop = 1.05 * T_orb;                 % Simulation time: just above 1 full orbit
dt_step = 0.01;                              % Simulation step size (small to resolve thruster's PWM


%% Dynamics
Ix = 0.044;                  % kg*m^2
Iy = 0.022;
Iz = 0.017;

offset = 0.015;              % CoP - CoM offset for drag & SRP [m]

I = diag([Ix, Iy, Iz]);
I_inv = inv(I);

% wx0 = 0.1;                   % rad/s   
% wy0 = 0.01;
% wz0 = 0.01;
wx0 = 2;
wy0 = -3;
wz0 = 1;

wB0 =[wx0; wy0; wz0];


Ir = 0; %internal spin = 0
w0r = 0;
hr = [0; 0; Ir*w0r];


%% starting Euler angles
phi0 = deg2rad(10); 
theta0 = deg2rad(0);
xi0 = deg2rad(0);
angles0 = [phi0, theta0, xi0];

%% Fine Sun Sensor (FSS) - Solar MEMS nanoSSOC-D60 (6-faces 4*pi coverage)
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


%A_LN0 = diag([1, 1, 1]);
%A_BN0 = A_LN0;

%n = sqrt(G*Me/R^3);
%wL = [0; 0; n];






%% Magnetometer
% PEGASUS-1 Magnetometer Stochastic Noise Parameters [nT]
Ts_mag = 0.05;      % Sampling time (20 Hz)
D_wn   = 16;        % White noise density from datasheet [nT/sqrt(Hz)]
D_b    = 1.5;       % Bias instability (Pink / 1/f noise) [nT/sqrt(Hz)]
ctime  = 60;        % Bias instability correlation time [s]
D_rw   = 0.5;       % Magnetic random walk (Brown / 1/f^2 noise) [nT/(s*sqrt(Hz))]

% Misalignment Errors (3x3)
mis_ang   = deg2rad([0.2; -0.2; 0.2]);   % Residual misalignment [rad] (1° for the non-calibrated case)
skew_mis  = [  0          -mis_ang(3)  mis_ang(2);
    mis_ang(3)  0          -mis_ang(1);
    -mis_ang(2)  mis_ang(1)  0         ];
magM_mis = eye(3) - skew_mis;

% Scale Factor Errors (3x1)
sf_err    = [0.003; -0.002; 0.003];      % Residual scale error (±0.2% / ±0.3%)
magS_mat = diag(1 + sf_err);            % 3x3 Diagonal Matrix
magS_vec = 1 + sf_err;                  % 3x1 Vector


% Bias
biasValue = 100; % not in the datasheet of the sensor, taken as a standard value from other datasheets

% Bias instability (pink noise) -> first-order Gauss-Markov approximation
B_flick = sqrt(2*log(2))*D_b;   % Allan flicker floor [nT] (~1.8 nT)
sig_bi  = B_flick/0.61;         % Gauss-Markov std [nT]
P_bi    = 2*sig_bi^2/ctime;     % noise power driving the GM process (~0.28)


% %% VACCO NASA C-POD Reaction Control Module & Detumbling Parameters
% fNom    = 0.010;                % Nominal continuous thrust per nozzle [N] (10 mN)
% iSp     = 40;                   % Specific impulse [s] (R236fa cold gas)
% mIb     = 0.50e-3;              % Minimum Impulse Bit [N*s] (0.50 mN-s)
% tsRcs   = mIb / fNom;           % Controller sample time >= MIB/F_nom = 0.05 s (20 Hz)
% g0      = 9.80665;              % Standard gravity [m/s^2]
% 
% % Nozzle positions rNozzle [3x8] and thrust unit vectors dHat [3x8] in Body Frame
% % Module mounted at center of 3U CubeSat (10x10x30 cm, Z = longitudinal axis)
% x0 = 0.045;                     % Corner moment arm along X [m]
% y0 = 0.045;                     % Corner moment arm along Y [m]
% 
% rNozzle = [ x0, -x0, -x0,  x0,   x0, -x0, -x0,  x0;
%     y0,  y0, -y0, -y0,   y0,  y0, -y0, -y0;
%     0,   0,   0,   0,    0,   0,   0,   0 ];
% 
% dHat    = [  0,   0,   0,   0,   -1,   1,   1,  -1;
%     0,   0,   0,   0,    0,   0,   0,   0;
%     1,   1,   1,   1,    0,   0,   0,   0 ];
% 
% % Thruster configuration matrix rHat [3x8] (T_tot = rHat * F_vec)
% rHat  = cross(rNozzle, dHat, 1);
% rPinv = pinv(rHat);             % Moore-Penrose pseudoinverse [8x3]
% w     = ones(8, 1);             % Positive null-space vector: rHat * w = 0 [8x1]
% 
% % Detumbling derivative gain kD [3x3] tuned for shut-off threshold wOff
% wOff = deg2rad(0.5);            % Residual angular rate at thruster shut-off [rad/s]
% lEff = 2 * x0;                  % Effective torque arm per thruster pair [m] (0.09 m)
% kD   = diag(repmat((0.2 * lEff * fNom) / wOff, 1, 3));

%% THRUSTERS and PWM
F_nom   = 0.010;                % Nominal thrust per nozzle [N] (10 mN)
MIB     = 0.50e-3;              % Minimum Impulse Bit [N*s] (0.50 mN*s)
t_min   = MIB / F_nom;          % Minimum valve ON time [s] (0.05 s)
alpha   = deg2rad(15);          % Canted nozzle offset angle [rad]
T_pwm   = 5 * t_min;            % PWM cycle period [s] (0.25 s)
t_delay = 0.01;

% Half-distances from module center (at origin) to nozzle corners [m]
dx = (3.995 * 0.0254) / 4;
dy = (3.878 * 0.0254) / 2;
dz = (3.720 * 0.0254) / 2;

% Nozzle positions relative to Center of Mass r_CM [m] (3x8, r_mod = 0)
% Cols 1-4: axial canted nozzles | Cols 5-8: lateral tangential nozzles
r_thr = [ dx, -dx,  dx, -dx,   0,   0,   0,   0;
          dy,  dy, -dy, -dy, -dy, -dy,  dy,  dy;
          dz,  dz, -dz, -dz,  dz,  dz, -dz, -dz ] - r_CM;

% Unit thrust vectors (opposite to exhaust direction) [-] (3x8)
f_hat = [ -cos(alpha),          cos(alpha),         -cos(alpha),          cos(alpha),         0,  0, 0,  0;
    -sin(alpha)/sqrt(2), -sin(alpha)/sqrt(2),  sin(alpha)/sqrt(2),  sin(alpha)/sqrt(2), 0,  0, 0,  0;
    -sin(alpha)/sqrt(2), -sin(alpha)/sqrt(2),  sin(alpha)/sqrt(2),  sin(alpha)/sqrt(2), 1, -1, 1, -1 ];

% Torque configuration matrix R [m] (3x8) & null-space projector
R_thruster  = cross(r_thr, f_hat, 1);
%R_pinv      = pinv(R_thruster);

lambda_alloc = 0.015;   % [m] prevents weak [0, 1, 1] axis from saturating all nozzles
R_pinv = R_thruster' / (R_thruster * R_thruster' + lambda_alloc^2 * eye(3));

N           = null(R_thruster);
w_nullspace = N * (N' * ones(8, 1));      % Project [1;...;1] onto ker(R)

% --- Perturbed Hardware Parameters (Monte Carlo Variable) ---
F_real_vec = F_nom; %+ 0.002 * (2*rand(8, 1) - 1);   % Actual nozzle thrust [N] (0.008 - 0.012 N)

%% SUN POINTING 

%linear controller
tau_sp  = 5.0;                       % Independent slope/braking time constant [s]
gain_sp = 0.12;                      % Normalized stiffness [1/s^2] (scales with inertia)
Kp_sp   = diag(diag(I) * gain_sp);   % [0.00528, 0.00264, 0.00204] N*m/rad

% pwpf + Schmidt
pwpf_Km   = 4.0;         % First order filter gain [-]
pwpf_tau  = 0.75;        % Filter time constant [s]
pwpf_uon  = 0.40;        % On value for Schmidt trigger [-]
pwpf_uoff = 0.10;        % Off value for Schmidt trigger [-]

%% 2. Detumbling controller: u = -kD*omega - k2*sgn(omega)
% Gain from LQR with max-value weights 
% Plant (linearised Euler eq.):  I*w_dot = u  ->  A = 0, B = I^-1
% Cost:  J = integral( w'*Q*w + u'*R*u ) dt
% u_max = torque of one nozzle pair on the smallest lever arm of the C-POD.
% The C-POD has almost no torque about the diagonal through the canted-thruster
% corners: no gain can create that torque, so R is not built from it. That
% direction is damped through gyroscopic coupling.
armMin = min(vecnorm(R_thruster, 2, 1));   % smallest nozzle lever arm [m]
Tmax   = 2*F_nom*armMin;                   % max torque, one nozzle pair [N*m]
wMax   = 0.5*pi/180;                       % detumbling threshold = max allowed rate [rad/s]

Qd  = 1/wMax^2 * eye(3);                   % state weights   (1/x_max^2)
Rd  = 1/Tmax^2 * eye(3);                   % control weights (1/u_max^2)
Iax = [Ix Iy Iz];
P   = diag(Iax .* sqrt(diag(Qd)'.*diag(Rd)'));   % Riccati solution, A = 0
kD  = Rd \ (I_inv' * P);                   % K = R^-1 * B' * P  = (Tmax/wMax)*eye(3)

% Robust term (Notes p.60; Lecture 19 slide 9: |d|max = Ds*Bmax)
dMax = Ds*B_max;                           % magnetic disturbance bound ~4e-7 [N*m]
k2   = 1e-4;                               % dMax < k2 < nozzle switch-on torque [N*m]
tsRcs    = t_min;                     % controller sample time = minimum valve ON time [s]
FReal    = diag(F_real_vec / F_nom);  % real/nominal thrust of each nozzle (datasheet: 10 +/- 2 mN)

iSp      = 40;                        % [s]  datasheet, only if no longer defined in init.m
g0       = 9.80665;                   % [m/s^2]
% bang-bang comparison branch (only if still in the model)
uMaxBB = Tmax;  wOnBB = 0.15*pi/180;  useBB = 0;
tHold = 2;   % [s] |omega| must stay below wMax this long before detumbling is declared complete

%% Slew maneuver controller 
wn_slew   = 0.5;   %  [rad/s]
zeta_slew = 1.0;  %  [-] 

Kp     = (wn_slew^2) * I;   %  [N*m/rad] 
Kd     = (2*zeta_slew*wn_slew) * I;  % [N*m*s/rad] 
ang_sw = deg2rad(5);  % Sequential switching angle [rad]

u_th   = 0.5 * Tmax;  % [N*m] 
u_on   = 2e-5; % [N*m]
u_off  = 0.25 * u_on;  % [N*m] 



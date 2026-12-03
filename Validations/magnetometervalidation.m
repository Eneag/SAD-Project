%% init
%% Constants
G = 6.6743e-20; %km^3*kg^-1*s^-2
M_earth = 5.97*10^24; %Kg
mu_earth = 398600.435507; %Km^3/s^2
R_earth = 6371.2; %Km
n_earth = 7.292115e-5; %rad/s


%% Orbit

Altitude = 575; %km
R = R_earth + Altitude; %km
a = R;

%% Simulation parameters
T_orb  = 2 * pi * sqrt(a^3 / mu_earth);   % Orbital period [s]
t_stop = 560; %1.05 * T_orb;                    % Just above 1 full orbit
dt_step = 0.1;



%% Dynamics
Ix = 0.044; %kg*m^2
Iy = 0.022;
Iz = 0.017;

I = diag([Ix, Iy, Iz]);
I_inv = inv(I);

wx0 = 0.1; %rad/s
wy0 = 0.01;
wz0 = 0.01;

wB0 =[wx0 wy0 wz0];


Ir = 0; %internal spin = 0
w0r = 0;
hr = [0; 0; Ir*w0r];


% starting Euler angles
phi0 = deg2rad(10); 
theta0 = deg2rad(0);
xi0 = deg2rad(0);
angles0 = [phi0, theta0, xi0];


%A_LN0 = diag([1, 1, 1]);
%A_BN0 = A_LN0;

%n = sqrt(G*Me/R^3);
%wL = [0; 0; n];

%% ENVIRONMENT



%% Magnetometer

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

biasValue = 100; %value not found in datasheet, used value as standard form other datasheets

% %% ValidationMagnetometer
% 
% 
% t  = out.B_meas.Time;
% Bm = squeeze(out.B_meas.Data);
% Bt = squeeze(B_true.Data);
% if size(Bm,1) == 3 && size(Bm,2) ~= 3, Bm = Bm'; end
% if size(Bt,1) == 3 && size(Bt,2) ~= 3, Bt = Bt'; end
% 
% % 1. Norma del campo in LEO a 575 km (attesa: ~20.000 - 50.000 nT)
% B_norm = vecnorm(Bm, 2, 2);
% fprintf('Norma campo misurato: min = %.1f nT, max = %.1f nT\n', min(B_norm), max(B_norm));
% 
% % 2. Frequenza di campionamento (atteso: 0.0500 s = 20 Hz)
% idx_step = find(any(diff(Bm) ~= 0, 2)) + 1;
% dt_camp  = diff(t(idx_step));
% fprintf('Passo campionamento medio: %.4f s (atteso 0.0500 s)\n', mean(dt_camp));
% 
% % 3. Interpolazione di B_true sugli istanti di campionamento per calcolare l'errore
% Bt_samp   = interp1(t, Bt, t(idx_step), 'linear');
% Bm_samp   = Bm(idx_step, :);
% err       = Bm_samp - Bt_samp;
% 
% fprintf('Bias stimato [nT]: [%.2f, %.2f, %.2f]\n', mean(err, 1));
% fprintf('Rumore RMS [nT]:   [%.2f, %.2f, %.2f] (atteso ~50.6 nT)\n', std(err, 0, 1));
% 
% % 4. Errore angolare intrinseco del solo magnetometro [deg]
% cos_ang     = dot(Bt_samp, Bm_samp, 2) ./ (vecnorm(Bt_samp,2,2) .* vecnorm(Bm_samp,2,2));
% ang_err_deg = acosd(min(max(cos_ang, -1), 1));
% fprintf('Errore angolare sensore: mean = %.3f deg, max = %.3f deg\n', ...
%     mean(ang_err_deg), max(ang_err_deg));

%% Validazione Allan Deviation - Magnetometro PEGASUS-1 (unità in nT)
t  = out.B_meas.Time;
Bm = squeeze(out.B_meas.Data);
if size(Bm,1) == 3 && size(Bm,2) ~= 3, Bm = Bm'; end

% 1. Sincronizza i campioni esattamente sulla griglia a 20 Hz (Ts = 0.05 s)
Ts     = 0.05;
t_grid = (t(1):Ts:t(end))';
B_sync = interp1(t, Bm, t_grid, 'previous');
N      = size(B_sync, 1);

% 2. Scegli i tempi di mediazione tau = m * Ts (spaziati logaritmicamente)
m_list = unique(round(logspace(0, log10(floor(N/10)), 35)))';
tau    = m_list * Ts;
adev   = zeros(length(m_list), 3);

% 3. Calcola l'Allan Deviation per ciascun tau sui 3 assi (X, Y, Z)
for k = 1:length(m_list)
    m = m_list(k);
    % Media di ogni finestra di m campioni consecutivi
    cs   = [zeros(1,3); cumsum(B_sync, 1)];
    medie = (cs(1+m:end, :) - cs(1:end-m, :)) / m;

    % Differenza tra finestre adiacenti (distanti m campioni)
    diff_medie = medie(1+m:end, :) - medie(1:end-m, :);
    adev(k, :) = sqrt(0.5 * mean(diff_medie.^2, 1));
end

% 4. Curva teorica da datasheet PEGASUS-1 (Noise Density D = 16 nT/sqrt(Hz))
D_datasheet = 16; 
adev_teorica = D_datasheet ./ sqrt(2 * tau);

% Stima di D leggendo il grafico a tau = 1 s (D = sqrt(2) * sigma(1 s))
sigma_1s = 10.^interp1(log10(tau), log10(adev), log10(1.0), 'linear');
D_stimata = sqrt(2) * sigma_1s;

fprintf('--- RISULTATO VALIDAZIONE ALLAN VARIANCE ---\n');
fprintf('Noise Density datasheet:   16.00 nT/sqrt(Hz)\n');
fprintf('Noise Density simulata X:  %.2f nT/sqrt(Hz)\n', D_stimata(1));
fprintf('Noise Density simulata Y:  %.2f nT/sqrt(Hz)\n', D_stimata(2));
fprintf('Noise Density simulata Z:  %.2f nT/sqrt(Hz)\n', D_stimata(3));

% 5. Grafico log-log
figure('Color', 'w');
loglog(tau, adev(:,1), 'o-', 'LineWidth', 1.2, 'DisplayName', 'Asse X (Simulink)'); hold on;
loglog(tau, adev(:,2), 's-', 'LineWidth', 1.2, 'DisplayName', 'Asse Y (Simulink)');
loglog(tau, adev(:,3), '^-', 'LineWidth', 1.2, 'DisplayName', 'Asse Z (Simulink)');
loglog(tau, adev_teorica, 'b--', 'LineWidth', 2.0, 'DisplayName', 'Teorico Datasheet (16 nT/\surdHz)');
grid on;
xlabel('Tempo di mediazione \tau [s]');
ylabel('Allan Deviation \sigma(\tau) [nT]');
title('Allan Deviation - Magnetometro PEGASUS-1');
legend('Location', 'southwest');
function D = cargar_trayectorias(fuente, varargin)
% CARGAR_TRAYECTORIAS  Devuelve un ciclo de marcha en una malla uniforme y cerrada.
%   D.t [s], D.theta [rad] (dorsiflexion +), D.tau [N*m] (plantarflexion +), D.origen (texto)
%
% Uso:
%   D = cargar_trayectorias('demo')                         -> datos de DEMOSTRACION (no son resultados)
%   D = cargar_trayectorias('mis_datos.csv')                -> CSV con columnas: t, ankle_angle_deg, tau_exo
%   D = cargar_trayectorias('resultado_predsim.mat', 'tau', tau_vec)
%        lee R.kinematics.Qs / R.colheaders.coordinates (ankle_angle_r, en grados) del .mat de PredSim.
%        El torque del exo se pasa como vector (mismo largo que el ciclo) o se usa el perfil demo.
%        Si tu version de PredSim guarda los campos con otros nombres, ajusta la seccion PredSim.

N = 201;                         % puntos del ciclo en la malla uniforme
opt = struct('tau', [], 'coord', 'ankle_angle_r', 'masa', 62, 'T', 1.1);
for k = 1:2:numel(varargin), opt.(varargin{k}) = varargin{k+1}; end

if strcmpi(fuente, 'demo')
    % --- Perfiles TIPICOS aproximados, solo para probar el pipeline ---
    pc  = [0   10  25  45  55  62  70  85  100];
    ang = [0   -5   3  10   5 -15 -12   0    0];          % grados
    s   = linspace(0, 100, N)';
    theta = deg2rad(interp1(pc, ang, s, 'pchip'));
    tau = perfil_torque_demo(s, opt.masa);
    t = s/100 * opt.T;
    D.origen = 'DEMO (perfiles tipicos aproximados, no son resultados)';

elseif ~isempty(regexpi(fuente, '\.csv$', 'once'))
    M = dlmread(fuente, ',', 1, 0);
    [t, theta, tau] = remuestrear(M(:,1), deg2rad(M(:,2)), M(:,3), N);
    D.origen = fuente;

elseif ~isempty(regexpi(fuente, '\.mat$', 'once'))
    L = load(fuente);
    if ~isfield(L, 'R'), error('No encontre la variable R en %s', fuente); end
    R = L.R;
    % ----- seccion PredSim (ajustar nombres de campos si tu version difiere) -----
    nombres = R.colheaders.coordinates;
    j = find(strcmp(nombres, opt.coord));
    if isempty(j), error('No encontre %s en R.colheaders.coordinates', opt.coord); end
    q = R.kinematics.Qs(:, j);                         % grados en PredSim
    if isfield(R, 'time') && isfield(R.time, 'mesh_GC')
        tt = R.time.mesh_GC(:);
    else
        tt = linspace(0, opt.T, numel(q))';
        warning('No encontre R.time.mesh_GC; asumo T = %.2f s', opt.T);
    end
    tt = tt(1:numel(q));
    if isempty(opt.tau)
        s = (tt - tt(1)) / (tt(end) - tt(1)) * 100;
        tau = perfil_torque_demo(s, opt.masa);
        warning('Sin torque del exo: uso el perfil de demostracion.');
    else
        tau = opt.tau(:);
    end
    [t, theta, tau] = remuestrear(tt, deg2rad(q), tau, N);
    D.origen = fuente;
else
    error('Fuente no reconocida: %s', fuente);
end

D.t = t(:); D.theta = theta(:); D.tau = tau(:);
end

function tau = perfil_torque_demo(s, masa)
% perfil de plantarflexion tipo Zhang et al. 2017: inicio 27%, pico 53%, fin 62.5%, 0.4 N*m/kg
pk = 0.4 * masa;
tau = zeros(size(s));
m1 = s >= 27 & s <= 53;   tau(m1) = pk * (1 - cos(pi*(s(m1) - 27)/26)) / 2;
m2 = s > 53 & s <= 62.5;  tau(m2) = pk * (1 + cos(pi*(s(m2) - 53)/9.5)) / 2;
end

function [t, th, ta] = remuestrear(t0, th0, ta0, N)
t0 = t0(:) - t0(1);
t = linspace(0, t0(end), N)';
th = interp1(t0, th0(:), t, 'pchip');
ta = interp1(t0, ta0(:), t, 'pchip');
% cerrar el ciclo (el modelo asume periodicidad)
th(end) = th(1); ta(end) = ta(1);
end

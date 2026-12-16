function [exo] = ankleExoRotSpring(init, settings_orthosis)
% ANKLEEXOROTSPRING - PredSim exo with a torsional-spring interface (ankle angle from a reference run).
% --------------------------------------------------------------------------
% ankleExoRotSpring
%   Exoesqueleto de tobillo (perfil de torque de Zhang 2017) con interfaz de
%   tejido blando modelada como RESORTE TORSIONAL puro entre el modulo del exo
%   (angulo theta_e) y el tobillo humano (angulo theta_h):
%
%       tau_i = K*(theta_e - theta_h) + C*d(theta_e - theta_h)/dt     (C = 0)
%       I_e*theta_e'' = tau_e - tau_i - c_exo*theta_e'
%
%   Con delta = theta_e - theta_h:
%       I_e*delta'' + (C+c_exo)*delta' + K*delta = tau_e - I_e*theta_h'' - c_exo*theta_h'
%
%   LIMITACION (importante): la clase Orthosis de esta version solo acepta
%   momentos NUMERICOS por intervalo de malla (addBodyMoment con matriz), no
%   expresiones dependientes de los estados del OCP. Por eso theta_h se toma de
%   una trayectoria de REFERENCIA (settings.theta_h_ref, p.ej. del caso sin exo o
%   de la pasada anterior) y la EDO se resuelve en forma periodica exacta (FFT).
%   Es un acoplamiento en un sentido (theta_h -> tau_i). Para acoplamiento total
%   dentro del OCP hay que ampliar Orthosis.m.
%
% settings_orthosis (ademas de los campos de ankleExoZhang2017):
%   K_rot        [Nm/rad]  rigidez torsional de la interfaz
%   C_rot        [Nm s/rad] amortiguamiento de la interfaz (0 = resorte puro)
%   I_exo        [kg m^2]  inercia efectiva del modulo exo (>0)
%   c_exo        [Nm s/rad] amortiguamiento del eje theta_e (opcional, def. 0.02)
%   theta_h_ref  vector con theta_h en rad, POSITIVO = plantarflexion, a lo largo
%                de la zancada (0-100 %, primer y ultimo punto = mismo instante)
%   T_stride     [s] duracion de la zancada de referencia
%   diag_file    (opcional) ruta .mat donde guardar tau_e, tau_i, delta, theta_h
% --------------------------------------------------------------------------

exo = Orthosis('exo',init,true);

% ---- parametros del perfil de Zhang ----
if isfield(settings_orthosis,'isFullGaitCycle')
    isFullGaitCycle = settings_orthosis.isFullGaitCycle;
else
    isFullGaitCycle = false;
end
exo_params = [settings_orthosis.peak_torque, settings_orthosis.peak_time, ...
              settings_orthosis.rise_time,   settings_orthosis.fall_time];
side = settings_orthosis.left_right;

% ---- parametros de la interfaz ----
K     = settings_orthosis.K_rot;
C     = getdef(settings_orthosis,'C_rot',0);
Ie    = settings_orthosis.I_exo;
c_exo = getdef(settings_orthosis,'c_exo',0.02);
T     = getdef(settings_orthosis,'T_stride',1.0);

% ---- malla de control (igual que ankleExoZhang2017) ----
N_control = exo.getNmesh();
if isFullGaitCycle, N_stride = N_control; else, N_stride = N_control*2; end
mesh_control = (1:N_control);
if strcmp(side,'l')
    mesh_control = mesh_control + N_stride/2;
    mesh_control = mod(mesh_control-1,N_stride)+1;
end

% ---- generador de torque deseado (Zhang) ----
tmp = pwd;
cd(settings_orthosis.dependencies_path);
fun = str2func('desired_torque_generator');
cd(tmp);

% ---- zancada completa en malla fina: fraccion de zancada g = k/Nf, k=1..Nf ----
Nf = 256;
g  = (1:Nf)'/Nf;
tau_e = zeros(Nf,1);
for k = 1:Nf
    tau_e(k) = fun(g(k), 1, exo_params);
end

% theta_h de referencia (plantarflexion positiva), remuestreado a la malla fina
if isfield(settings_orthosis,'theta_h_ref') && ~isempty(settings_orthosis.theta_h_ref)
    th_ref = settings_orthosis.theta_h_ref(:);
    Nr = numel(th_ref);
    if abs(th_ref(1) - th_ref(end)) > 0.02*(max(th_ref)-min(th_ref))
        % serie "abierta" (N muestras en [0,1)): cerrar el ciclo con la primera muestra
        xr = ((0:Nr)/Nr)';  yr = [th_ref; th_ref(1)];
    else
        xr = linspace(0,1,Nr)';  yr = th_ref;   % serie ya cerrada (primer = ultimo punto)
    end
    th = interp1(xr, yr, g, 'pchip');
else
    warning('ankleExoRotSpring: sin theta_h_ref, se asume theta_h = 0 (sin acoplamiento inercial).');
    th = zeros(Nf,1);
end

% ---- solucion periodica exacta en frecuencia ----
n = [0:Nf/2-1, -Nf/2:-1]';
s = 1i*2*pi*n/T;                                  % variable de Laplace s = j*w
TE = fft(tau_e);  TH = fft(th);
den   = Ie*s.^2 + (C+c_exo)*s + K;
DELTA = (TE - (Ie*s.^2 + c_exo*s).*TH) ./ den;    % delta = theta_e - theta_h
TAUI  = (K + C*s).*DELTA;                         % tau_i = K*delta + C*delta'
delta = real(ifft(DELTA));
tau_i = real(ifft(TAUI));

% ---- muestrear tau_i en la malla de control y aplicar como momento ----
mi = mesh_control(:)'/N_stride;                   % fraccion de zancada en (0,1]
T_ankle = zeros(3,N_control);
T_ankle(3,:) = interp1([0;g], [tau_i(end);tau_i], mi, 'linear');

exo.addBodyMoment(T_ankle, ['T_exo_shank_',side],['tibia_',side]);
exo.addBodyMoment(-T_ankle, ['T_exo_foot_',side],['calcn_',side],['tibia_',side]);

% ---- diagnostico para post-procesamiento ----
if isfield(settings_orthosis,'diag_file') && strcmp(side,'r')
    gc = g*100;                                   %#ok<NASGU>
    theta_h = th;  theta_e = th + delta;          %#ok<NASGU>
    save(settings_orthosis.diag_file,'gc','tau_e','tau_i','delta','theta_h','theta_e','K','Ie','T');
end

fprintf('   [ExoRotSpring %s] K=%g Nm/rad, Ie=%g | pico tau_e=%.1f Nm -> pico tau_i=%.1f Nm\n', ...
        side, K, Ie, max(tau_e), max(tau_i));
end

function v = getdef(s, f, d)
    if isfield(s,f), v = s.(f); else, v = d; end
end

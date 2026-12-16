function [exo] = ankleExoSoftTissue(init, settings_orthosis)
% ANKLEEXOSOFTTISSUE - PredSim exo with a spring-damper interface coupled inside the optimization.
% --------------------------------------------------------------------------
% ankleExoSoftTissue
%   Exo de tobillo (perfil de Zhang 2017) con interfaz de tejido blando
%   ACOPLADA DENTRO DEL OCP. Usa la clase Orthosis tal cual (sin modificarla):
%   tau_i es una expresion simbolica de la posicion y velocidad del tobillo.
%
%   Modelo (positivo = plantarflexion):
%       theta_h  = -ankle_angle          (variable del OCP)
%       theta_e(t)                       (trayectoria del motor, PRESCRITA)
%       delta    = theta_e - theta_h
%       tau_i    = interface_torque(delta, ddelta)   <-- AQUI se cambia el modelo
%                = K*delta + C*ddelta    (ahora)
%
%   theta_e(t) se construye para que, con la cinematica del caso sin exo,
%   tau_i = tau_e (perfil de Zhang):
%       theta_e(t) = theta_h_ref(t) + tau_e(t)/K
%   Si la cinematica cambia, el torque cambia en K*(delta theta_h).
%
%   LIMITE: theta_e NO es un estado del OCP (Orthosis no puede crear estados).
%   Es un motor con control de posicion perfecto. Un theta_e dinamico con
%   inercia requeriria agregar estados al OCP (modificar el nucleo de PredSim).
%
% settings_orthosis:
%   peak_torque, peak_time, rise_time, fall_time, left_right, dependencies_path
%   K_rot        [Nm/rad]    rigidez (>0)
%   C_rot        [Nm s/rad]  amortiguamiento (def. 0)
%   theta_h_ref  vector theta_h en rad (pf+) de la zancada del caso sin exo
%   T_stride     [s]         duracion de zancada del caso sin exo
%   postproc     (opc.) true = guarda tau_i y delta en R.orthosis (def. false)
% --------------------------------------------------------------------------

exo = Orthosis('exo',init,true);

if isfield(settings_orthosis,'isFullGaitCycle')
    isFullGaitCycle = settings_orthosis.isFullGaitCycle;
else
    isFullGaitCycle = false;
end
exo_params = [settings_orthosis.peak_torque, settings_orthosis.peak_time, ...
              settings_orthosis.rise_time,   settings_orthosis.fall_time];
side = settings_orthosis.left_right;

K = settings_orthosis.K_rot;
C = getdef(settings_orthosis,'C_rot',0);
T = getdef(settings_orthosis,'T_stride',1.0);
assert(K > 0, 'K_rot debe ser > 0');

% ---- malla de control ----
N_control = exo.getNmesh();
if isFullGaitCycle, N_stride = N_control; else, N_stride = N_control*2; end
mesh_control = (1:N_control);
if strcmp(side,'l')
    mesh_control = mesh_control + N_stride/2;
    mesh_control = mod(mesh_control-1,N_stride)+1;
end
mi = mesh_control(:)'/N_stride;                  % fraccion de zancada (0,1]

% ---- torque deseado (Zhang) en malla fina ----
tmp = pwd;
cd(settings_orthosis.dependencies_path);
fun = str2func('desired_torque_generator');
cd(tmp);
Nf = 256;  g = (1:Nf)'/Nf;
tau_e = zeros(Nf,1);
for k = 1:Nf
    tau_e(k) = fun(g(k), 1, exo_params);
end

% ---- theta_h de referencia (pf+) en malla fina ----
th_ref = settings_orthosis.theta_h_ref(:);
Nr = numel(th_ref);
if abs(th_ref(1) - th_ref(end)) > 0.02*(max(th_ref)-min(th_ref))
    xr = ((0:Nr)/Nr)';  yr = [th_ref; th_ref(1)];
else
    xr = linspace(0,1,Nr)';  yr = th_ref;
end
th = interp1(xr, yr, g, 'pchip');

% ---- trayectoria prescrita del motor y su derivada (periodica) ----
th_e  = th + tau_e/K;
dt    = T/Nf;
dth_e = (circshift(th_e,-1) - circshift(th_e,1))/(2*dt);

sample = @(y) interp1([0;g],[y(end);y],mi,'linear');   % 1 x N_control
th_e_m  = sample(th_e);
dth_e_m = sample(dth_e);

% ---- variables del OCP: tobillo humano (dorsiflexion + en OpenSim) ----
coord = ['ankle_angle_',side];
q  = exo.var_coord(coord,'pos');
dq = exo.var_coord(coord,'vel');
th_h  = -q;
dth_h = -dq;

% ---- interfaz ----
delta  = th_e_m  - th_h;
ddelta = dth_e_m - dth_h;
tau_i  = interface_torque(delta, ddelta, K, C);

% ---- aplicar: +tau_i en tibia, -tau_i en calcaneo (igual que Zhang) ----
Z = casadi.SX.zeros(1,N_control);
T_ankle = [Z; Z; tau_i];
exo.addBodyMoment( T_ankle, ['T_exo_shank_',side],['tibia_',side]);
exo.addBodyMoment(-T_ankle, ['T_exo_foot_',side],['calcn_',side],['tibia_',side]);

if getdef(settings_orthosis,'postproc',false)
    exo.addVarToPostProcessing(tau_i,  ['tau_i_',side]);
    exo.addVarToPostProcessing(delta,  ['delta_',side]);
end

fprintf('   [ExoSoftTissue %s] K=%g C=%g | pico tau_e=%.1f Nm | excursion theta_e-theta_h_ref=%.1f deg\n', ...
        side, K, C, max(tau_e), rad2deg(max(tau_e)/K));
end

% ======================================================================
% MODELO DE LA INTERFAZ: aqui se agrega amortiguador, no linealidad, etc.
% delta, ddelta son expresiones CasADi (1 x N_control).
% Ej. endurecimiento: tau = K*delta + K3*delta.^3 + C*ddelta;
% ======================================================================
function tau = interface_torque(delta, ddelta, K, C)
    tau = K*delta + C*ddelta;
end

function v = getdef(s, f, d)
    if isfield(s,f), v = s.(f); else, v = d; end
end

function [exo] = ankleExoTimoshenko(init, settings_orthosis)
% ANKLEEXOTIMOSHENKO - PredSim exo: applies the cuff and foot-plate loads.
% --------------------------------------------------------------------------
% ankleExoTimoshenko
%   Ankle exoskeleton with the Zhang et al. (2017) torque profile, but the
%   torque does NOT go into the ankle as an ideal moment. The motor acts
%   between exo_shank and exo_foot, and the human only receives loads
%   through:
%     - the cuff on the shank (soft tissue = corotational Timoshenko beam):
%         force F_A at point A and moment M_A on tibia
%     - the footplate on the foot (rigid, point P):
%         force F_foot and moment M_foot on calcn
%   With dx = dy = 0 the shank receives exactly tau_m (same as Zhang2017).
%   With misalignment it receives tau_m + dO x F_A plus parasitic forces.
%
%   Based on ankleExoZhang2017 (Lars D'Hondt, PredSim). Needs, on the path:
%   exoInterfaceParams.m, timoshenkoInterface.m, buildExoInterfaceFunction.m
%
% USE (main.m):
%   S.orthosis.settings{1}.function_name     = 'ankleExoTimoshenko';
%   S.orthosis.settings{1}.dependencies_path = '...';  % desired_torque_generator
%   S.orthosis.settings{1}.left_right        = 'r';
%   S.orthosis.settings{1}.peak_torque       = 30;     % same as your SO2
%   S.orthosis.settings{1}.peak_time         = 52.9;
%   S.orthosis.settings{1}.rise_time         = 26.2;
%   S.orthosis.settings{1}.fall_time         = 9.8;
%   S.orthosis.settings{1}.isFullGaitCycle   = true;
%   S.orthosis.settings{1}.interface.dx      = 0.02;   % any field of exoInterfaceParams
%   S.orthosis.settings{1}.interface.dy      = 0.01;
%   (repeat with settings{2} and left_right = 'l')
%
%   Joint centre locations (defaults: Falisse_et_al_2022.osim):
%     ankle_in_tibia : translation of tibia_X_offset in joint ankle_X
%     ankle_in_calcn : minus the translation of talus_X_offset in subtalar_X
% --------------------------------------------------------------------------

import casadi.*

exo = Orthosis('exo', init, true);

% ---------------- settings ----------------
if isfield(settings_orthosis, 'isFullGaitCycle')
    isFullGaitCycle = settings_orthosis.isFullGaitCycle;
else
    isFullGaitCycle = false;
end
exo_params(1) = settings_orthosis.peak_torque;
exo_params(2) = settings_orthosis.peak_time;
exo_params(3) = settings_orthosis.rise_time;
exo_params(4) = settings_orthosis.fall_time;
side = settings_orthosis.left_right;

if isfield(settings_orthosis, 'interface')
    p = exoInterfaceParams(settings_orthosis.interface);
else
    p = exoInterfaceParams();
end

zsign = 1; if strcmp(side, 'l'), zsign = -1; end
if isfield(settings_orthosis, 'ankle_in_tibia')
    ankle_in_tibia = settings_orthosis.ankle_in_tibia;
else
    ankle_in_tibia = [0, -0.41569482919276374, 0];
end
if isfield(settings_orthosis, 'ankle_in_calcn')
    ankle_in_calcn = settings_orthosis.ankle_in_calcn;
else
    ankle_in_calcn = [0.044572091911732052, 0.038339127654237436, -zsign*0.0072382810732195581];
end

% ---------------- torque profile (identical to ankleExoZhang2017) ----------------
N_control = exo.getNmesh();
if isFullGaitCycle
    N_stride = N_control;
else
    N_stride = N_control*2;
end
mesh_control = (1:N_control);
if strcmp(side, 'l')
    mesh_control = mesh_control + N_stride/2;
    mesh_control = mod(mesh_control-1, N_stride) + 1;
end
tmp = pwd;
cd(settings_orthosis.dependencies_path);
fun = str2func('desired_torque_generator');
cd(tmp);
tau_m = zeros(1, N_control);
for i = 1:N_control
    tau_m(i) = fun(mesh_control(i)/N_stride, 1, exo_params);
end

% ---------------- interface ----------------
f_int = buildExoInterfaceFunction(p);
q = exo.var_coord(['ankle_angle_', side]);   % 1 x N_control

F_A3 = SX.zeros(3, N_control);  M_A3 = SX.zeros(3, N_control);
F_P3 = SX.zeros(3, N_control);  M_P3 = SX.zeros(3, N_control);
th_e  = SX.zeros(1, N_control); tau_h = SX.zeros(1, N_control);
Fn    = SX.zeros(1, N_control); Fs    = SX.zeros(1, N_control);
Lrat  = SX.zeros(1, N_control); res   = SX.zeros(1, N_control);

for i = 1:N_control
    [the_i, FA_i, MA_i, Ff_i, Mf_i, tauh_i, Fn_i, Fs_i, Lr_i, r_i] = f_int(q(i), tau_m(i));
    F_A3(1:2, i) = FA_i;   M_A3(3, i) = MA_i;
    F_P3(1:2, i) = Ff_i;   M_P3(3, i) = Mf_i;
    th_e(i) = the_i; tau_h(i) = tauh_i; Fn(i) = Fn_i; Fs(i) = Fs_i;
    Lrat(i) = Lr_i; res(i) = r_i;
end

% points in body frames (numeric)
A_in_tibia = ankle_in_tibia + [p.rh(1), p.rh(2), 0];
P_in_calcn = ankle_in_calcn + [p.P(1),  p.P(2),  0];

% loads on the human (vectors expressed in the calcn frame = foot frame)
exo.addBodyForce(F_A3,  ['F_cuff_shank_', side], ['tibia_', side], A_in_tibia, ['calcn_', side]);
exo.addBodyMoment(M_A3, ['M_cuff_shank_', side], ['tibia_', side], ['calcn_', side]);
exo.addBodyForce(F_P3,  ['F_footplate_', side],  ['calcn_', side], P_in_calcn, ['calcn_', side]);
exo.addBodyMoment(M_P3, ['M_footplate_', side],  ['calcn_', side], ['calcn_', side]);

% post-processing: R.orthosis.separate{i}.(label)
exo.addVarToPostProcessing(tau_m,  'tau_motor');
exo.addVarToPostProcessing(tau_h,  'tau_human_ST');
exo.addVarToPostProcessing(Fn,     'F_normal_cuff');
exo.addVarToPostProcessing(Fs,     'F_shear_cuff');
exo.addVarToPostProcessing(th_e,   'theta_exo');
exo.addVarToPostProcessing(Lrat,   'beam_length_ratio');
exo.addVarToPostProcessing(res,    'equilibrium_residual');
end

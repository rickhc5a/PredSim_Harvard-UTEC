function [exo] = ankleExoPerfilMef(init, settings_orthosis)
% ANKLEEXOPERFILMEF  Igual que ankleExoZhang2017 (misma indexacion por malla, mismo
% punto de aplicacion: +T en tibia, -T en calcn), pero el momento aplicado es el
% momento EFECTIVO M_ef que llega al tobillo a traves de la interfaz blanda,
% calculado fuera del OCP con interfaz_exo_2d.m (acoplamiento en un sentido).
%
% settings_orthosis:
%   perfil_file : .mat con  M_ef_c  (1 x N_stride, N·m, plantarflexion +), indexado
%                 como ankleExoZhang2017: elemento j <-> fun(j/N_stride).
%   left_right  : 'r' / 'l'
%   isFullGaitCycle (opc.)

exo = Orthosis('exo',init,true);

if isfield(settings_orthosis,'isFullGaitCycle')
    isFullGaitCycle = settings_orthosis.isFullGaitCycle;
else
    isFullGaitCycle = false;
end
side = settings_orthosis.left_right;

N_control = exo.getNmesh();
if isFullGaitCycle, N_stride = N_control; else, N_stride = N_control*2; end
mesh_control = (1:N_control);
if strcmp(side,'l')
    mesh_control = mesh_control + N_stride/2;
    mesh_control = mod(mesh_control-1,N_stride)+1;
end

Pf = load(settings_orthosis.perfil_file, 'M_ef_c');
M = Pf.M_ef_c(:)';
assert(numel(M) == N_stride, 'ankleExoPerfilMef: el perfil tiene %d puntos y N_stride = %d', numel(M), N_stride);

T_ankle = zeros(3,N_control);
T_ankle(3,:) = M(mesh_control);

exo.addBodyMoment(T_ankle, ['T_exo_shank_',side],['tibia_',side]);
exo.addBodyMoment(-T_ankle, ['T_exo_foot_',side],['calcn_',side],['tibia_',side]);
end

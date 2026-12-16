%% check_exo_function.m - Quick test of ankleExoSoftTissue without simulating.
% Verifica ankleExoSoftTissue SIN simular (segundos).
%  Test 1: con q = -theta_h_ref y qdot = 0, el momento debe igualar al de ankleExoZhang2017.
%  Test 2: dTau/dq debe ser +K (mas dorsiflexion -> mas torque de plantarflexion).
%  Test 3: con C > 0, dTau/dqdot debe ser +C (ddelta = dth_e + qdot, porque th_h' = -qdot).

clear; clc;
import org.opensim.modeling.*
setenv('PATH', ['C:\hsl;' getenv('PATH')]);

pathRepo   = 'C:\PredSim';
zhang_path = 'C:\Users\rickh\Downloads\aal5054_zhang_sm_data_s2';
subject    = 'Falisse_et_al_2022_exo';
addpath(pathRepo); addpath(fullfile(pathRepo,'DefaultSettings'));
addpath(genpath(fullfile(pathRepo,'exo_project'))); addpath(zhang_path); rehash;

osim_p = fullfile(pathRepo,'exo_project','Subjects',subject,[subject '.osim']);
N = 50;                                   % puntos de malla de prueba (medio ciclo)
init = struct('Nmesh', N, 'osimPath', osim_p);

mass = 0; m = Model(osim_p); m.initSystem();
for b = 0:m.getBodySet().getSize()-1, mass = mass + m.getBodySet().get(b).get_mass(); end

base = struct('dependencies_path', zhang_path, 'peak_torque', 0.34*mass, ...
              'peak_time', 54.8, 'rise_time', 21.0, 'fall_time', 9.6, ...
              'plotAssistanceProfile', false);

% theta_h de referencia sintetica (pf+), periodica, 201 puntos cerrados
gg   = linspace(0,1,201)';
thf  = @(g) 0.2*sin(2*pi*g) + 0.1;
th_ref = thf(gg);   T_stride = 1.1;
K = 150;  C = 5;

for side = 'rl'
    fprintf('\n===== lado %s =====\n', side);
    % fracciones de zancada de la malla (igual que en las funciones)
    mc = 1:N;  if side=='l', mc = mod(mc + N - 1, 2*N) + 1; end
    mi = mc/(2*N);

    % --- Zhang ---
    sz = base; sz.left_right = side;
    fz = ankleExoZhang2017(init, sz).getFunction();
    rz = fz();   tauZ = full(rz.(['BodyMoment_T_exo_shank_' side]));   tauZ = tauZ(3,:);

    % --- SoftTissue ---
    ss = base; ss.left_right = side; ss.K_rot = K; ss.C_rot = 0;
    ss.theta_h_ref = th_ref; ss.T_stride = T_stride;
    fs = ankleExoSoftTissue(init, ss).getFunction();
    cn = ['coord_ankle_angle_' side];
    ev = @(q,dq) full(getfield(fs.call(struct([cn '_pos'], casadi.DM(q), [cn '_vel'], casadi.DM(dq))), ...
                                ['BodyMoment_T_exo_shank_' side]));
    q0 = -thf(mi)';                      % q = -theta_h
    M  = ev(q0, zeros(1,N));  tauS = M(3,:);

    err = max(abs(tauS - tauZ));
    fprintf('Test 1: pico Zhang = %.2f Nm | pico SoftTissue = %.2f Nm | max|dif| = %.3f Nm (%.2f%% del pico)\n', ...
            max(tauZ), max(tauS), err, 100*err/max(tauZ));
    fprintf('        pico esperado 0.34*masa = %.2f Nm (masa %.2f kg)\n', 0.34*mass, mass);

    % --- Test 2: sensibilidad a q ---
    h = 1e-3;
    Mp = ev(q0 + h, zeros(1,N));
    slope = (Mp(3,:) - tauS)/h;
    fprintf('Test 2: dTau/dq = %.1f (esperado +K = +%g) | min %.1f max %.1f\n', mean(slope), K, min(slope), max(slope));

    % --- Test 3: amortiguador ---
    ss.C_rot = C;
    fs2 = ankleExoSoftTissue(init, ss).getFunction();
    ev2 = @(q,dq) full(getfield(fs2.call(struct([cn '_pos'], casadi.DM(q), [cn '_vel'], casadi.DM(dq))), ...
                                 ['BodyMoment_T_exo_shank_' side]));
    A = ev2(q0, zeros(1,N));  B = ev2(q0, h*ones(1,N));
    slopeC = (B(3,:) - A(3,:))/h;
    fprintf('Test 3: dTau/dqdot = %.2f (esperado +C = +%g)\n', mean(slopeC), C);
end

function f = buildExoInterfaceFunction(p)
% buildExoInterfaceFunction
%   CasADi Function for the quasi-static, massless exo:
%       given the ankle angle q and the motor torque tau_m,
%       find th_e such that  tau_m + tau_e(th_h, th_e) = 0
%   and return the loads that go into the musculoskeletal model.
%
%   Solved with an unrolled Newton method (torque continuation in n_ramp
%   substeps, n_newton steps each, clamped steps). Unrolled = fixed number
%   of operations, so it is smooth and differentiable inside the OCP.
%
%   Mapping to OpenSim (Falisse/gait2392 conventions):
%     th_h = th_h0 - q      (dorsiflexion q>0 tilts the shank forward,
%                            i.e. clockwise in the foot frame)
%     tau_m > 0  = same sign as T_ankle(3,:) of ankleExoZhang2017
%                  (moment on the tibia about +z  -> plantarflexion assist)
%
%   Elastic only (rates = 0): with a prescribed motor torque and a massless
%   exo, damping cannot be resolved algebraically. Use the dynamic offline
%   case (test_exoInterface.m, part 3) to study b.
%
% f(q, tau_m) -> [th_e, F_A(2x1), M_A, F_foot(2x1), M_foot, tau_h, Fn, Fs, L_ratio, residual]

import casadi.*

th_h = SX.sym('th_h');
th_e = SX.sym('th_e');
tau  = SX.sym('tau');
o    = timoshenkoInterface(th_h, th_e, 0, 0, p);
r    = tau + o.tau_e;
f_r  = Function('f_r', {th_e, th_h, tau}, {r, jacobian(r, th_e)});

q   = SX.sym('q');
T   = SX.sym('tau_m');
th  = p.th_h0 - q;

% initial guess: the exo cuff point follows the human cuff point around O_e
Oe    = [p.dx; p.dy];
c_now = rot2(th)*p.rh - Oe;
c_ref = rot2(p.th_h0)*p.rh - Oe;
u = p.th_e0 + atan2(c_now(2), c_now(1)) - atan2(c_ref(2), c_ref(1));

for k = 0:p.n_ramp
    Tk = T*k/p.n_ramp;
    for it = 1:p.n_newton
        [rk, Jk] = f_r(u, th, Tk);
        du = rk/Jk;
        u  = u - fmin(fmax(du, -p.max_step), p.max_step);
    end
end

o   = timoshenkoInterface(th, u, 0, 0, p);
res = T + o.tau_e;

f = Function('exoInterface', {q, T}, ...
    {u, o.FA, o.MA, o.F_foot, o.M_foot, o.tau_h, o.Fn, o.Fs, o.L/p.Lref, res}, ...
    {'q', 'tau_m'}, ...
    {'th_e', 'F_A', 'M_A', 'F_foot', 'M_foot', 'tau_h', 'Fn', 'Fs', 'L_ratio', 'residual'});
end

function R = rot2(th)
R = [cos(th) -sin(th); sin(th) cos(th)];
end

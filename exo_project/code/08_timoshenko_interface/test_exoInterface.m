%% test_exoInterface.m - 9 tests of the model. Run before PredSim.
% Run BEFORE PredSim. Needs CasADi on the path and the three files:
% exoInterfaceParams.m, timoshenkoInterface.m, buildExoInterfaceFunction.m
%
% Part 1: verification checklist from the guide (section 16)
% Part 2: misalignment sweep (quasi-static, same function PredSim uses)
% Part 3: dynamic gait case with exo inertia + damping b (offline, Case B)

clear; clc; close all
import casadi.*
tol = 1e-6;

%% ===== Part 1: verification =====
fprintf('--- Part 1: verification ---\n')
p = exoInterfaceParams();
f = buildExoInterfaceFunction(p);

% 1) zero deformation -> zero force
o = timoshenkoInterface(p.th_h0, p.th_e0, 0, 0, p);
check('Zero deformation gives zero force', norm(o.g) < tol);

% 2) rigid rotation (aligned, no torque) -> no tissue force
[the, FA] = f(0.3, 0);
check('Rigid rotation gives no force', norm(full(FA)) < 1e-7);

% 3) equal and opposite
o = timoshenkoInterface(0.1, 0.13, 0.5, -0.2, p);
check('F_A = -F_B', norm(o.FA + o.FB) < tol);

% 4) Jacobian (virtual work) torque == force/moment torque
Q = -o.Jz.'*o.g;
check('Virtual-work torques == force-based torques', ...
      abs(Q(1) - o.tau_h) < tol && abs(Q(2) - o.tau_e) < tol);

% 5) aligned joints -> human gets exactly the motor torque
[~, ~, ~, ~, ~, tau_h, ~, ~, ~, res] = f(-0.1, 30);
check('Aligned: tau_h = tau_m', abs(full(tau_h) - 30) < tol && abs(full(res)) < tol);

% 6) misaligned: guide eq.  tau_h = tau_m + dO x F_A
pm = exoInterfaceParams('dx', 0.02, 'dy', 0.01);
fm = buildExoInterfaceFunction(pm);
[the, FA, ~, ~, ~, tau_h, Fn, Fs, ~, res] = fm(-0.1, 30);
FA = full(FA);
pred = 30 + pm.dx*FA(2) - pm.dy*FA(1);
check('Misaligned: tau_h = tau_m + dx*FAy - dy*FAx', abs(full(tau_h) - pred) < tol);
fprintf('      (dx=20, dy=10 mm, 30 Nm) tau_h = %.2f Nm, Fn = %.1f N, Fs = %.1f N\n', ...
        full(tau_h), full(Fn), full(Fs));

% 7) the human as a whole receives zero net moment (exo is internal)
[the, FA, MA, Ff, Mf] = fm(-0.1, 30);
oo = timoshenkoInterface(pm.th_h0 + 0.1, full(the), 0, 0, pm);
Ff = full(Ff);
net = oo.tau_h + (pm.P(1)*Ff(2) - pm.P(2)*Ff(1)) + full(Mf);
check('Net moment on the human = 0', abs(net) < tol);

% 8) dissipation >= 0
ok = true;
for k = 1:200
    x = randn(4,1).*[0.3; 0.3; 3; 3];
    oi = timoshenkoInterface(x(1), x(2), x(3), x(4), pm);
    ok = ok && oi.Pdiss >= -1e-12;
end
check('Dissipation >= 0 (200 random states)', ok);

% 9) Newton converged over the gait range
worst = 0;
for qq = linspace(-0.45, 0.45, 19)
    for TT = [-20 0 15 30 45]
        [~,~,~,~,~,~,~,~,~,res] = fm(qq, TT);
        worst = max(worst, abs(full(res)));
    end
end
check(sprintf('Equilibrium residual over the range (worst %.1e Nm)', worst), worst < 1e-6);

%% ===== Part 2: misalignment sweep =====
fprintf('\n--- Part 2: misalignment sweep (q = -0.1 rad) ---\n')
dxs = -0.02:0.01:0.02;  dys = -0.02:0.01:0.02;
TH = zeros(numel(dys), numel(dxs)); FN = TH; FS = TH; PAR = TH;
for i = 1:numel(dys)
    for j = 1:numel(dxs)
        ps = exoInterfaceParams('dx', dxs(j), 'dy', dys(i));
        fs = buildExoInterfaceFunction(ps);
        [~,~,~,~,~,th,fn,fsh] = fs(-0.1, 30);
        TH(i,j) = full(th); FN(i,j) = full(fn); FS(i,j) = full(fsh);
        [~,~,~,~,~,~,~,fsh0] = fs(-0.1, 0);   % parasitic shear at zero motor torque
        PAR(i,j) = full(fsh0);
    end
end
figure('Name', 'Misalignment sweep');
labels = {'\tau_h (\tau_m = 30 Nm) [Nm]', 'F_n [N]', 'F_s [N]', 'F_s with \tau_m = 0 [N]'};
data = {TH, FN, FS, PAR};
for k = 1:4
    subplot(2,2,k); imagesc(dxs*1e3, dys*1e3, data{k}); axis xy; colorbar
    xlabel('dx [mm]'); ylabel('dy [mm]'); title(labels{k});
end

%% ===== Part 3: dynamic gait case (exo inertia + damping) =====
fprintf('\n--- Part 3: dynamic gait case ---\n')
% Replace these two with your PredSim data (ankle angle in rad, exo torque in Nm),
% e.g. from your SO2 ideal-torque result, as functions of time.
Tgait   = 1.1;
q_gait  = @(t) 0.15*sin(2*pi*t/Tgait) - 0.1;
qd_gait = @(t) 0.15*2*pi/Tgait*cos(2*pi*t/Tgait);
taum    = @(t) 30*exp(-((mod(t/Tgait,1) - 0.5)/0.06).^2);

Je    = 0.01;               % exo shank inertia about O_e [kg m^2]
betas = [0 0.02 0.05 0.15]; % retardation times to compare [s]
tt    = linspace(Tgait, 2*Tgait, 300);   % evaluate 2nd stride (transient gone)
figure('Name', 'Dynamic gait case'); hold on
for kb = 1:numel(betas)
    pd  = exoInterfaceParams('dx', 0.02, 'dy', 0.01, 'beta', betas(kb));
    rhs = @(t, x) exoRHS(t, x, pd, Je, q_gait, qd_gait, taum);
    x0  = [pd.th_h0 - q_gait(0); -qd_gait(0)];
    sol = ode15s(rhs, [0 2*Tgait], x0, odeset('RelTol', 1e-6, 'AbsTol', 1e-8));
    X   = deval(sol, tt);
    tauh = zeros(size(tt)); Pd = tauh;
    for i = 1:numel(tt)
        oi = timoshenkoInterface(pd.th_h0 - q_gait(tt(i)), X(1,i), -qd_gait(tt(i)), X(2,i), pd);
        tauh(i) = oi.tau_h; Pd(i) = oi.Pdiss;
    end
    fprintf('beta = %.2f s: peak tau_h = %.2f Nm (motor 30), E_diss = %.3f J/stride\n', ...
            betas(kb), max(tauh), trapz(tt, Pd));
    plot((tt - Tgait)/Tgait*100, tauh, 'DisplayName', sprintf('\\beta = %.2f s', betas(kb)));
end
plot((tt - Tgait)/Tgait*100, taum(tt), 'k--', 'DisplayName', '\tau_m (motor)');
xlabel('Gait cycle [%]'); ylabel('Torque on the human shank [Nm]'); legend; grid on

function check(name, ok)
if ok, s = 'PASS'; else, s = 'FAIL'; end
fprintf('%s  %s\n', s, name);
end

function xd = exoRHS(t, x, pd, Je, q_gait, qd_gait, taum)
% Case B: human ankle prescribed, exo shank free (inertia Je), motor torque taum(t)
o  = timoshenkoInterface(pd.th_h0 - q_gait(t), x(1), -qd_gait(t), x(2), pd);
xd = [x(2); (taum(t) + o.tau_e)/Je];
end

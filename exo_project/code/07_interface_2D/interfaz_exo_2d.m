function S = interfaz_exo_2d(t, theta, tau_in, P)
% INTERFAZ_EXO_2D  Resuelve la interfaz blanda exo-pierna a lo largo del ciclo de marcha.
%
% Modelo (plano sagital local de la tibia; ver params_interfaz.m):
%   - Plantilla del exo soldada al pie: la bisagra O se mueve con el pie, O(theta) = R(theta)*d
%   - exo_shank: cuerpo rigido SIN masa que gira alrededor de O con angulo phi (respecto a la tibia)
%   - Cuff: bushing entre el punto Ce del exo_shank y el punto c de la tibia
%       Ce    = O + R(phi)*(c - d)
%       Delta = Ce - c                      (Delta(1)=u_n compresion, Delta(2)=u_t deslizamiento)
%       F_e   = -K*Delta - B*dDelta/dt      (fuerza del tejido SOBRE el exo)
%       M_e   = -kphi*phi - bphi*dphi/dt
%   - Equilibrio del exo_shank alrededor de O:  tau + (Ce-O) x F_e + M_e = 0   -> phi(t)
%   - Lo que recibe el humano:
%       pie  : fuerza F_e en O y momento -tau  -> momento efectivo de plantarflexion
%              M_ef = tau - O x F_e
%       tibia: fuerza F_h = -F_e en el cuff (normal y shear) y momento -M_e
%
% Entradas: t [s] (vector, ciclo completo), theta [rad] angulo del tobillo (dorsiflexion +),
%           tau_in [N*m] torque del motor (plantarflexion +; ignorado en modo 'resorte'), P params.
% Salida S: struct con series temporales y trabajos por ciclo.

t = t(:); theta = theta(:); tau_in = tau_in(:);
N = numel(t);
T = t(end) - t(1);
dtheta = gradiente_periodico(theta, t);

d  = P.d(:); c = P.c(:); r0 = c - d;
K  = diag([P.kn, P.kt]);
B  = diag([P.bn, P.bt]);
con_amort = any([P.bn, P.bt, P.bphi] > 0);

% interpoladores (periodicos)
fth  = @(tt) interp1(t, theta,  t(1) + mod(tt - t(1), T), 'pchip');
fdth = @(tt) interp1(t, dtheta, t(1) + mod(tt - t(1), T), 'pchip');
ftau = @(tt) interp1(t, tau_in, t(1) + mod(tt - t(1), T), 'pchip');

if ~con_amort
    % ---- cuasiestatico: ecuacion algebraica en phi para cada instante
    phi = zeros(N,1); phi0 = 0;
    opts = optimset('TolX', 1e-12);
    for i = 1:N
        g = @(ph) residuo(ph, 0, theta(i), 0, tau_in(i), P, d, r0, K, B);
        phi(i) = fzero(g, phi0, opts);
        phi0 = phi(i);
    end
    dphi = gradiente_periodico(phi, t);
else
    % ---- con amortiguamiento: g0(phi) + g1(phi)*dphi = 0  -> EDO en phi
    rhs = @(tt, ph) -g0g1(tt, ph, fth, fdth, ftau, P, d, r0, K, B);
    % 2 ciclos para eliminar transitorio; se guarda el ultimo
    opts = odeset('RelTol', 1e-7, 'AbsTol', 1e-10, 'MaxStep', T/200);
    [~, ph2] = ode15s(rhs, [t; t(2:end) + T], 0, opts);
    phi = ph2(N:end);
    dphi = zeros(N,1);
    for i = 1:N, dphi(i) = rhs(t(i) + T, phi(i)); end
end

% ---- post-proceso
S.t = t; S.theta = theta; S.dtheta = dtheta; S.phi = phi; S.dphi = dphi;
S.tau = zeros(N,1); S.Delta = zeros(N,2); S.F_e = zeros(N,2); S.M_e = zeros(N,1);
S.M_ef = zeros(N,1); S.O = zeros(N,2); S.Ce = zeros(N,2); S.P_tejido = zeros(N,1);
for i = 1:N
    [~, x] = residuo(phi(i), dphi(i), theta(i), dtheta(i), tau_in(i), P, d, r0, K, B);
    S.tau(i)    = x.tau;
    S.Delta(i,:) = x.Delta';
    S.F_e(i,:)  = x.F_e';
    S.M_e(i)    = x.M_e;
    S.O(i,:)    = x.O';
    S.Ce(i,:)   = x.Ce';
    S.M_ef(i)   = x.tau - cross2(x.O, x.F_e);
    S.P_tejido(i) = -(x.F_e' * x.dDelta) - x.M_e * dphi(i);  % potencia que entra al tejido
end
S.F_h = -S.F_e;                 % fuerza sobre la tibia
S.F_normal = S.F_h(:,1);        % (-) = empuja la pierna hacia posterior
S.F_shear  = S.F_h(:,2);        % (+) = empuja el cuff hacia proximal (migracion)
S.ang_exo  = theta - phi;       % angulo de la articulacion del exo

% potencias (W) y trabajos por ciclo (J)
S.P_motor  = S.tau .* (dphi - dtheta);   % trabajo del actuador sobre exo_shank y exo_foot
S.P_humano = S.M_ef .* (-dtheta);        % potencia de plantarflexion entregada al tobillo humano
S.W_motor_pos  = trapz(t, max(S.P_motor, 0));
S.W_humano_pos = trapz(t, max(S.P_humano, 0));
S.W_humano_net = trapz(t, S.P_humano);
S.W_motor_net  = trapz(t, S.P_motor);
S.W_tejido_disip = trapz(t, S.P_tejido);  % ~0 si no hay amortiguamiento (energia elastica se devuelve)
end

function out = g0g1(tt, ph, fth, fdth, ftau, P, d, r0, K, B)
th = fth(tt); dth = fdth(tt); ta = ftau(tt);
r_a = residuo(ph, 0, th, dth, ta, P, d, r0, K, B);
r_b = residuo(ph, 1, th, dth, ta, P, d, r0, K, B);
g1 = r_b - r_a;               % g es lineal en dphi
out = r_a / g1;               % dphi = -g0/g1
end

% =====================================================================
function [g, x] = residuo(phi, dphi, theta, dtheta, tau_in, P, d, r0, K, B)
R  = rot(theta);  dR = drot(theta);
Rp = rot(phi);    dRp = drot(phi);
O  = R*d;                 dO = dtheta*dR*d;
Ce = O + Rp*r0;
Delta  = Ce - P.c(:);
dDelta = dO + dphi*dRp*r0;
F_e = -K*Delta - B*dDelta;
M_e = -P.kphi*phi - P.bphi*dphi;
if strcmpi(P.modo, 'resorte')
    x = theta - phi - P.theta_on;                       % dorsiflexion del exo estira el resorte
    if isfield(P, 'eps_suave') && P.eps_suave > 0       % softplus: version suave (derivable) de max(x,0)
        e = P.eps_suave;
        tau = P.k_exo * (max(x, 0) + e*log1p(exp(-abs(x)/e)));
    else
        tau = P.k_exo * max(x, 0);
    end
else
    tau = tau_in;
end
g = tau + cross2(Ce - O, F_e) + M_e;
x = struct('tau', tau, 'O', O, 'Ce', Ce, 'Delta', Delta, 'dDelta', dDelta, 'F_e', F_e, 'M_e', M_e);
end

function R = rot(a),  R = [cos(a) -sin(a); sin(a) cos(a)]; end
function R = drot(a), R = [-sin(a) -cos(a); cos(a) -sin(a)]; end
function z = cross2(a, b), z = a(1)*b(2) - a(2)*b(1); end

function dy = gradiente_periodico(y, t)
% derivada centrada asumiendo que y(1) == y(end) (ciclo cerrado)
y = y(:); t = t(:); n = numel(y);
dt = t(2) - t(1);
yy = [y(end-1); y; y(2)];
dy = (yy(3:end) - yy(1:end-2)) / (2*dt);
dy = dy(1:n);
end

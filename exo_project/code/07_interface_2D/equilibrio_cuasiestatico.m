function [M_ef, F_n, F_t, phi] = equilibrio_cuasiestatico(theta, tau, P, phi0)
% EQUILIBRIO_CUASIESTATICO  Un punto (theta, tau) del modelo de interfaz, sin amortiguamiento.
%   Misma fisica que interfaz_exo_2d (modo 'torque'), pero puntual: sirve para el barrido del surrogate.
%   Devuelve el momento efectivo de plantarflexion y las fuerzas normal/shear sobre la tibia.
if nargin < 4, phi0 = 0; end
d = P.d(:); c = P.c(:); r0 = c - d; K = diag([P.kn, P.kt]);
R = @(a) [cos(a) -sin(a); sin(a) cos(a)];
cr = @(a, b) a(1)*b(2) - a(2)*b(1);
O = R(theta)*d;
Fe = @(ph) -K*(O + R(ph)*r0 - c);
g  = @(ph) tau + cr(R(ph)*r0, Fe(ph)) - P.kphi*ph;
phi = fzero(g, phi0, optimset('TolX', 1e-12));
F = Fe(phi);
M_ef = tau - cr(O, F);
F_n = -F(1);  F_t = -F(2);
end

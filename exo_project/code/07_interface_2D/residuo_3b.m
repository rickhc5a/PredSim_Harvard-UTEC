function [r, Fh, pf] = residuo_3b(q, th, tau, c, d, P, kh, R)
% RESIDUO_3B  Fuerzas generalizadas sobre las coordenadas de interfaz [tx ty rz] (exo sin masa).
tx = q(1); ty = q(2); rz = q(3);
ps  = c + [tx; ty] + R(rz)*(d - c);          % bisagra en el exo_shank (frame tibia)
pf  = R(th)*d;                               % bisagra en el exo_foot (soldado al pie)
Fh  = -kh*(ps - pf);                         % fuerza de la bisagra SOBRE el exo_shank
dR  = [-sin(rz) -cos(rz); cos(rz) -sin(rz)];
v   = dR*(d - c);
Js  = [1 0 v(1); 0 1 v(2)];                 % d ps / d [tx ty rz]
r = [-P.kn*tx; -P.kt*ty; -P.kphi*rz + tau] + Js'*Fh;
end

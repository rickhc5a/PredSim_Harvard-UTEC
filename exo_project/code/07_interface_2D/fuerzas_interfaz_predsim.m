function [Q, out] = fuerzas_interfaz_predsim(q, qd, tau, idx, P, bis)
% FUERZAS_INTERFAZ_PREDSIM  Fuerzas generalizadas del exo con interfaz blanda (nivel 3b), una pierna.
% Pensado para el modelo Falisse_et_al_2022_exo_interface.osim. Solo usa operaciones que CasADi
% acepta (q, qd, tau y bis.* pueden ser SX/MX), asi que se puede llamar dentro del problema de PredSim
% y sumar Q al balance de dinamica inversa:   T_ID(q, qd, qdd) = T_musculos + T_pasivos + Q
%
% q, qd : vectores de coordenadas del modelo completo (nq x 1)
% tau   : torque del motor del exo (plantarflexion +)
% idx   : indices en q de exo_tx, exo_ty, exo_rz y ankle_angle de esa pierna (struct)
% P     : params_interfaz() + P.kh, P.bh (bisagra) + P.az (componente z del eje del tobillo, 0.979)
% bis   : posiciones/velocidades 3D (ground) de la bisagra en exo_shank (ps, vs) y en exo_foot (pf, vf)
%         y sus jacobianos Js = d ps/d q, Jf = d pf/d q (3 x nq). En PredSim salen del external function
%         exportando esos dos puntos (OpenSimAD exporta posiciones 3D de puntos) y jacobian() de CasADi.
nq = numel(q);
Q = zeros(nq, 1);
if isa(q, 'casadi.SX') || isa(q, 'casadi.MX'), Q = q*0; end

% 1) Bushing del cuff = resorte-amortiguador sobre las coordenadas de la interfaz
Fn = -P.kn*q(idx.tx) - P.bn*qd(idx.tx);      % fuerza del tejido SOBRE el exo (normal)
Ft = -P.kt*q(idx.ty) - P.bt*qd(idx.ty);      % (shear)
Mc = -P.kphi*q(idx.rz) - P.bphi*qd(idx.rz);
Q(idx.tx) = Q(idx.tx) + Fn;
Q(idx.ty) = Q(idx.ty) + Ft;
Q(idx.rz) = Q(idx.rz) + Mc;

% 2) Bisagra exo_shank - exo_foot: bushing traslacional rigido (cierra el lazo sin restricciones)
Fh = -P.kh*(bis.ps - bis.pf) - P.bh*(bis.vs - bis.vf);   % fuerza SOBRE el exo_shank
Q = Q + bis.Js.'*Fh - bis.Jf.'*Fh;

% 3) Motor del exo: +tau sobre el exo_shank, -tau sobre el pie (aprox. sagital)
Q(idx.rz)    = Q(idx.rz) + tau;
Q(idx.ankle) = Q(idx.ankle) - P.az*tau;

% Salidas para reportar / penalizar
out.F_normal_tibia = -Fn;    % fuerza sobre la tibia (frame de la tibia)
out.F_shear_tibia  = -Ft;
out.M_cuff_tibia   = -Mc;
out.F_bisagra      = Fh;
end

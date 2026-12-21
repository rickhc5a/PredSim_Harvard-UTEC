function [M_ef, F_n, F_t] = evaluar_surrogate(S, theta, tau, k_escala, dx, dz)
% EVALUAR_SURROGATE  Evalua el polinomio ajustado en barrido_surrogate.m.
%   S = load('C:\PredSim\exo_project\results_by_week\week_10_interface_2D\figuras_modelo_2D\surrogate_interfaz.mat'); S = S.surrogate;
%   theta [rad], tau [N*m], k_escala (1 = rigidez nominal), dx, dz [m]  (vectores columna del mismo largo)
%   Mismas operaciones que en CasADi -> se puede reescribir con variables simbolicas para PredSim.
X = [theta(:) tau(:) log2(k_escala(:)) dx(:) dz(:)];
Y = monomios((X - S.mu) ./ S.sg, S.exponentes) * S.coef;
M_ef = Y(:,1); F_n = Y(:,2); F_t = Y(:,3);
end

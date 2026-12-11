%% VALIDAR_3B_VS_NIVEL2  La formulacion para PredSim (nivel 3b) reproduce el nivel 2.
% Nivel 3b: exo_shank con 3 coordenadas de interfaz q = [tx ty rz] (CustomJoint en el cuff),
%   bushing del cuff como fuerza generalizada  Q = -K q,
%   bisagra exo_shank-exo_foot como bushing traslacional MUY rigido (k_h) entre dos puntos,
%   motor: +tau en rz, -tau en el tobillo.
% Se resuelve el equilibrio (exo sin masa) para cada instante y se compara con interfaz_exo_2d.
if ~exist('fuente', 'var'), fuente = 'demo'; end
if ~exist('opciones_carga', 'var'), opciones_carga = {}; end
P = params_interfaz(); P.d = [0.02; 0.01];
D = cargar_trayectorias(fuente, opciones_carga{:});
S2 = interfaz_exo_2d(D.t, D.theta, D.tau, P);           % nivel 2

R  = @(a) [cos(a) -sin(a); sin(a) cos(a)];
cr = @(a, b) a(1)*b(2) - a(2)*b(1);
c = P.c(:); d = P.d(:);
kh_lista = [1e5 1e6 1e7];                               % rigidez de la bisagra [N/m]
err = zeros(size(kh_lista));
opts = optimset('TolFun', 1e-12, 'TolX', 1e-14, 'Display', 'off');
for j = 1:numel(kh_lista)
    kh = kh_lista(j); q = [0;0;0]; Mef3 = zeros(size(D.t));
    for i = 1:numel(D.t)
        th = D.theta(i); tau = D.tau(i);
        % residuo = fuerzas generalizadas sobre [tx ty rz] (exo sin masa -> deben sumar 0)
        res = @(q) residuo_3b(q, th, tau, c, d, P, kh, R);
        q = fsolve(res, q, opts);
        [~, Fh, pf] = residuo_3b(q, th, tau, c, d, P, kh, R);
        Mef3(i) = tau + cr(pf, Fh);                     % momento de plantarflexion sobre el pie
    end
    err(j) = max(abs(Mef3 - S2.M_ef));
    fprintf('k_bisagra = %8.0e N/m :  max |M_ef(3b) - M_ef(nivel 2)| = %.4f N*m\n', kh, err(j));
end
fprintf('Rango de M_ef nivel 2: [%.1f, %.1f] N*m\n', min(S2.M_ef), max(S2.M_ef));

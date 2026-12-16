function P = params_interfaz()
% PARAMS_INTERFAZ  Parametros del modelo 2D de interfaz exo-pierna (tobillo derecho).
%
% Convencion (frame de la TIBIA, plano sagital local, origen en el centro del tobillo A):
%   x = anterior (direccion NORMAL a la pierna)
%   y = proximal, a lo largo del shank (direccion TANGENCIAL / shear)
%   angulos positivos = antihorario visto desde la derecha = DORSIFLEXION
%   torque del exo positivo = asistencia de PLANTARFLEXION
%
% Valores geometricos leidos de Falisse_et_al_2022_exo.osim (lado derecho):
%   - ankle_r: centro del tobillo en tibia_r = (0, -0.41569, 0)
%   - weld_exo_shank_r: origen exo_shank_r en tibia_r = (0.045, -0.375, 0.117)
%   - weld_exo_foot_r:  origen exo_foot_r  en calcn_r = (0.09, 0.08, 0.11)
%       -> en neutro queda en tibia_r = (0.0454, -0.3740, 0.1172): ambos cuerpos del
%          exo comparten origen (mismo sistema de coordenadas del CAD).
%   - eje ankle_angle_r = (-0.105, -0.174, 0.979): ~11.8 grados respecto al eje ML.
%
% OJO: que ambos STL compartan origen NO prueba que ese punto sea la bisagra del exo.
% Mide la bisagra en la STL (ver ver_geometria_stl.m) y actualiza P.d.
% Mientras tanto se usa el origen comun del CAD como estimacion.

%% Geometria (m)
A_tibia      = [0; -0.41569];          % centro del tobillo en tibia_r (x,y)
origen_exo   = [0.045; -0.375];        % origen comun exo_shank/exo_foot en tibia_r (x,y)

P.d  = origen_exo - A_tibia;           % [dx; dz] bisagra del exo respecto al tobillo
                                       % (estimacion: ~[0.045; 0.041] m) -> REEMPLAZAR con la medida de la STL
P.c  = [0; 0.30];                      % punto del cuff sobre la tibia [cx; Lc] -> MEDIR en la STL
                                       % (el COM del exo_shank esta ~0.28 m sobre el tobillo)

%% Rigidez y amortiguamiento de la interfaz  (PLACEHOLDERS: reemplazar con Serrancoli 2019 / literatura)
P.kn   = 20e3;     % N/m      normal (AP)
P.kt   = 10e3;     % N/m      tangencial (a lo largo del shank, shear/migracion)
P.kphi = 5;        % N*m/rad  rotacional del cuff
P.bn   = 0;        % N*s/m    (0 = cuasiestatico, sin amortiguamiento)
P.bt   = 0;        % N*s/m
P.bphi = 0;        % N*m*s/rad

%% Actuacion
P.modo     = 'torque';   % 'torque' : tau(t) prescrito (control de torque ideal)
                         % 'resorte': tau = k_exo*(angulo_exo - theta_enganche) si > 0 (exo pasivo tipo Collins 2015)
P.k_exo    = 150;        % N*m/rad  rigidez del resorte del exo (modo 'resorte')
P.theta_on = 0;          % rad      angulo del exo (dorsiflexion) a partir del cual engancha (modo 'resorte')
P.eps_suave = 0;         % rad      >0: enganche suave (softplus) en vez de max(.,0); p.ej. deg2rad(1)

%% Otros
P.masa_sujeto = 62;      % kg (solo para escalar el perfil de torque de demostracion)
P.tilt_eje_tobillo = acosd(0.97912632);  % grados entre eje del tobillo del modelo y el eje ML del exo
end

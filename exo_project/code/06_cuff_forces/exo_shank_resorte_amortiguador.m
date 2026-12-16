%% exo_shank_resorte_amortiguador.m - Torque transmitted by a spring-damper with the leg moving (frequency response).
% Verifica si el movimiento del shank (senoidal 0-30 deg, T = 1 s) y un
% armonico agregado afectan el torque que el exo transmite, usando UNA
% interfaz resorte-amortiguador rotacional (un K y un B).
%
%   tau_ideal(t) --> [ J_exo , th1 ] ---K , B--- [ shank , th2(t) impuesto ]
%
%   J_exo*th1'' = tau_ideal - K*(th1-th2) - B*(th1'-th2')
%   tau_trans   = K*(th1-th2) + B*(th1'-th2')
%
% Casos comparados:
%   1) shank quieto          th2 = 0
%   2) shank senoidal        th2 entre 0 y 30 deg, 1 Hz
%   3) senoidal + armonico   n = 2, 3, 5  (re-escalado a 0-30 deg)
%
% Masa del exo: entra (J_exo). Masa del shank: no entra, th2 esta impuesto.

clear; close all; clc;

%% ======================= CONFIGURACION =================================

cfg.zhang_path = 'C:\Users\rickh\Downloads\aal5054_zhang_sm_data_s2';
cfg.model_path = fullfile('C:\PredSim','exo_project','Subjects', ...
    'Falisse_et_al_2022_exo','Falisse_et_al_2022_exo.osim');

% Perfil de Zhang
cfg.Mp = 0.55; cfg.peak_time = 49.5; cfg.rise_time = 29.5; cfg.fall_time = 9.1;

% Interfaz (un solo par K-B)
K = 150;     % Nm/rad
B = 1;       % Nm s/rad

% Exo
m_exo = 1.0;              % kg
r_exo = 0.10;             % m, CM del exo al eje del tobillo
J_exo = m_exo*r_exo^2;    % kg m^2

% Tiempo
T        = 1.0;     % s, periodo de zancada y del shank
n_cycles = 5;       % se analiza el ultimo ciclo
N        = 1000;    % muestras por ciclo

% Shank
th_min = 0; th_max = 30;   % deg
r_h    = 0.3;              % amplitud armonico / fundamental
n_list = [2 3 5];          % armonicos a probar

% Carpeta de salida para las graficas (junto al script, o en pwd si se
% ejecuta por secciones)
script_dir = fileparts(mfilename('fullpath'));
if isempty(script_dir), script_dir = pwd; end
cfg.plot_dir = fullfile(script_dir,'plots');
if ~isfolder(cfg.plot_dir), mkdir(cfg.plot_dir); end
cfg.png_dpi  = 300;

%% ======================= TORQUE IDEAL ===================================

addpath(cfg.zhang_path); rehash;
assert(~isempty(which('desired_torque_generator')),'Falta desired_torque_generator.m');

if isfile(cfg.model_path)
    import org.opensim.modeling.*
    model = Model(cfg.model_path); model.initSystem();
    mass_human = 0;
    for i = 0:model.getBodySet().getSize()-1
        mass_human = mass_human + model.getBodySet().get(i).get_mass();
    end
else
    mass_human = 62;  warning('Modelo no encontrado, se usa 62 kg');
end
HLCParams = [cfg.Mp*mass_human cfg.peak_time cfg.rise_time cfg.fall_time];

Ng = 2000; pg = (0:Ng-1)'/Ng; Tg = zeros(Ng,1);
for i = 1:Ng, Tg(i) = desired_torque_generator(pg(i),1,HLCParams); end
tauI     = griddedInterpolant([pg;1],[Tg;Tg(1)],'linear');
tau_of_t = @(t) tauI(mod(t/T,1));

fprintf('K = %g Nm/rad, B = %g Nm s/rad, J_exo = %.3f kg m^2\n',K,B,J_exo);
fprintf('f_n = %.1f Hz, zeta = %.2f\n\n',sqrt(K/J_exo)/(2*pi),B/(2*sqrt(K*J_exo)));

%% ======================= CASOS ==========================================

cases = struct('name',{},'kin',{});
cases(1).name = 'Shank quieto';           cases(1).kin = make_kin(0,0,0,0,T,false);
cases(2).name = 'Senoidal 1 Hz';          cases(2).kin = make_kin(th_min,th_max,0,0,T,true);
for n = n_list
    cases(end+1).name = sprintf('Senoidal + armonico n=%d (%g Hz)',n,n/T); %#ok<SAGROW>
    cases(end).kin    = make_kin(th_min,th_max,n,r_h,T,true);
end

nc  = numel(cases);
res = cell(nc,1);
tab = zeros(nc,4);

for c = 1:nc
    res{c} = simulate(K,B,J_exo,T,n_cycles,N,cases(c).kin,tau_of_t);
    Ti = res{c}.tau_ideal(1:end-1);
    To = res{c}.tau_trans(1:end-1);
    T0 = res{1}.tau_trans(1:end-1);              % referencia: shank quieto
    tab(c,:) = [sqrt(mean((To-Ti).^2)), max(To), ...
                max(abs(To-T0)), sqrt(mean((To-T0).^2))];
end

R = array2table(tab,'RowNames',{cases.name}, 'VariableNames', ...
    {'RMSE_vs_ideal','Pico_Nm','MaxDif_vs_quieto','RMSE_vs_quieto'});
disp(R);

%% ======================= GRAFICAS =======================================

leg = {cases.name};
ph  = res{1}.phase*100;

fig1 = figure('Position',[60 60 950 900]);

subplot(3,1,1); hold on;
for c = 1:nc, plot(ph,res{c}.th2*180/pi,'LineWidth',1.3); end
ylabel('\theta_2 shank (deg)'); grid on; legend(leg,'Location','best');
title('Movimiento impuesto del shank');

subplot(3,1,2); hold on;
plot(ph,res{1}.tau_ideal,'k--','LineWidth',1.3);
for c = 1:nc, plot(ph,res{c}.tau_trans,'LineWidth',1.3); end
ylabel('Torque (Nm)'); grid on; legend(['Ideal (Zhang)',leg],'Location','best');
title('Torque transmitido al shank');

subplot(3,1,3); hold on;
for c = 2:nc, plot(ph,res{c}.tau_trans-res{1}.tau_trans,'LineWidth',1.3); end
xlabel('% ciclo'); ylabel('\Delta\tau (Nm)'); grid on;
legend(leg(2:end),'Location','best');
title('Efecto del movimiento: \tau_{trans}(caso) - \tau_{trans}(shank quieto)');

sgtitle(sprintf('K = %g Nm/rad, B = %g Nm s/rad, J_{exo} = %.3f kg m^2',K,B,J_exo));
save_png(fig1, fullfile(cfg.plot_dir, ...
    sprintf('torque_transmitido_K%g_B%g.png',K,B)), cfg.png_dpi);

% Respuesta en frecuencia de theta2 -> tau_trans  (|H| crece ~ f^2)
f  = logspace(-1,2,500); s = 1i*2*pi*f;
H  = -J_exo*s.^2.*(B*s+K)./(J_exo*s.^2 + B*s + K);
fig2 = figure('Position',[100 100 800 400]);
loglog(f,abs(H)*pi/180,'LineWidth',1.4); grid on; hold on;
xline(1/T,'k:','f_0');
for n = n_list, xline(n/T,'r:',sprintf('n=%d',n)); end
xlabel('Frecuencia (Hz)'); ylabel('|\tau_{trans}/\theta_2| (Nm/deg)');
title('Cuanto torque produce el movimiento del shank segun su frecuencia');
save_png(fig2, fullfile(cfg.plot_dir, ...
    sprintf('respuesta_frecuencia_K%g_B%g.png',K,B)), cfg.png_dpi);

fprintf('Graficas guardadas en: %s\n', cfg.plot_dir);

%% ======================= FUNCIONES LOCALES ==============================

function kin = make_kin(th_min,th_max,n,r,T,moving)
kin.moving = moving; kin.w = 2*pi/T; kin.n = n; kin.r = r; kin.th_min = th_min;
if moving
    s = raw_s(linspace(0,T,20000),kin);
    kin.s_min = min(s);
    kin.a = (th_max-th_min)/(max(s)-min(s));    % deg por unidad
end
end

function s = raw_s(t,kin)
s = -cos(kin.w*t);
if kin.n > 0, s = s - kin.r*cos(kin.n*kin.w*t); end
end

function [th,dth] = shank_kin(t,kin)
if ~kin.moving, th = 0*t; dth = 0*t; return; end
w  = kin.w;
ds = w*sin(w*t);
if kin.n > 0, ds = ds + kin.r*kin.n*w*sin(kin.n*w*t); end
th  = pi/180*(kin.th_min + kin.a*(raw_s(t,kin)-kin.s_min));
dth = pi/180*kin.a*ds;
end

function res = simulate(K,B,J,T,n_cycles,N,kin,tau_of_t)
rhs = @(t,x) [x(2); (tau_of_t(t) - spring(t,x,K,B,kin))/J];
[th0,dth0] = shank_kin(0,kin);
x0 = [th0 + tau_of_t(0)/K; dth0];
tspan = linspace(0,n_cycles*T,n_cycles*N+1);
opts  = odeset('RelTol',1e-7,'AbsTol',1e-9,'MaxStep',T/1000);
[t,X] = ode15s(rhs,tspan,x0,opts);
idx = t >= (n_cycles-1)*T - 1e-12;  t = t(idx);  X = X(idx,:);
[th2,dth2] = shank_kin(t,kin);
res.phase     = (t-t(1))/T;
res.th1       = X(:,1);
res.th2       = th2;
res.tau_ideal = tau_of_t(t);
res.tau_trans = K*(X(:,1)-th2) + B*(X(:,2)-dth2);
end

function save_png(fig,fname,dpi)
% exportgraphics (R2020a+) recorta bordes; si no existe, usa print
if exist('exportgraphics','file') == 2
    exportgraphics(fig,fname,'Resolution',dpi);
else
    set(fig,'PaperPositionMode','auto');
    print(fig,fname,'-dpng',sprintf('-r%d',dpi));
end
end

function tc = spring(t,x,K,B,kin)
[th2,dth2] = shank_kin(t,kin);
tc = K*(x(1)-th2) + B*(x(2)-dth2);
end
%% analisis_reunion.m - Meeting analysis: Gil parameters, quasi-static validity, dx sweep.
% Usa la cinematica y el torque de baselines\with_exo_on (_v1) y el modelo interfaz_exo_2d.
% Figuras en escala de grises: results_by_week\week_10_interface_2D\figuras\reunion_*.png ; numeros en reunion_numeros.txt
%   R1  Parametros de Gil (Serrancoli 2019) bajo distintas interpretaciones de unidades: deformacion del tejido
%   R2  Validez de "exo sin masa": frecuencia natural del exo_shank sobre el cuff vs contenido de la marcha
%   R3  Sensibilidad (tornado): que parametro mueve que salida
%   R4  Barrido de dx: error de transmision y trabajo entregado (cuanto dx haria falta para notar algo)
%   R5  Fuerzas y deformaciones a lo largo de la marcha: nominal vs Gil
%   R6  Chequeo del modelo .osim con 3 DOF de interfaz (carga en OpenSim)
clear; close all;
raiz = 'C:\PredSim\exo_project';
addpath(fullfile(raiz,'code','07_interface_2D'));
out = fullfile(raiz,'results_by_week','week_10_interface_2D','figuras');
fid = fopen(fullfile(out,'reunion_numeros.txt'),'w');
logf = @(varargin) [fprintf(varargin{:}); fprintf(fid, varargin{:})];
set(groot,'defaultAxesFontName','Times New Roman','defaultTextFontName','Times New Roman', ...
    'defaultAxesFontSize',12,'defaultLineLineWidth',1.8,'defaultAxesColorOrder',[0 0 0; .45 .45 .45; .7 .7 .7]);
try, set(groot,'defaultFigureTheme','light'); catch, end
k0 = [0 0 0]; g1 = [.45 .45 .45]; g2 = [.72 .72 .72];

%% datos de la marcha (with_exo_on v1, pierna derecha, orden GC)
L = load(fullfile(raiz,'PredSimResults','test_sebastian_k','baselines','with_exo_on','Falisse_et_al_2022_exo_v1.mat'),'R');
R = L.R; ia = strcmp(R.colheaders.coordinates,'ankle_angle_r');
T  = R.time.mesh_GC(end) - R.time.mesh_GC(1);  N = size(R.kinematics.Qs,1);
t  = (0:N)'*T/N;
th = deg2rad([R.kinematics.Qs(:,ia); R.kinematics.Qs(1,ia)]);
ta = -[R.orthosis.combined.T_coord(:,ia); R.orthosis.combined.T_coord(1,ia)];
pc = 100*t/T;

P0 = params_interfaz();
P0.c = [0;0.30]; P0.kn = 20e3; P0.kt = 10e3; P0.kphi = 5; P0.bn = 0; P0.bt = 0; P0.bphi = 0; P0.modo = 'torque'; P0.d = [0;0];
sim = @(P) interfaz_exo_2d(t, th, ta, P);

%% exo_shank: masa e inercia alrededor de la bisagra (de Falisse_et_al_2022_exo.osim)
m_exo = 2.6874;  com = [0.0848 0.2377];  Izz = 0.0132;    % kg, m (frame exo_shank), kg m^2
I_O = Izz + m_exo*sum(com.^2);
logf('exo_shank: m = %.2f kg, COM a %.3f m de la bisagra, I_O = %.3f kg m^2\n', m_exo, norm(com), I_O);

%% R1  Parametros de Gil
% Tabla de Gil (Serrancoli et al. 2019, sit-to-stand, exo de 3 articulaciones), shank:
%   loc_x 3.85, loc_y 1.25, Kr_z -9.68, Kt_x -0.58, Kt_y -29.78   (unidades NO indicadas en el paper)
% Frame del segmento humano en OpenSim: x anterior (NORMAL a la pierna), y a lo largo (TANGENCIAL).
% Signo negativo = fuerza restauradora (F = K*delta con K < 0).
gil.kn = 0.58; gil.kt = 29.78; gil.kphi = 9.68;
interp = {'N/m (tal cual)', 1; 'N/cm (x100)', 100; 'N/mm = kN/m (x1000)', 1000};
logf('\n[R1] Parametros de Gil, shank, bajo distintas unidades (Kr_z en N*m/rad):\n');
logf('%-24s %10s %10s %12s %12s %10s %10s\n','interpretacion','kn[N/m]','kt[N/m]','u_n pico[mm]','u_t pico[mm]','Fn pico[N]','Ft pico[N]');
R1 = struct('nombre',{},'S',{});
for i = 1:size(interp,1)
    P = P0; P.kn = gil.kn*interp{i,2}; P.kt = gil.kt*interp{i,2}; P.kphi = gil.kphi;
    try
        S = sim(P);
        logf('%-24s %10.0f %10.0f %12.1f %12.1f %10.1f %10.1f\n', interp{i,1}, P.kn, P.kt, 1e3*max(abs(S.Delta(:,1))), 1e3*max(abs(S.Delta(:,2))), max(abs(S.F_normal)), max(abs(S.F_shear)));
        R1(end+1) = struct('nombre', interp{i,1}, 'S', S); %#ok<SAGROW>
    catch e
        logf('%-24s sin solucion (%s)\n', interp{i,1}, e.message);
    end
end
S_nom = sim(P0);
logf('%-24s %10.0f %10.0f %12.1f %12.1f %10.1f %10.1f\n', 'nominal (placeholder)', P0.kn, P0.kt, 1e3*max(abs(S_nom.Delta(:,1))), 1e3*max(abs(S_nom.Delta(:,2))), max(abs(S_nom.F_normal)), max(abs(S_nom.F_shear)));

% deformacion normal pico vs kn (alineado: Fn ~ tau/Lc, independiente de k)
kgrid = logspace(2.3, 5.3, 25);  un = nan(size(kgrid)); ph = un;
for i = 1:numel(kgrid)
    P = P0; P.kn = kgrid(i); P.kt = kgrid(i)/2;
    try, S = sim(P); un(i) = 1e3*max(abs(S.Delta(:,1))); ph(i) = rad2deg(max(abs(S.phi))); catch, end
end
f = figure('Position',[50 50 900 460],'Color','w','Theme','light'); hold on; grid on; box on;
patch([1e2 3e5 3e5 1e2],[2 2 20 20],[.9 .9 .9],'EdgeColor','none');
loglog(kgrid, un, '-', 'Color', k0); text(2.5e2, 60, 'curva: k_t = k_n/2', 'FontSize', 10, 'Color', g1);  set(gca,'XScale','log','YScale','log');
cand = {P0.kn, 'nominal (20 / 10 kN/m)', P0.kt; gil.kn*1000, 'Gil en kN/m (k_x = normal)', gil.kt*1000; gil.kt*1000, 'Gil en kN/m (si y fuera la normal)', gil.kn*1000};
mk = {'o','s','^'};
for i = 1:size(cand,1)
    P = P0; P.kn = cand{i,1}; P.kt = cand{i,3}; P.kphi = P0.kphi; if i > 1, P.kphi = gil.kphi; end
    S = sim(P); y = 1e3*max(abs(S.Delta(:,1)));
    plot(cand{i,1}, y, mk{i}, 'MarkerSize', 10, 'MarkerFaceColor', 'w', 'MarkerEdgeColor', k0, 'LineWidth', 1.5);
    text(cand{i,1}*1.15, y*1.25, sprintf('%s: %.0f mm', cand{i,2}, y), 'FontSize', 11);
end
xlabel('Rigidez normal del cuff k_n [N/m]'); ylabel('Compresion pico del tejido u_n [mm]');
title('Compresion del tejido al pico de asistencia (F_n \approx \tau/L_c \approx 120 N)');
text(130, 14, 'rango 2-20 mm (referencia a confirmar)', 'FontSize', 10, 'Color', g1);
xlim([2e2 2e5]); ylim([0.3 1000]);
print(f, fullfile(out,'reunion_R1_gil_deformacion.png'), '-dpng', '-r150');

%% R2  Validez cuasiestatica: frecuencia natural del exo_shank sobre el cuff
Lc_ef = P0.c(2);    % brazo del cuff respecto a la bisagra (~Lc)
kgrid2 = logspace(2, 5.5, 200);
fn = sqrt((kgrid2*Lc_ef^2 + P0.kphi)/I_O)/(2*pi);
% contenido frecuencial del torque y del angulo (99 % de la energia)
X = abs(fft(ta(1:end-1))).^2; X = X(2:floor(N/2)); fh = (1:numel(X))/T;
f99_tau = fh(find(cumsum(X)/sum(X) >= 0.99, 1));
Y = abs(fft(th(1:end-1) - mean(th))).^2; Y = Y(2:floor(N/2));
f99_th = fh(find(cumsum(Y)/sum(Y) >= 0.99, 1));
logf('\n[R2] 99%% de la energia: tau hasta %.1f Hz, theta hasta %.1f Hz\n', f99_tau, f99_th);
fq = @(k) sqrt((k*Lc_ef^2 + P0.kphi)/I_O)/(2*pi);
logf('     f_natural (rotacion del exo_shank sobre el cuff): nominal %.1f Hz | Gil kN/m %.1f Hz | Gil N/cm %.1f Hz\n', fq(P0.kn), fq(gil.kn*1000), fq(gil.kn*100));
k_lim = (I_O*(2*pi*3*f99_tau)^2 - P0.kphi)/Lc_ef^2;
logf('     cuasiestatico razonable si f_n > 3 x %.1f Hz  ->  k_n > %.0f N/m\n', f99_tau, k_lim);
f = figure('Position',[50 50 900 460],'Color','w','Theme','light'); hold on; grid on; box on;
patch([1e2 4e5 4e5 1e2],[0 0 f99_tau f99_tau],[.85 .85 .85],'EdgeColor','none');
patch([1e2 4e5 4e5 1e2],[f99_tau f99_tau 3*f99_tau 3*f99_tau],[.94 .94 .94],'EdgeColor','none');
plot(kgrid2, fn, '-', 'Color', k0); set(gca,'XScale','log');
for i = 1:size(cand,1)
    plot(cand{i,1}, fq(cand{i,1}), mk{i}, 'MarkerSize', 10, 'MarkerFaceColor', 'w', 'MarkerEdgeColor', k0, 'LineWidth', 1.5);
    text(cand{i,1}*1.15, fq(cand{i,1}) + 2.2*(i==2) - 1.2*(i~=2), cand{i,2}, 'FontSize', 11);
end
text(2.5e3, f99_tau/2, sprintf('contenido de la marcha (99%% de \\tau: < %.0f Hz)', f99_tau), 'FontSize', 11);
text(120, 2*f99_tau, 'zona dudosa (< 3x)', 'FontSize', 11, 'Color', g1);
text(1.2e4, 35, {'arriba: exo sin masa es valido', 'abajo: la masa del exo importa (dinamica)'}, 'FontSize', 11);
xlabel('Rigidez normal del cuff k_n [N/m]'); ylabel('Frecuencia natural [Hz]');
title(sprintf('Exo_{shank} (%.1f kg, I_O = %.2f kg m^2) sobre el cuff: ¿vale el modelo cuasiestatico?', m_exo, I_O));
xlim([1e2 3e5]); ylim([0 45]);
print(f, fullfile(out,'reunion_R2_validez_cuasiestatico.png'), '-dpng', '-r150');

%% R3  Sensibilidad (tornado) alrededor del caso de la corrida (dx = 2 cm, k nominal)
Pb = P0; Pb.d = [0.02; 0];
met = @(S) [max(abs(S.F_shear)), max(abs(S.tau - S.M_ef)), 100*(S.W_humano_pos/S.W_motor_pos - 1)];
Sb = sim(Pb); mb = met(Sb);
var = {'k_n',   @(P,s) setfield(P,'kn',P.kn*s),        [0.5 1.5]; ...
       'k_t',   @(P,s) setfield(P,'kt',P.kt*s),        [0.5 1.5]; ...
       'k_\phi',@(P,s) setfield(P,'kphi',P.kphi*s),   [0.5 1.5]; ...
       'L_c',   @(P,s) setfield(P,'c',[0, P.c(2)*s]'), [0.5 1.5]; ...
       'd_x',   @(P,s) setfield(P,'d',[P.d(1)*s, 0]'), [0.5 1.5]; ...
       'd_z (0 -> \pm2 cm)', @(P,s) setfield(P,'d',[P.d(1), s]'), [-0.02 0.02]};
nv = size(var,1); D = zeros(nv,2,3);
for i = 1:nv
    for j = 1:2
        S = sim(var{i,2}(Pb, var{i,3}(j)));  D(i,j,:) = met(S) - mb;
    end
end
titulos = {'Shear pico [N]', 'Error |\tau - M_{ef}| pico [N\cdot m]', 'Trabajo entregado vs motor [%]'};
f = figure('Position',[50 50 1500 430],'Color','w','Theme','light');
for q = 1:3
    subplot(1,3,q); hold on; grid on; box on;
    [~, o] = sort(max(abs(D(:,:,q)),[],2));
    for r = 1:nv
        i = o(r);
        barh(r, D(i,1,q), 0.6, 'FaceColor', g2, 'EdgeColor', k0);
        barh(r, D(i,2,q), 0.6, 'FaceColor', g1, 'EdgeColor', k0);
    end
    set(gca,'YTick',1:nv,'YTickLabel',var(o,1)); xline(0,'k-');
    xlabel(sprintf('cambio respecto al caso base (base = %.2f)', mb(q))); title(titulos{q});
    if q == 1, legend({'-50 % (d_z = -2 cm)','+50 % (d_z = +2 cm)'},'Location','southeast'); end
end
sgtitle('Sensibilidad alrededor del caso simulado (d_x = 2 cm, k nominal, L_c = 30 cm)','FontName','Times New Roman','FontSize',14);
print(f, fullfile(out,'reunion_R3_sensibilidad.png'), '-dpng', '-r150');
logf('\n[R3] base dx=2cm: shear pico %.1f N, error pico %.2f N*m, trabajo entregado vs motor %+.2f %%\n', mb);

%% R4  Barrido de dx: ¿cuanta desalineacion haria falta para que cambie la asistencia?
dxs = 0:0.005:0.05;  E = zeros(numel(dxs),4);
for i = 1:numel(dxs)
    P = P0; P.d = [dxs(i); 0]; S = sim(P);
    E(i,:) = [max(abs(S.tau - S.M_ef)), 100*max(abs(S.tau - S.M_ef))/max(S.tau), 100*(S.W_humano_pos/S.W_motor_pos - 1), max(abs(S.F_shear))];
end
f = figure('Position',[50 50 1200 440],'Color','w','Theme','light');
subplot(1,2,1); hold on; grid on; box on;
yyaxis left;  plot(100*dxs, E(:,2), '-o', 'Color', k0, 'MarkerFaceColor','w'); ylabel('Error pico |\tau - M_{ef}| [% del pico de \tau]');
yyaxis right; plot(100*dxs, E(:,3), '--s', 'Color', g1, 'MarkerFaceColor','w'); ylabel('Trabajo + entregado vs motor [%]');
ax = gca; ax.YAxis(1).Color = k0; ax.YAxis(2).Color = g1;
xline(2,'k:'); text(2.1, max(E(:,2))*0.9, 'corrida PredSim', 'FontSize', 10);
xlabel('d_x [cm]'); title('Lo que cambia en la ASISTENCIA (lo que PredSim ve)');
subplot(1,2,2); hold on; grid on; box on;
plot(100*dxs, E(:,4), '-o', 'Color', k0, 'MarkerFaceColor','w');
xline(2,'k:'); xlabel('d_x [cm]'); ylabel('Shear pico sobre la tibia [N]');
title('Lo que cambia en el CUFF (lo que PredSim no ve)');
print(f, fullfile(out,'reunion_R4_barrido_dx.png'), '-dpng', '-r150');
logf('\n[R4] dx = 5 cm: error pico %.1f%% del pico, trabajo %+.1f%%, shear %.0f N\n', E(end,2), E(end,3), E(end,4));

%% R5  Fuerzas y deformaciones a lo largo de la marcha: nominal vs Gil (kN/m), alineado y dx = 2 cm
Pg = P0; Pg.kn = gil.kn*1000; Pg.kt = gil.kt*1000; Pg.kphi = gil.kphi;
casos = {P0, 'nominal (20/10 kN/m)', '-', k0; Pg, 'Gil (0.58/29.8 kN/m)', '--', g1};
f = figure('Position',[50 50 1300 620],'Color','w','Theme','light');
lbl = {'F_n sobre la tibia [N]','F_t sobre la tibia [N]','u_n compresion [mm]','u_t deslizamiento [mm]'};
leg = {};
for c = 1:2
    for dxv = [0 0.02]
        P = casos{c,1}; P.d = [dxv; 0]; S = sim(P);
        Y = {S.F_normal, S.F_shear, 1e3*S.Delta(:,1), 1e3*S.Delta(:,2)};
        lw = 1.2 + 1.2*(dxv > 0);
        for q = 1:4
            subplot(2,2,q); hold on; grid on; box on;
            plot(pc, Y{q}, casos{c,3}, 'Color', casos{c,4}, 'LineWidth', lw);
        end
        leg{end+1} = sprintf('%s, d_x = %g cm', casos{c,2}, 100*dxv); %#ok<SAGROW>
    end
end
for q = 1:4, subplot(2,2,q); ylabel(lbl{q}); if q > 2, xlabel('% ciclo de marcha'); end, end
subplot(2,2,3); legend(leg,'Location','southeast','FontSize',9);
sgtitle('Cuff a lo largo de la marcha: misma fuerza normal, deformaciones muy distintas segun k','FontName','Times New Roman','FontSize',14);
print(f, fullfile(out,'reunion_R5_fuerzas_nominal_vs_gil.png'), '-dpng', '-r150');

%% R6  Chequeo del modelo .osim con 3 DOF de interfaz
logf('\n[R6] Modelo con DOF de interfaz:\n');
try
    import org.opensim.modeling.*
    mod = Model(fullfile(raiz,'code','07_interface_2D','modelo_osim','Falisse_et_al_2022_exo_interface.osim'));
    st = mod.initSystem();
    cs = mod.getCoordinateSet(); nm = {};
    for i = 0:cs.getSize()-1, n = char(cs.get(i).getName()); if startsWith(n,'exo_'), nm{end+1} = n; end, end %#ok<SAGROW>
    logf('     carga e initSystem OK: %d coordenadas, %d cuerpos; DOF de interfaz: %s\n', cs.getSize(), mod.getBodySet().getSize(), strjoin(nm, ', '));
catch e
    logf('     FALLA al cargar: %s\n', e.message);
end
fclose(fid);
fprintf('Listo.\n');

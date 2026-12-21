%% figuras_comparativas.m - Figures and table: no exo / exo off / ideal exo / exo with interface.
% PNG 150 dpi en results_by_week\week_10_interface_2D\figuras\ y tabla en tabla_comparativa.txt / .csv
% Lado derecho, % del ciclo de marcha desde el contacto inicial derecho.
clear; close all;
raiz = 'C:\PredSim\exo_project';
addpath(fullfile(raiz,'code','07_interface_2D'));
out  = fullfile(raiz,'results_by_week','week_10_interface_2D','figuras');
base = fullfile(raiz,'PredSimResults','test_sebastian_k','baselines');
intf = fullfile(raiz,'PredSimResults','interfaz_fuerzas');
m_hum = 62;   % kg, masa del humano (el modelo con exo reporta 67.99 kg porque incluye el exo)

C = struct('nombre',{},'archivo',{},'perfil',{},'color',{},'estilo',{});
C(end+1) = struct('nombre','Sin exo',              'archivo',fullfile(base,'without_exo','Falisse_et_al_2022_v1.mat'),     'perfil','', 'color',[0.45 0.45 0.45],'estilo','-');
C(end+1) = struct('nombre','Exo off (solo masa)',  'archivo',fullfile(base,'with_exo_off','Falisse_et_al_2022_exo_v1.mat'),'perfil','', 'color',[0.10 0.10 0.10],'estilo','--');
C(end+1) = struct('nombre','Exo on ideal',         'archivo',fullfile(base,'with_exo_on','Falisse_et_al_2022_exo_v1.mat'), 'perfil','', 'color',[0.00 0.45 0.74],'estilo','-');
C(end+1) = struct('nombre','Exo on interfaz dx = 0',   'archivo',fullfile(intf,'dx0','Falisse_et_al_2022_exo_v1.mat'),  'perfil',fullfile(intf,'dx0','perfil_Mef.mat'),  'color',[0.47 0.67 0.19],'estilo','-.');
C(end+1) = struct('nombre','Exo on interfaz dx = 2 cm','archivo',fullfile(intf,'dx2cm','Falisse_et_al_2022_exo_v1.mat'),'perfil',fullfile(intf,'dx2cm','perfil_Mef.mat'),'color',[0.85 0.33 0.10],'estilo','-');
C = C(arrayfun(@(c) isfile(c.archivo), C));
nC = numel(C);

P = params_interfaz();
P.c = [0;0.30]; P.kn = 20e3; P.kt = 10e3; P.kphi = 5; P.bn = 0; P.bt = 0; P.bphi = 0; P.modo = 'torque';

for i = 1:nC
    L = load(C(i).archivo, 'R', 'stats');  R = L.R;
    ia = find(strcmp(R.colheaders.coordinates,'ankle_angle_r'));
    im = @(n) find(strcmp(R.colheaders.muscles, n));
    t  = R.time.mesh_GC(1:end-1)'; t = t - t(1);  T = R.time.mesh_GC(end) - R.time.mesh_GC(1);
    C(i).pc    = linspace(0,100,numel(t)+1)'; C(i).pc = C(i).pc(1:end-1);
    C(i).theta = R.kinematics.Qs(:,ia);                         % deg, dorsiflexion +
    om = deg2rad(R.kinematics.Qdots(:,ia));                     % rad/s
    if isfield(R,'orthosis')
        C(i).Mbio = -R.orthosis.combined.T_bio(:,ia);           % plantarflexion +
        C(i).Mexo = -R.orthosis.combined.T_coord(:,ia);
        if max(abs(C(i).Mexo)) < 0.5, C(i).Mexo = zeros(size(om)); end   % exo off: ruido numerico
    else
        C(i).Mbio = -R.kinetics.T_ID(:,ia);  C(i).Mexo = zeros(size(om));
    end
    C(i).a_sol = R.muscles.a(:,im('soleus_r'));
    C(i).a_gm  = R.muscles.a(:,im('med_gas_r'));
    C(i).a_gl  = R.muscles.a(:,im('lat_gas_r'));
    C(i).Pmet  = mean(R.metabolics.Bhargava2004.Edot_incl_basal)/m_hum;   % W/kg (humano)
    C(i).COT   = R.metabolics.Bhargava2004.COT;
    C(i).hs = R.ground_reaction.idx_GC(1); C(i).status = L.stats.return_status; C(i).iter = L.stats.iter_count;
    Pexo = C(i).Mexo .* (-om);                                  % potencia del exo al tobillo (W)
    C(i).Wpos = trapz([t; T], [max(Pexo,0); max(Pexo(1),0)]);   % J por zancada, pierna derecha
    C(i).Fn = []; C(i).Ft = []; C(i).Fn_post = []; C(i).Ft_post = []; C(i).tau_ideal = [];
    if ~isempty(C(i).perfil)
        Pf = load(C(i).perfil);
        % fuerzas en el cuff (en un sentido: calculadas con theta de with_exo_on), en orden GC de ESTE resultado
        idx = R.ground_reaction.idx_GC(:);
        C(i).Fn = Pf.F_n_c(idx)'; C(i).Ft = Pf.F_t_c(idx)'; C(i).tau_ideal = Pf.tau_c(idx)';
        % chequeo a posteriori: mismas fuerzas con la cinematica NUEVA de esta corrida
        Pi = P; Pi.d = Pf.P.d;
        Sp = interfaz_exo_2d([t; T], deg2rad([C(i).theta; C(i).theta(1)]), [C(i).tau_ideal; C(i).tau_ideal(1)], Pi);
        C(i).Fn_post = Sp.F_normal(1:end-1); C(i).Ft_post = Sp.F_shear(1:end-1);
        C(i).Mef_post = Sp.M_ef(1:end-1);
    elseif any(C(i).Mexo)
        % ideal: fuerzas que tendria el cuff alineado (d = 0) con el mismo tau
        Pi = P; Pi.d = [0;0];
        Sp = interfaz_exo_2d([t; T], deg2rad([C(i).theta; C(i).theta(1)]), [C(i).Mexo; C(i).Mexo(1)], Pi);
        C(i).Fn = Sp.F_normal(1:end-1); C(i).Ft = Sp.F_shear(1:end-1);
    end
end
nombres = {C.nombre};
set(groot,'defaultAxesFontSize',11,'defaultLineLineWidth',1.8);

%% 1) costo metabolico
f = figure('Position',[50 50 760 440],'Color','w');
b = bar(1:nC, [C.Pmet], 0.6, 'FaceColor','flat');
for i = 1:nC, b.CData(i,:) = C(i).color; end
for i = 1:nC, text(i, C(i).Pmet + 0.05, sprintf('%.2f', C(i).Pmet), 'HorizontalAlignment','center','FontWeight','bold'); end
set(gca,'XTick',1:nC,'XTickLabel',nombres,'XTickLabelRotation',15); grid on;
ylabel('Potencia metabolica [W/kg]  (masa humana 62 kg)');
ylim([0 1.15*max([C.Pmet])]);
title('Costo metabolico (Bhargava 2004, incl. basal), 1.25 m/s');
print(f, fullfile(out,'comp_1_costo_metabolico.png'), '-dpng', '-r150');

%% 2) angulo y momento del tobillo
f = figure('Position',[50 50 1200 440],'Color','w');
subplot(1,2,1); hold on; grid on;
for i = 1:nC, plot(C(i).pc, C(i).theta, C(i).estilo, 'Color', C(i).color); end
xlabel('% ciclo de marcha'); ylabel('Angulo del tobillo [deg]  (dorsiflexion +)'); title('Angulo del tobillo (derecho)');
legend(nombres,'Location','southwest');
subplot(1,2,2); hold on; grid on;
for i = 1:nC, plot(C(i).pc, C(i).Mbio, C(i).estilo, 'Color', C(i).color); end
xlabel('% ciclo de marcha'); ylabel('Momento biologico [N*m]  (plantarflexion +)');
title('Momento del tobillo aportado por el humano (T_{ID} - exo)');
print(f, fullfile(out,'comp_2_tobillo_angulo_momento.png'), '-dpng', '-r150');

%% 3) tau ideal vs M_ef entregado
f = figure('Position',[50 50 1200 440],'Color','w');
subplot(1,2,1); hold on; grid on; leg = {};
for i = 1:nC
    if ~any(C(i).Mexo), continue; end
    plot(C(i).pc, C(i).Mexo, C(i).estilo, 'Color', C(i).color); leg{end+1} = [C(i).nombre ': aplicado']; %#ok<SAGROW>
end
xlabel('% ciclo de marcha'); ylabel('Momento del exo en el tobillo [N*m]  (plantarflexion +)');
title('\tau ideal (motor) vs M_{ef} entregado al tobillo'); legend(leg,'Location','northwest');
subplot(1,2,2); hold on; grid on; leg = {};
for i = 1:nC
    if isempty(C(i).tau_ideal), continue; end
    plot(C(i).pc, C(i).Mexo - C(i).tau_ideal, C(i).estilo, 'Color', C(i).color); leg{end+1} = C(i).nombre; %#ok<SAGROW>
end
yline(0,'k:');
xlabel('% ciclo de marcha'); ylabel('M_{ef} - \tau [N*m]'); title('Diferencia por la interfaz (desalineacion)');
if ~isempty(leg), legend(leg,'Location','best'); end
print(f, fullfile(out,'comp_3_tau_vs_Mef.png'), '-dpng', '-r150');

%% 4) activaciones
f = figure('Position',[50 50 1500 420],'Color','w');
mus = {'a_sol','a_gm','a_gl'}; tit = {'Soleo (soleus\_r)','Gastrocnemio medial (med\_gas\_r)','Gastrocnemio lateral (lat\_gas\_r)'};
for k = 1:3
    subplot(1,3,k); hold on; grid on;
    for i = 1:nC, plot(C(i).pc, C(i).(mus{k}), C(i).estilo, 'Color', C(i).color); end
    xlabel('% ciclo de marcha'); ylabel('Activacion [-]'); title(tit{k}); ylim([0 1]);
    if k == 1, legend(nombres,'Location','northwest'); end
end
print(f, fullfile(out,'comp_4_activaciones.png'), '-dpng', '-r150');

%% 5) fuerzas en el cuff
f = figure('Position',[50 50 1200 560],'Color','w');
lab = {'F_{normal} sobre la tibia [N]  (- = hacia posterior)','F_{shear} sobre la tibia [N]  (+ = hacia proximal)'};
fld = {'Fn','Ft'}; fpost = {'Fn_post','Ft_post'};
for k = 1:2
    subplot(1,2,k); hold on; grid on; leg = {};
    for i = 1:nC
        if isempty(C(i).(fld{k})), continue; end
        nm = C(i).nombre; if isempty(C(i).perfil), nm = [nm ' (cuff alineado, a posteriori)']; end
        plot(C(i).pc, C(i).(fld{k}), C(i).estilo, 'Color', C(i).color); leg{end+1} = nm; %#ok<SAGROW>
        if ~isempty(C(i).(fpost{k}))
            plot(C(i).pc, C(i).(fpost{k}), ':', 'Color', C(i).color, 'LineWidth', 1.2);
            leg{end+1} = [C(i).nombre ' (con cinematica nueva)']; %#ok<SAGROW>
        end
    end
    xlabel('% ciclo de marcha'); ylabel(lab{k});
    title(sprintf('Cuff L_c = 30 cm, k_n = 20 kN/m, k_t = 10 kN/m'));
    legend(leg,'Location','southoutside','FontSize',9);
end
print(f, fullfile(out,'comp_5_fuerzas_cuff.png'), '-dpng', '-r150');

%% tabla
fid = fopen(fullfile(out,'tabla_comparativa.txt'),'w');
fcsv = fopen(fullfile(out,'tabla_comparativa.csv'),'w');
hdr = sprintf('%-28s %10s %10s %14s %14s %12s %10s %10s %8s %18s', 'caso','P_met[W/kg]','COT[J/kg/m]','M_bio_pico[Nm]','M_exo_pico[Nm]','W+_exo[J]','Fn_pico[N]','Ft_pico[N]','HS_malla','IPOPT');
fprintf(fid,'%s\n',hdr); fprintf('%s\n',hdr);
fprintf(fcsv,'caso,P_met_W_kg,COT_J_kg_m,M_bio_pico_Nm,M_exo_pico_Nm,W_pos_exo_J,Fn_pico_N,Ft_pico_N,HS_malla,status,iter\n');
for i = 1:nC
    fn = NaN; ft = NaN;
    if ~isempty(C(i).Fn), fn = max(abs(C(i).Fn)); ft = max(abs(C(i).Ft)); end
    ln = sprintf('%-28s %10.3f %10.3f %14.1f %14.1f %12.2f %10.1f %10.1f %8d %18s', C(i).nombre, C(i).Pmet, C(i).COT, max(C(i).Mbio), max(C(i).Mexo), C(i).Wpos, fn, ft, C(i).hs, sprintf('%s/%d', C(i).status, C(i).iter));
    fprintf(fid,'%s\n',ln); fprintf('%s\n',ln);
    fprintf(fcsv,'%s,%.4f,%.4f,%.2f,%.2f,%.3f,%.2f,%.2f,%d,%s,%d\n', C(i).nombre, C(i).Pmet, C(i).COT, max(C(i).Mbio), max(C(i).Mexo), C(i).Wpos, fn, ft, C(i).hs, C(i).status, C(i).iter);
end
notas = { ...
 'Notas:', ...
 '- P_met = media de Edot_incl_basal / 62 kg (masa humana, igual para todos). COT = el de PredSim (masa del modelo).', ...
 '- M_bio = momento biologico de plantarflexion del tobillo derecho (T_ID - momento del exo).', ...
 '- W+_exo = trabajo positivo del exo entregado al tobillo derecho por zancada: int max(M_exo*(-omega),0) dt.', ...
 '- Fn/Ft: fuerzas sobre la tibia en el cuff. Interfaz: calculadas con la cinematica de with_exo_on (acoplamiento en un sentido).', ...
 '  Exo on ideal: fuerzas del cuff alineado (d = 0) calculadas a posteriori con su cinematica; el OCP no las ve.', ...
 '- HS_malla = idx_GC(1): punto de malla (de 100) donde cae el contacto inicial derecho. El perfil del exo se aplica por indice de', ...
 '  malla (como ankleExoZhang2017): si HS_malla cambia en k puntos, el torque queda desfasado k % del ciclo respecto al contacto.', ...
 '- K/B existentes (batch_KB) no se incluyen: usan un perfil filtrado con desfase de 22 % (no comparable con Zhang ideal).'};
fprintf(fid,'%s\n',notas{:}); fclose(fid); fclose(fcsv);
fprintf('Listo: %s\n', out);

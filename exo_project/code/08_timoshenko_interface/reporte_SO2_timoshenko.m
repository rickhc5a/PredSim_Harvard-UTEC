%% reporte_SO2_timoshenko.m - Figures of the Timoshenko vs SO2 report.
% Figuras del informe results_by_week\week_11_timoshenko\reporte_Timoshenko_vs_SO2.tex
%   Pag 1: COT y tobillo de los 5 casos (A-E)
%   Pag 2: cargas de la interfaz (casos D y E)
%   Pag 3: estado del tejido (giro relativo exo-pierna, compresion del tejido)
% Salida: exo_project\results_by_week\week_11_timoshenko\figuras_Timoshenko_vs_SO2.pdf

root = 'C:\PredSim\exo_project\PredSimResults';
bl   = fullfile(root,'test_sebastian_k','baselines');
files = {fullfile(bl,'without_exo','Falisse_et_al_2022_v1.mat');
         fullfile(bl,'with_exo_off','Falisse_et_al_2022_exo_v1.mat');
         fullfile(bl,'with_exo_on','Falisse_et_al_2022_exo_v1.mat');
         fullfile(root,'timoshenko_SO2','dx0_dy0','Falisse_et_al_2022_exo_v1.mat');
         fullfile(root,'timoshenko_SO2','dx20mm_dy10mm','Falisse_et_al_2022_exo_v1.mat')};
short = {'A: sin exo','B: exo pasivo','C: SO2 ideal','D: Timo alineado','E: Timo desalineado'};
leg   = {'A: sin exo (sin masa, sin torque)', ...
         'B: exo pasivo (masa del exo, sin torque)', ...
         'C: SO2 (masa + torque ideal, momento puro)', ...
         'D: Timoshenko alineado (masa + torque via tejido, dx=dy=0)', ...
         'E: Timoshenko desalineado (dx=20 mm, dy=10 mm)'};
col   = [0.55 0.55 0.55; 0.47 0.67 0.19; 0 0 0; 0 0.45 0.74; 0.85 0.33 0.1];
lsty  = {':','-.','-','-','-'};
pdf   = 'C:\PredSim\exo_project\results_by_week\week_11_timoshenko\figuras_Timoshenko_vs_SO2.pdf';
if ~exist(fileparts(pdf),'dir'), mkdir(fileparts(pdf)); end
if isfile(pdf), delete(pdf); end

n = numel(files); R = cell(n,1);
for i = 1:n, L = load(files{i},'R'); R{i} = L.R; end
gc  = (1:size(R{1}.kinematics.Qs,1))';
cot = cellfun(@(r) r.metabolics.Bhargava2004.COT(1), R);
qa  = @(r,s) r.kinematics.Qs(:, strcmp(r.colheaders.coordinates,['ankle_angle_' s]));
Ta  = @(r,s) r.kinetics.T_ID(:, strcmp(r.colheaders.coordinates,['ankle_angle_' s]));
% R.orthosis.separate: medio ciclo simulado con simetria (indices 49-98 = NaN);
% el hueco de un lado es el otro lado desplazado 50 %.
sep = @(i,s,f) fullcycle(R{i}.orthosis.separate{s}.(f)(:), R{i}.orthosis.separate{3-s}.(f)(:));
A4 = [0 0 21 29.7];
sides = {'r','l'}; lab = {'derecho','izquierdo'};

%% ---------- Pag 1: COT y tobillo, 5 casos ----------
f = figure('Units','centimeters','Position',A4,'Color','w','Visible','off');
tl = tiledlayout(f,3,2,'TileSpacing','compact','Padding','compact');
title(tl,'Costo metabolico y tobillo: 5 casos');
nexttile(tl,[1 2]);
b = bar(categorical(short,short), cot, 'FaceColor','flat'); b.CData = col;
ylim([min(cot)*0.95, max(cot)*1.03]); ylabel('COT [J/kg/m]'); grid on
text(1:n, cot, compose('%.3f\n(%+.1f%% vs C)', cot, 100*(cot/cot(3)-1)), ...
    'HorizontalAlignment','center','VerticalAlignment','bottom','FontSize',8);
for s = 1:2
    nexttile(tl); hold on
    for i = 1:n, plot(gc, qa(R{i},sides{s}), lsty{i}, 'Color',col(i,:),'LineWidth',1.2); end
    ylabel('angulo tobillo [deg]'); xlabel('% ciclo'); title(['Angulo tobillo ' lab{s}]); grid on
end
for s = 1:2
    nexttile(tl); hold on
    h = gobjects(n,1);
    for i = 1:n, h(i) = plot(gc, Ta(R{i},sides{s}), lsty{i}, 'Color',col(i,:),'LineWidth',1.2); end
    ylabel('momento articular (ID) [Nm]'); xlabel('% ciclo'); title(['Momento tobillo ' lab{s}]); grid on
end
lg = legend(h, leg, 'Orientation','vertical','FontSize',8); lg.Layout.Tile = 'south';
exportgraphics(f, pdf, 'ContentType','vector'); close(f);

%% ---------- Pag 2: interfaz (D y E) ----------
f = figure('Units','centimeters','Position',A4,'Color','w','Visible','off');
tl = tiledlayout(f,4,2,'TileSpacing','compact','Padding','compact');
title(tl,{'Cargas en la interfaz (solo casos Timoshenko D y E)', ...
          'En C (SO2) el torque llega como momento puro: no hay cuff ni tejido'});
for s = 1:2
    nexttile(tl); hold on
    h1 = plot(gc, sep(4,s,'tau_motor'), 'k--','LineWidth',1.2);
    h2 = plot(gc, sep(4,s,'tau_human_ST'), 'Color',col(4,:),'LineWidth',1.3);
    h3 = plot(gc, sep(5,s,'tau_human_ST'), 'Color',col(5,:),'LineWidth',1.3);
    ylabel('torque [Nm]'); title(['Torque motor vs recibido por la pierna (' lab{s} ')']); grid on; xlim([1 100])
end
fl = {'F_normal_cuff','fuerza normal cuff F_n [N]','Presion en el cuff F_n'; ...
      'F_shear_cuff','fuerza de corte cuff F_s [N]','Corte en el cuff F_s'; ...
      'equilibrium_residual','residuo [Nm]','Residuo de equilibrio del exo'};
for k = 1:size(fl,1)
    for s = 1:2
        nexttile(tl); hold on
        for i = 4:5, plot(gc, sep(i,s,fl{k,1}), 'Color',col(i,:),'LineWidth',1.3); end
        ylabel(fl{k,2}); title([fl{k,3} ' (' lab{s} ')']); grid on; xlim([1 100])
        if k == 3, xlabel('% ciclo'); end
    end
end
lg = legend([h1 h2 h3], {'\tau_m motor (mismo perfil que C)', ...
    '\tau_h pierna, D alineado', '\tau_h pierna, E desalineado'}, 'Orientation','horizontal','FontSize',8);
lg.Layout.Tile = 'south';
exportgraphics(f, pdf, 'ContentType','vector','Append',true); close(f);

%% ---------- Pag 3: estado del tejido ----------
f = figure('Units','centimeters','Position',[0 0 21 14],'Color','w','Visible','off');
tl = tiledlayout(f,2,2,'TileSpacing','compact','Padding','compact');
title(tl,'Deformacion del tejido blando (casos D y E, lado derecho)');
nexttile(tl); hold on
for i = 4:5
    q = qa(R{i},'r')*pi/180; d = (sep(i,1,'theta_exo') + q)*180/pi;   % theta_h = -q
    plot(gc, d, 'Color',col(i,:),'LineWidth',1.3);
end
ylabel('\theta_e - \theta_h [deg]'); title('Giro del exo respecto de la pierna'); grid on; xlim([1 100])
nexttile(tl); hold on
for i = 4:5, plot(gc, 100*(1 - sep(i,1,'beam_length_ratio')), 'Color',col(i,:),'LineWidth',1.3); end
ylabel('compresion del tejido [% de L_0]'); title('Compresion del tejido (1 - L/L_0)'); grid on; xlim([1 100])
nexttile(tl,[1 2]); hold on
for i = 4:5, plot(sep(i,1,'tau_motor'), sep(i,1,'tau_human_ST') - sep(i,1,'tau_motor'), '.', 'Color',col(i,:),'MarkerSize',10); end
xlabel('\tau_m motor [Nm]'); ylabel('\tau_h - \tau_m [Nm]'); grid on
title('Torque extra que recibe la pierna por desalineamiento (\DeltaO \times F_A)');
legend(leg(4:5),'Location','northwest','FontSize',8);
exportgraphics(f, pdf, 'ContentType','vector','Append',true); close(f);
fprintf('PDF: %s\n', pdf);

function v = fullcycle(a, b)
% rellena los NaN de a (indices 49-98) con b desplazado medio ciclo
v = a; n = numel(a); k = find(isnan(a));
v(k) = b(mod(k - n/2 - 1, n) + 1);
end

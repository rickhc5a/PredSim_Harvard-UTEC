%% plot_sweepK.m - Plots of the K sweep against the baselines.
% Barrido de K (sweepK\k1..k5) comparado con los 3 baselines inamovibles:
%   Sin exo (without_exo) | Exo OFF (with_exo_off) | Exo ON (with_exo_on, Zhang puro)
% Referencia principal de las reducciones: Exo OFF (mismo modelo y masa, sin torque).
% Salidas: tabla en consola, CSV y PDF de 4 paginas:
%   1) coste metabolico (barras + reduccion vs K con lineas de los baselines)
%   2) cambio de activacion media y pico por musculo vs K (vs Exo OFF y vs Exo ON)
%   3) curvas de activacion (soleo, gastrocnemio medial, tibial anterior, vasto medial)
%   4) angulo de tobillo y de rodilla
% Edita K_list si cambiaste los valores en run_sweep_K.m.

clear; close all; clc;

res_root  = 'C:\PredSim\exo_project\PredSimResults\test_sebastian_k';
base_root = fullfile(res_root,'baselines');
sweep_dir = fullfile(res_root,'sweepK');
K_list    = [10 30 150 600 2000];
names     = arrayfun(@(i) sprintf('k%d',i), 1:numel(K_list), 'UniformOutput', false);

muscles       = {'soleus_r','med_gas_r','lat_gas_r','tib_ant_r','vas_med_r','rect_fem_r','bifemlh_r','glut_max1_r'};
curve_muscles = {'soleus_r','med_gas_r','tib_ant_r','vas_med_r'};
ankle = 'ankle_angle_r';
knee  = 'knee_angle_r';

out_pdf = fullfile(sweep_dir,'sweepK_resultados.pdf');
out_csv = fullfile(sweep_dir,'sweepK_resumen.csv');
if isfile(out_pdf), delete(out_pdf); end

%% --- BASELINES ---
BL = struct('key',  {'without_exo','with_exo_off','with_exo_on'}, ...
            'label',{'Sin exo','Exo OFF','Exo ON (Zhang)'}, ...
            'color',{[0 0 0],[0.55 0.55 0.55],[0.85 0.1 0.6]}, ...
            'style',{':','-','--'}, ...
            'width',{2.4,2.8,2.4}, 'R',{[],[],[]});
for b = 1:3, BL(b).R = load_R(fullfile(base_root, BL(b).key)); end
if isempty(BL(2).R), error('Falta el baseline with_exo_off en %s (corre run_baselines.m)', base_root); end
iNone = 1;  iOff = 2;  iOn = 3;
for b = 1:3, if isempty(BL(b).R), fprintf('AVISO: falta baseline %s\n', BL(b).key); end, end

%% --- CASOS ---
nK = numel(K_list);
R = cell(1,nK);
for i = 1:nK, R{i} = load_R(fullfile(sweep_dir, names{i})); end
ok = find(~cellfun(@isempty, R));
if isempty(ok), error('Ningun caso del barrido tiene resultados en %s', sweep_dir); end
nOK = numel(ok);
cols = parula(nK+1);

%% --- METRICAS ---
cot_bl = arrayfun(@(b) get_cot(BL(b).R), 1:3);
cot = nan(1,nK);  redOff = nan(1,nK);  redNone = nan(1,nK);  redOn = nan(1,nK);
for i = ok
    cot(i)     = get_cot(R{i});
    redOff(i)  = 100*(cot_bl(iOff)  - cot(i))/cot_bl(iOff);
    redNone(i) = 100*(cot_bl(iNone) - cot(i))/cot_bl(iNone);
    redOn(i)   = 100*(cot_bl(iOn)   - cot(i))/cot_bl(iOn);
end
% lineas de referencia (vs Exo OFF)
refNone = 100*(cot_bl(iOff) - cot_bl(iNone))/cot_bl(iOff);   % >0: sin exo gasta menos que exo apagado
refOn   = 100*(cot_bl(iOff) - cot_bl(iOn))/cot_bl(iOff);     % >0: el torque ideal reduce el coste

nM = numel(muscles);
dMean = nan(nM,nK,3);  dPeak = nan(nM,nK,3);
for m = 1:nM
    for i = ok
        ae = muscle_a(R{i}, muscles{m});
        for b = 1:3
            [dMean(m,i,b), dPeak(m,i,b)] = act_change(muscle_a(BL(b).R, muscles{m}), ae);
        end
    end
end

aR = nan(nK,2);  kR = nan(nK,2);
for i = ok, aR(i,:) = rng(coord_col(R{i}, ankle));  kR(i,:) = rng(coord_col(R{i}, knee)); end

%% --- TABLAS ---
fprintf('\n=== BASELINES ===\n%-16s %8s | tobillo min/max | rodilla min/max\n', 'Baseline', 'COT');
for b = 1:3
    if isempty(BL(b).R), continue; end
    a = rng(coord_col(BL(b).R, ankle));  k = rng(coord_col(BL(b).R, knee));
    fprintf('%-16s %8.4f | %6.1f %6.1f | %6.1f %6.1f\n', BL(b).label, cot_bl(b), a(1), a(2), k(1), k(2));
end
fprintf('\n=== CASOS (reduccion = (COT_ref - COT)/COT_ref; positivo = mejora) ===\n');
fprintf('%-4s %7s %8s | %9s %9s %9s | tobillo min/max | rodilla min/max\n','Caso','K','COT','vs OFF','vs Sin','vs ON');
for i = ok
    fprintf('%-4s %7g %8.4f | %+8.2f%% %+8.2f%% %+8.2f%% | %6.1f %6.1f | %6.1f %6.1f\n', names{i}, K_list(i), cot(i), ...
        redOff(i), redNone(i), redOn(i), aR(i,1), aR(i,2), kR(i,1), kR(i,2));
end
hdr = strjoin(cellfun(@(s) sprintf('%9s', strrep(s,'_r','')), muscles, 'UniformOutput', false), ' ');
fprintf('\n=== Cambio de activacion MEDIA vs Exo OFF [%%] ===\n%-4s %7s | %s\n', 'Caso','K', hdr);
for i = ok, fprintf('%-4s %7g | %s\n', names{i}, K_list(i), strjoin(arrayfun(@(v) sprintf('%+8.1f%%', v), dMean(:,i,iOff)', 'UniformOutput', false), ' ')); end
fprintf('\n=== Cambio de activacion MEDIA vs Exo ON (Zhang) [%%] ===\n%-4s %7s | %s\n', 'Caso','K', hdr);
for i = ok, fprintf('%-4s %7g | %s\n', names{i}, K_list(i), strjoin(arrayfun(@(v) sprintf('%+8.1f%%', v), dMean(:,i,iOn)', 'UniformOutput', false), ' ')); end

T = table(K_list(ok)', cot(ok)', redOff(ok)', redNone(ok)', redOn(ok)', aR(ok,1), aR(ok,2), kR(ok,1), kR(ok,2), ...
    'VariableNames', {'K','COT','Red_vs_ExoOFF_pct','Red_vs_SinExo_pct','Red_vs_ExoON_pct', ...
                      'tobillo_min_deg','tobillo_max_deg','rodilla_min_deg','rodilla_max_deg'});
for m = 1:nM
    T.(['dMediaOFF_' muscles{m}]) = dMean(m,ok,iOff)';
    T.(['dMediaON_'  muscles{m}]) = dMean(m,ok,iOn)';
end
writetable(T, out_csv);

%% --- PAGINA 1: COSTE METABOLICO ---
f1 = figure('Color','w','Units','centimeters','Position',[2 2 28 12]);
subplot(1,2,1); hold on; grid on; box on;
vals = [];  lab = {};  cdat = [];
for b = 1:3
    if isempty(BL(b).R), continue; end
    vals(end+1) = cot_bl(b);  lab{end+1} = BL(b).label;  cdat(end+1,:) = BL(b).color; %#ok<AGROW>
end
nb = numel(vals);
for i = ok
    vals(end+1) = cot(i);  lab{end+1} = sprintf('K=%g', K_list(i));  cdat(end+1,:) = cols(i,:); %#ok<AGROW>
end
bb = bar(1:numel(vals), vals, 0.65, 'FaceColor','flat');
bb.CData = cdat;
for j = 1:nOK
    text(nb+j, vals(nb+j), sprintf('%+.1f%%', redOff(ok(j))), 'HorizontalAlignment','center','VerticalAlignment','bottom','FontSize',9);
end
set(gca,'XTick',1:numel(vals),'XTickLabel',lab); xtickangle(35);
ylabel('Coste metabolico, COT (Bhargava 2004)'); ylim([0 max(vals)*1.15]);
title('COT por caso (% sobre barras = reduccion vs Exo OFF)');
subplot(1,2,2); hold on; grid on; box on;
plot(K_list(ok), redOff(ok), 'ko-', 'LineWidth', 2, 'MarkerFaceColor','k');
yline(0, '-', 'Exo OFF (referencia)', 'Color', BL(iOff).color, 'LineWidth', 1.5, 'LabelHorizontalAlignment','left');
if ~isnan(refOn),   yline(refOn,   '--', 'Exo ON (Zhang)', 'Color', BL(iOn).color,   'LineWidth', 1.5, 'LabelHorizontalAlignment','left'); end
if ~isnan(refNone), yline(refNone, ':',  'Sin exo',        'Color', BL(iNone).color, 'LineWidth', 1.5, 'LabelHorizontalAlignment','left'); end
set(gca,'XScale','log');
xlabel('Rigidez de la interfaz K [N m/rad]'); ylabel('Reduccion del COT vs Exo OFF [%]');
title('Sensibilidad a K (lineas = baselines)');
savepage(f1, out_pdf);

%% --- PAGINA 2: ACTIVACION vs K ---
f2 = figure('Color','w','Units','centimeters','Position',[2 2 30 20]);
mc = lines(nM);
panels = {dMean(:,:,iOff), 'Activacion MEDIA: cambio vs Exo OFF [%]'; ...
          dMean(:,:,iOn),  'Activacion MEDIA: cambio vs Exo ON (Zhang) [%]'; ...
          dPeak(:,:,iOff), 'Activacion PICO: cambio vs Exo OFF [%]'; ...
          dPeak(:,:,iOn),  'Activacion PICO: cambio vs Exo ON (Zhang) [%]'};
for p = 1:4
    subplot(2,2,p); hold on; grid on; box on;
    for m = 1:nM
        plot(K_list(ok), panels{p,1}(m,ok), 'o-', 'Color', mc(m,:), 'LineWidth', 1.8, 'DisplayName', strrep(muscles{m},'_','\_'));
    end
    set(gca,'XScale','log'); yline(0,'-','Color',[.5 .5 .5],'HandleVisibility','off');
    xlabel('Rigidez de la interfaz K [N m/rad]'); ylabel('Cambio [%]'); title(panels{p,2});
    if p == 1, legend('Location','eastoutside','FontSize',8); end
end
savepage(f2, out_pdf);

%% --- PAGINA 3: CURVAS DE ACTIVACION ---
f3 = figure('Color','w','Units','centimeters','Position',[2 2 30 20]);
for s = 1:numel(curve_muscles)
    subplot(2,2,s); hold on; grid on; box on;
    getf = @(Rr) muscle_a(Rr, curve_muscles{s});
    draw_curves(getf, BL, R, ok, cols, arrayfun(@(k) sprintf('K=%g',k), K_list, 'UniformOutput', false));
    xlabel('Ciclo de marcha [%]'); ylabel('Activacion muscular [-]'); title(strrep(curve_muscles{s},'_','\_'));
    if s == 1, legend('Location','best','FontSize',8); end
end
savepage(f3, out_pdf);

%% --- PAGINA 4: TOBILLO Y RODILLA ---
f4 = figure('Color','w','Units','centimeters','Position',[2 2 32 12]);
joints = {ankle, knee};  jt = {'Tobillo (ankle\_angle\_r)', 'Rodilla (knee\_angle\_r)'};
for s = 1:2
    subplot(1,2,s); hold on; grid on; box on;
    getf = @(Rr) coord_col(Rr, joints{s});
    draw_curves(getf, BL, R, ok, cols, arrayfun(@(k) sprintf('K=%g',k), K_list, 'UniformOutput', false));
    xlabel('Ciclo de marcha [%]'); ylabel([strrep(joints{s},'_','\_') ' [deg]']); title(jt{s});
    if s == 1, legend('Location','best','FontSize',8); end
end
savepage(f4, out_pdf);

fprintf('\nPDF: %s\nCSV: %s\n', out_pdf, out_csv);

%% ================= FUNCIONES LOCALES =================
function draw_curves(getf, BL, R, ok, cols, labels)
    for b = 1:numel(BL)
        if isempty(BL(b).R), continue; end
        y = getf(BL(b).R);
        if isempty(y), continue; end
        plot(linspace(0,100,numel(y)), y, 'Color',BL(b).color, 'LineStyle',BL(b).style, 'LineWidth',BL(b).width, 'DisplayName',BL(b).label);
    end
    for i = ok
        y = getf(R{i});
        if isempty(y), continue; end
        plot(linspace(0,100,numel(y)), y, 'Color',cols(i,:), 'LineWidth',1.6, 'DisplayName',labels{i});
    end
end

function [dm, dp] = act_change(ab, ae)
    dm = NaN;  dp = NaN;
    if isempty(ab) || isempty(ae), return; end
    dm = 100*(mean(ae)-mean(ab))/mean(ab);
    dp = 100*(max(ae)-max(ab))/max(ab);
end

function r = rng(q)
    if isempty(q), r = [NaN NaN]; else, r = [min(q) max(q)]; end
end

function R = load_R(folder)
    R = [];
    m = dir(fullfile(folder,'*.mat'));
    if ~isempty(m), m = m(~strcmp({m.name},'exo_diag.mat')); end
    if isempty(m), fprintf('   (sin resultados en %s)\n', folder); return; end
    [~,i] = max([m.datenum]);
    S = load(fullfile(folder, m(i).name), 'R');
    R = S.R;
end

function savepage(f, pdf)
    if isfile(pdf), exportgraphics(f, pdf, 'ContentType','vector','Append',true);
    else,           exportgraphics(f, pdf, 'ContentType','vector'); end
end

function a = muscle_a(R, name)
    a = [];
    if isempty(R), return; end
    try
        idx = find(strcmp(R.colheaders.muscles, name), 1);
        if ~isempty(idx), a = R.muscles.a(:,idx); end
    catch
    end
end

function q = coord_col(R, coord)
    q = [];
    if isempty(R), return; end
    nQ = size(R.kinematics.Qs,2);  idx = [];
    fn = fieldnames(R.colheaders);
    for f = 1:numel(fn)
        h = R.colheaders.(fn{f});
        if iscellstr(h) && numel(h) == nQ && any(strcmp(h, coord))
            idx = find(strcmp(h, coord), 1);  break
        end
    end
    if isempty(idx), return; end
    q = R.kinematics.Qs(:,idx);  q = q(:);
end

function m = get_cot(R)
    m = NaN;
    if isempty(R), return; end
    try, m = R.metabolics.Bhargava2004.COT(1); catch, end
end

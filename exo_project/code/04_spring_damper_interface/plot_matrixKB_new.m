%% plot_matrixKB_new.m - New version of plot_matrixKB (6-page PDF).
% Compara los 9 casos de la matriz K x B (matrixKB\k#_b#) contra el caso Exo off.
% Genera: tabla en consola, CSV y un PDF de 6 paginas:
%   1) Portada grafica con contexto del estudio, objetivos y trabajo futuro.
%   2) COT: mapa de calor K x B y barras.
%   3) reduccion de COT vs B (una curva por K).
%   4) mapas de calor del cambio de activacion media.
%   5) curvas de activacion (soleo y tibial anterior), una columna por K.
%   6) angulo de tobillo, una columna por K.

clear; close all; clc;

res_root = 'C:\PredSim\exo_project\PredSimResults\test_sebastian_k';
base_dir = fullfile(res_root,'compare','no_exo'); % Se mantiene la ruta para no romper la carga
mat_dir  = fullfile(res_root,'matrixKB');
K_list   = [30 150 2000];
B_list   = [1 5 20];
nK = numel(K_list);  nB = numel(B_list);

heat_muscles = {'soleus_r','med_gas_r','tib_ant_r','vas_med_r'};
curve_rows   = {'soleus_r','tib_ant_r'};
muscles      = unique([heat_muscles, {'lat_gas_r','rect_fem_r','bifemlh_r','glut_max1_r'}], 'stable');
coord        = 'ankle_angle_r';

out_pdf = fullfile(mat_dir,'matrixKB_resultados.pdf');
out_csv = fullfile(mat_dir,'matrixKB_resumen.csv');
if isfile(out_pdf), delete(out_pdf); end

%% --- CARGA ---
Rb = load_R(base_dir);
if isempty(Rb), error('No encuentro el caso base en %s', base_dir); end
R = cell(nK,nB);
for i = 1:nK
    for j = 1:nB, R{i,j} = load_R(fullfile(mat_dir, sprintf('k%d_b%d', i, j))); end
end
okmask = ~cellfun(@isempty, R);
if ~any(okmask(:)), error('Ningun caso de la matriz tiene resultados.'); end

c_base = [0.45 0.45 0.45];
cB     = lines(nB);

%% --- METRICAS ---
cot_b = get_cot(Rb);
cot = nan(nK,nB);  red = nan(nK,nB);  qmin = nan(nK,nB);  qmax = nan(nK,nB);
nM = numel(muscles);
dMean = nan(nM,nK,nB);  dPeak = nan(nM,nK,nB);
qb = coord_col(Rb, coord);
for i = 1:nK
    for j = 1:nB
        if ~okmask(i,j), continue; end
        cot(i,j) = get_cot(R{i,j});
        red(i,j) = 100*(cot_b - cot(i,j))/cot_b;
        q = coord_col(R{i,j}, coord);  qmin(i,j) = min(q);  qmax(i,j) = max(q);
        for m = 1:nM
            ab = muscle_a(Rb, muscles{m});  ae = muscle_a(R{i,j}, muscles{m});
            if isempty(ab) || isempty(ae), continue; end
            dMean(m,i,j) = 100*(mean(ae)-mean(ab))/mean(ab);
            dPeak(m,i,j) = 100*(max(ae)-max(ab))/max(ab);
        end
    end
end

%% --- TABLA EN CONSOLA Y CSV ---
fprintf('\nCOT Exo off: %.4f | tobillo base: min %.1f / max %.1f deg\n', cot_b, min(qb), max(qb));
fprintf('\n%-7s %6s %5s %8s %8s | %s | q_min q_max\n', 'Caso','K','B','COT','Reduc%', ...
        strjoin(cellfun(@(s) sprintf('%9s', strrep(s,'_r','')), muscles, 'UniformOutput', false), ' '));
rows = [];
for i = 1:nK
    for j = 1:nB
        if ~okmask(i,j), continue; end
        fprintf('k%d_b%d %6g %5g %8.4f %+7.2f%% | %s | %6.1f %6.1f\n', i, j, K_list(i), B_list(j), cot(i,j), red(i,j), ...
            strjoin(arrayfun(@(v) sprintf('%+8.1f%%', v), squeeze(dMean(:,i,j))', 'UniformOutput', false), ' '), qmin(i,j), qmax(i,j));
        rows(end+1,:) = [i j]; %#ok<SAGROW>
    end
end
fprintf('(columnas de musculos = cambio de activacion MEDIA vs Exo off)\n');

nr = size(rows,1);
T = table(K_list(rows(:,1))', B_list(rows(:,2))', arrayfun(@(r) cot(rows(r,1),rows(r,2)), (1:nr)'), ...
          arrayfun(@(r) red(rows(r,1),rows(r,2)), (1:nr)'), ...
          'VariableNames', {'K','B','COT','Reduccion_pct'});
for m = 1:nM
    T.(['dMedia_' muscles{m}]) = arrayfun(@(r) dMean(m,rows(r,1),rows(r,2)), (1:nr)');
end
writetable(T, out_csv);

klabels = arrayfun(@(k) sprintf('K=%g',k), K_list, 'UniformOutput', false);
blabels = arrayfun(@(b) sprintf('B=%g',b), B_list, 'UniformOutput', false);

%% --- PAGINA 1: PORTADA GRAFICA CON CONTEXTO ---
f0 = figure('Color','w','Units','centimeters','Position',[2 2 26 14]);
axis off; hold on;
xlim([0 1]); ylim([0 1]);

% Título Principal
text(0.5, 0.92, 'CONTEXTO DE LA SIMULACIÓN: INTERFAZ EXO-TOBILLO', ...
    'FontSize', 15, 'FontWeight', 'bold', 'HorizontalAlignment', 'center', 'Color', [0.1 0.2 0.4]);

% Tarjeta 1: Modelo (Izquierda - Azulito)
rectangle('Position', [0.03, 0.08, 0.42, 0.75], 'Curvature', 0.05, 'FaceColor', [0.94 0.97 1], 'EdgeColor', [0.6 0.75 0.9], 'LineWidth', 1.5);
text(0.06, 0.77, '1. MODELO Y EXOESQUELETO', 'FontSize', 11, 'FontWeight', 'bold', 'Color', [0 0.2 0.5]);
str_mod = {'\bullet Base: Falisse_et_al_2022_exo (3D predictivo).', ...
           '', ...
           '\bullet Masa e Inercia: Exo YA CARGADO en el modelo.', ...
           '    - exo_shank: 2.68 kg', ...
           '    - exo_foot: 0.31 kg', ...
           '', ...
           '\bullet Actuacion: Torque ideal entre Tibia y Calcaneo.', ...
           '', ...
           '\bullet Interfaz de Tejido: Resorte (K) - Amortiguador (B)', ...
           '    acoplado como penalizacion cinematica en el OCP.', ...
           '', ...
           '\bullet Asistencia: Perfil biologico de Zhang 2017', ...
           '    (Torque pico escalado a 0.34 Nm/kg).'};
text(0.06, 0.42, str_mod, 'FontSize', 9.5, 'VerticalAlignment', 'middle', 'Interpreter', 'none');

% Tarjeta 2: Objetivos (Arriba Derecha - Naranjita)
rectangle('Position', [0.48, 0.48, 0.48, 0.35], 'Curvature', 0.05, 'FaceColor', [1 0.96 0.93], 'EdgeColor', [0.9 0.7 0.4], 'LineWidth', 1.5);
text(0.51, 0.76, '2. OBJETIVOS (ESTA SEMANA)', 'FontSize', 11, 'FontWeight', 'bold', 'Color', [0.6 0.3 0]);
str_obj = {'\bullet Analizar la sensibilidad de la interfaz (barrido de K x B).', ...
           '\bullet Cuantificar la reduccion del Coste Metabolico (COT).', ...
           '\bullet Medir el impacto en la cinematica del tobillo y la', ...
           '    activacion neuromuscular (soleo, gastrocnemio, tibial).'};
text(0.51, 0.61, str_obj, 'FontSize', 9.5, 'VerticalAlignment', 'middle');

% Tarjeta 3: Siguiente Semana (Abajo Derecha - Verdecito)
rectangle('Position', [0.48, 0.08, 0.48, 0.35], 'Curvature', 0.05, 'FaceColor', [0.93 0.98 0.93], 'EdgeColor', [0.5 0.8 0.5], 'LineWidth', 1.5);
text(0.51, 0.36, '3. TRABAJO FUTURO', 'FontSize', 11, 'FontWeight', 'bold', 'Color', [0 0.4 0]);
str_fut = {'\bullet Identificar el "Sweet Spot" de operacion de K y B.', ...
           '\bullet Validar si la rigidez optima requerida por el OCP', ...
           '    es fisicamente tolerable por el tejido blando humano.', ...
           '\bullet Implementar modelo de rigidez no lineal (hardening).', ...
           '    tau_i = K*delta + K3*delta^3 + C*ddelta'};
text(0.51, 0.20, str_fut, 'FontSize', 9.5, 'VerticalAlignment', 'middle', 'Interpreter', 'none');

savepage(f0, out_pdf);

%% --- PAGINA 2: COT (mapa de calor y barras) ---
f1 = figure('Color','w','Units','centimeters','Position',[2 2 26 11]);
subplot(1,2,1);
draw_heat(red, klabels, blabels, 'Reduccion del COT vs Exo off [%]', '%+.1f');
subplot(1,2,2); hold on; grid on; box on;
vals = [cot_b; cot(:)];
b = bar(1:numel(vals), vals, 0.6, 'FaceColor','flat');
b.CData(1,:) = c_base;
lab = {'Exo off'};
cc = 2;
for j = 1:nB
    for i = 1:nK
        b.CData(cc,:) = cB(j,:);  lab{end+1} = sprintf('k%d_b%d', i, j);  cc = cc + 1; %#ok<AGROW>
    end
end
set(gca,'XTick',1:numel(vals),'XTickLabel',lab); xtickangle(45);
ylabel('Coste metabolico (Bhargava 2004)'); ylim([0 max(vals)*1.15]);
title('COT por caso (color = B)');
savepage(f1, out_pdf);

%% --- PAGINA 3: reduccion de COT vs B ---
f2 = figure('Color','w','Units','centimeters','Position',[2 2 16 11]); hold on; grid on; box on;
ck = lines(nK);
for i = 1:nK
    plot(B_list, red(i,:), 'o-', 'Color', ck(i,:), 'LineWidth', 2, 'MarkerFaceColor', ck(i,:), 'DisplayName', klabels{i});
end
set(gca,'XScale','log'); yline(0,'-','Color',[.5 .5 .5],'HandleVisibility','off');
xlabel('B [N m s/rad]'); ylabel('Reduccion del COT [%]'); title('Efecto del amortiguador sobre el COT'); legend('Location','best');
savepage(f2, out_pdf);

%% --- PAGINA 4: mapas de calor de activacion media ---
f3 = figure('Color','w','Units','centimeters','Position',[2 2 26 20]);
for s = 1:numel(heat_muscles)
    mi = find(strcmp(muscles, heat_muscles{s}), 1);
    subplot(2,2,s);
    draw_heat(squeeze(dMean(mi,:,:)), klabels, blabels, ['Delta act. media vs Exo off [%]: ' strrep(heat_muscles{s},'_','\_')], '%+.1f');
end
savepage(f3, out_pdf);

%% --- PAGINA 5: curvas de activacion (filas = musculo, columnas = K) ---
f4 = figure('Color','w','Units','centimeters','Position',[2 2 32 16]);
for r = 1:numel(curve_rows)
    ab = muscle_a(Rb, curve_rows{r});
    for i = 1:nK
        subplot(numel(curve_rows), nK, (r-1)*nK + i); hold on; grid on; box on;
        if ~isempty(ab), plot(linspace(0,100,numel(ab)), ab, 'Color', c_base, 'LineWidth', 2.6, 'DisplayName','Exo off'); end
        for j = 1:nB
            if ~okmask(i,j), continue; end
            ae = muscle_a(R{i,j}, curve_rows{r});
            if ~isempty(ae), plot(linspace(0,100,numel(ae)), ae, 'Color', cB(j,:), 'LineWidth', 1.6, 'DisplayName', blabels{j}); end
        end
        title(sprintf('%s, %s', strrep(curve_rows{r},'_','\_'), klabels{i}));
        xlabel('Ciclo [%]'); ylabel('Activacion [-]');
        if r == 1 && i == 1, legend('Location','best'); end
    end
end
savepage(f4, out_pdf);

%% --- PAGINA 6: tobillo (una columna por K) ---
f5 = figure('Color','w','Units','centimeters','Position',[2 2 32 9]);
for i = 1:nK
    subplot(1,nK,i); hold on; grid on; box on;
    plot(linspace(0,100,numel(qb)), qb, 'Color', c_base, 'LineWidth', 2.6, 'DisplayName','Exo off');
    for j = 1:nB
        if ~okmask(i,j), continue; end
        q = coord_col(R{i,j}, coord);
        plot(linspace(0,100,numel(q)), q, 'Color', cB(j,:), 'LineWidth', 1.6, 'DisplayName', blabels{j});
    end
    title(klabels{i}); xlabel('Ciclo [%]'); ylabel('ankle\_angle\_r [deg]');
    if i == 1, legend('Location','best'); end
end
savepage(f5, out_pdf);

fprintf('\nPDF: %s\nCSV: %s\n', out_pdf, out_csv);

%% ================= FUNCIONES LOCALES =================
function draw_heat(M, klabels, blabels, ttl, fmt)
    imagesc(M); colorbar; axis tight;
    set(gca,'XTick',1:numel(blabels),'XTickLabel',blabels,'YTick',1:numel(klabels),'YTickLabel',klabels);
    title(ttl);
    lim = max(abs(M(:)), [], 'omitnan');
    for i = 1:size(M,1)
        for j = 1:size(M,2)
            if ~isnan(M(i,j))
                text(j, i, sprintf(fmt, M(i,j)), 'HorizontalAlignment','center','FontWeight','bold','Color','w', ...
                     'BackgroundColor',[0 0 0 0.25]);
            end
        end
    end
    if ~isnan(lim) && lim > 0, caxis([min(M(:),[],'omitnan') max(M(:),[],'omitnan')]); end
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
    try
        idx = find(strcmp(R.colheaders.muscles, name), 1);
        if ~isempty(idx), a = R.muscles.a(:,idx); end
    catch
    end
end

function q = coord_col(R, coord)
    nQ = size(R.kinematics.Qs,2);  idx = [];
    fn = fieldnames(R.colheaders);
    for f = 1:numel(fn)
        h = R.colheaders.(fn{f});
        if iscellstr(h) && numel(h) == nQ && any(strcmp(h, coord))
            idx = find(strcmp(h, coord), 1);  break
        end
    end
    if isempty(idx), error('No encontre %s en R.colheaders.', coord); end
    q = R.kinematics.Qs(:,idx);  q = q(:);
end

function m = get_cot(R)
    m = NaN;
    try, m = R.metabolics.Bhargava2004.COT(1); catch, end
end
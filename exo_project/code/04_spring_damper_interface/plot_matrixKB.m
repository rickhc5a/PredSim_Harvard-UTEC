%% plot_matrixKB.m - Plots of the K x B matrix against the baselines.
% Matriz K x B (matrixKB\k#_b#) comparada con los 3 baselines inamovibles:
%   Sin exo (without_exo) | Exo OFF (with_exo_off) | Exo ON (with_exo_on, Zhang puro)
% Referencia principal de las reducciones: Exo OFF (mismo modelo y masa, sin torque).
% Salidas: tabla en consola, CSV y PDF de 6 paginas:
%   1) COT: mapas de calor (vs Exo OFF y vs Sin exo) + barras con los baselines
%   2) reduccion de COT vs B (una curva por K; lineas horizontales = baselines)
%   3) mapas de calor del cambio de activacion media vs Exo OFF
%   4) curvas de activacion (soleo y tibial anterior), una columna por K
%   5) angulo de tobillo, una columna por K
%   6) angulo de rodilla, una columna por K
% Edita K_list / B_list si cambiaste los valores en run_matrix_KB.m.

clear; close all; clc;

res_root  = 'C:\PredSim\exo_project\PredSimResults\test_sebastian_k';
base_root = fullfile(res_root,'baselines');
mat_dir   = fullfile(res_root,'matrixKB');
K_list    = [30 150 2000];
B_list    = [1 5 20];
nK = numel(K_list);  nB = numel(B_list);

heat_muscles = {'soleus_r','med_gas_r','tib_ant_r','vas_med_r'};
curve_rows   = {'soleus_r','tib_ant_r'};
muscles      = {'soleus_r','med_gas_r','lat_gas_r','tib_ant_r','vas_med_r','rect_fem_r','bifemlh_r','glut_max1_r'};
ankle = 'ankle_angle_r';
knee  = 'knee_angle_r';

out_pdf = fullfile(mat_dir,'matrixKB_resultados.pdf');
out_csv = fullfile(mat_dir,'matrixKB_resumen.csv');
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
R = cell(nK,nB);
for i = 1:nK
    for j = 1:nB, R{i,j} = load_R(fullfile(mat_dir, sprintf('k%d_b%d', i, j))); end
end
okmask = ~cellfun(@isempty, R);
if ~any(okmask(:)), error('Ningun caso de la matriz tiene resultados en %s', mat_dir); end

cB = lines(nB);
klabels = arrayfun(@(k) sprintf('K=%g',k), K_list, 'UniformOutput', false);
blabels = arrayfun(@(b) sprintf('B=%g',b), B_list, 'UniformOutput', false);

%% --- METRICAS ---
cot_bl = arrayfun(@(b) get_cot(BL(b).R), 1:3);
cot = nan(nK,nB);  redOff = nan(nK,nB);  redNone = nan(nK,nB);  redOn = nan(nK,nB);
aR = nan(nK,nB,2);  kR = nan(nK,nB,2);
nM = numel(muscles);
dMean = nan(nM,nK,nB,3);
for i = 1:nK
    for j = 1:nB
        if ~okmask(i,j), continue; end
        cot(i,j)     = get_cot(R{i,j});
        redOff(i,j)  = 100*(cot_bl(iOff)  - cot(i,j))/cot_bl(iOff);
        redNone(i,j) = 100*(cot_bl(iNone) - cot(i,j))/cot_bl(iNone);
        redOn(i,j)   = 100*(cot_bl(iOn)   - cot(i,j))/cot_bl(iOn);
        aR(i,j,:) = rng(coord_col(R{i,j}, ankle));
        kR(i,j,:) = rng(coord_col(R{i,j}, knee));
        for m = 1:nM
            ae = muscle_a(R{i,j}, muscles{m});
            for b = 1:3
                dMean(m,i,j,b) = act_change(muscle_a(BL(b).R, muscles{m}), ae);
            end
        end
    end
end
refNone = 100*(cot_bl(iOff) - cot_bl(iNone))/cot_bl(iOff);
refOn   = 100*(cot_bl(iOff) - cot_bl(iOn))/cot_bl(iOff);

%% --- TABLAS ---
fprintf('\n=== BASELINES ===\n%-16s %8s | tobillo min/max | rodilla min/max\n', 'Baseline', 'COT');
for b = 1:3
    if isempty(BL(b).R), continue; end
    a = rng(coord_col(BL(b).R, ankle));  k = rng(coord_col(BL(b).R, knee));
    fprintf('%-16s %8.4f | %6.1f %6.1f | %6.1f %6.1f\n', BL(b).label, cot_bl(b), a(1), a(2), k(1), k(2));
end
fprintf('\n=== CASOS (reduccion = (COT_ref - COT)/COT_ref; positivo = mejora) ===\n');
fprintf('%-6s %6s %5s %8s | %9s %9s %9s | tobillo min/max | rodilla min/max\n','Caso','K','B','COT','vs OFF','vs Sin','vs ON');
rows = zeros(0,2);
for i = 1:nK
    for j = 1:nB
        if ~okmask(i,j), continue; end
        rows(end+1,:) = [i j]; %#ok<SAGROW>
        fprintf('k%d_b%d %6g %5g %8.4f | %+8.2f%% %+8.2f%% %+8.2f%% | %6.1f %6.1f | %6.1f %6.1f\n', i, j, K_list(i), B_list(j), ...
            cot(i,j), redOff(i,j), redNone(i,j), redOn(i,j), aR(i,j,1), aR(i,j,2), kR(i,j,1), kR(i,j,2));
    end
end
hdr = strjoin(cellfun(@(s) sprintf('%9s', strrep(s,'_r','')), muscles, 'UniformOutput', false), ' ');
fprintf('\n=== Cambio de activacion MEDIA vs Exo OFF [%%] ===\n%-6s %6s %5s | %s\n', 'Caso','K','B', hdr);
for r = 1:size(rows,1)
    i = rows(r,1); j = rows(r,2);
    fprintf('k%d_b%d %6g %5g | %s\n', i, j, K_list(i), B_list(j), strjoin(arrayfun(@(v) sprintf('%+8.1f%%', v), squeeze(dMean(:,i,j,iOff))', 'UniformOutput', false), ' '));
end
fprintf('\n=== Cambio de activacion MEDIA vs Exo ON (Zhang) [%%] ===\n%-6s %6s %5s | %s\n', 'Caso','K','B', hdr);
for r = 1:size(rows,1)
    i = rows(r,1); j = rows(r,2);
    fprintf('k%d_b%d %6g %5g | %s\n', i, j, K_list(i), B_list(j), strjoin(arrayfun(@(v) sprintf('%+8.1f%%', v), squeeze(dMean(:,i,j,iOn))', 'UniformOutput', false), ' '));
end

nr = size(rows,1);
pick = @(A) arrayfun(@(r) A(rows(r,1),rows(r,2)), (1:nr)');
pick3 = @(A,k) arrayfun(@(r) A(rows(r,1),rows(r,2),k), (1:nr)');
T = table(K_list(rows(:,1))', B_list(rows(:,2))', pick(cot), pick(redOff), pick(redNone), pick(redOn), ...
          pick3(aR,1), pick3(aR,2), pick3(kR,1), pick3(kR,2), ...
          'VariableNames', {'K','B','COT','Red_vs_ExoOFF_pct','Red_vs_SinExo_pct','Red_vs_ExoON_pct', ...
                            'tobillo_min_deg','tobillo_max_deg','rodilla_min_deg','rodilla_max_deg'});
for m = 1:nM
    T.(['dMediaOFF_' muscles{m}]) = arrayfun(@(r) dMean(m,rows(r,1),rows(r,2),iOff), (1:nr)');
    T.(['dMediaON_'  muscles{m}]) = arrayfun(@(r) dMean(m,rows(r,1),rows(r,2),iOn),  (1:nr)');
end
writetable(T, out_csv);

%% --- PAGINA 1: COT ---
f1 = figure('Color','w','Units','centimeters','Position',[2 2 28 22]);
subplot(2,2,1); draw_heat(redOff,  klabels, blabels, 'Reduccion del COT vs Exo OFF [%]');
subplot(2,2,2); draw_heat(redNone, klabels, blabels, 'Reduccion del COT vs Sin exo [%] (incluye masa del exo)');
subplot(2,2,[3 4]); hold on; grid on; box on;
vals = [];  lab = {};  cdat = [];
for b = 1:3
    if isempty(BL(b).R), continue; end
    vals(end+1) = cot_bl(b);  lab{end+1} = BL(b).label;  cdat(end+1,:) = BL(b).color; %#ok<AGROW>
end
for j = 1:nB
    for i = 1:nK
        if ~okmask(i,j), continue; end
        vals(end+1) = cot(i,j);  lab{end+1} = sprintf('%s, %s', klabels{i}, blabels{j});  cdat(end+1,:) = cB(j,:); %#ok<AGROW>
    end
end
bb = bar(1:numel(vals), vals, 0.65, 'FaceColor','flat');
bb.CData = cdat;
set(gca,'XTick',1:numel(vals),'XTickLabel',lab); xtickangle(40);
ylabel('Coste metabolico, COT (Bhargava 2004)'); ylim([0 max(vals)*1.15]);
title('COT por caso (color de los casos = B; baselines a la izquierda)');
savepage(f1, out_pdf);

%% --- PAGINA 2: COT vs B ---
f2 = figure('Color','w','Units','centimeters','Position',[2 2 18 12]); hold on; grid on; box on;
ck = lines(nK);
for i = 1:nK
    plot(B_list, redOff(i,:), 'o-', 'Color', ck(i,:), 'LineWidth', 2, 'MarkerFaceColor', ck(i,:), 'DisplayName', klabels{i});
end
yline(0, '-', 'Exo OFF (referencia)', 'Color', BL(iOff).color, 'LineWidth', 1.5, 'LabelHorizontalAlignment','left', 'HandleVisibility','off');
if ~isnan(refOn),   yline(refOn,   '--', 'Exo ON (Zhang)', 'Color', BL(iOn).color,   'LineWidth', 1.5, 'LabelHorizontalAlignment','left', 'HandleVisibility','off'); end
if ~isnan(refNone), yline(refNone, ':',  'Sin exo',        'Color', BL(iNone).color, 'LineWidth', 1.5, 'LabelHorizontalAlignment','left', 'HandleVisibility','off'); end
set(gca,'XScale','log');
xlabel('Amortiguamiento de la interfaz B [N m s/rad]'); ylabel('Reduccion del COT vs Exo OFF [%]');
title('Efecto de B sobre el COT (lineas = baselines)'); legend('Location','best');
savepage(f2, out_pdf);

%% --- PAGINA 3: mapas de calor de activacion ---
f3 = figure('Color','w','Units','centimeters','Position',[2 2 28 22]);
for s = 1:numel(heat_muscles)
    mi = find(strcmp(muscles, heat_muscles{s}), 1);
    subplot(2,2,s);
    draw_heat(squeeze(dMean(mi,:,:,iOff)), klabels, blabels, ['Cambio de activacion media vs Exo OFF [%]: ' strrep(heat_muscles{s},'_','\_')]);
end
savepage(f3, out_pdf);

%% --- PAGINA 4: curvas de activacion (filas = musculo, columnas = K) ---
f4 = figure('Color','w','Units','centimeters','Position',[2 2 34 17]);
for r = 1:numel(curve_rows)
    for i = 1:nK
        subplot(numel(curve_rows), nK, (r-1)*nK + i); hold on; grid on; box on;
        getf = @(Rr) muscle_a(Rr, curve_rows{r});
        draw_row(getf, BL, R(i,:), okmask(i,:), cB, blabels);
        title(sprintf('%s, %s', strrep(curve_rows{r},'_','\_'), klabels{i}));
        xlabel('Ciclo de marcha [%]'); ylabel('Activacion muscular [-]');
        if r == 1 && i == 1, legend('Location','best','FontSize',8); end
    end
end
savepage(f4, out_pdf);

%% --- PAGINAS 5 y 6: tobillo y rodilla ---
joints = {ankle, knee};  jt = {'Tobillo', 'Rodilla'};
for s = 1:2
    fj = figure('Color','w','Units','centimeters','Position',[2 2 34 10]);
    for i = 1:nK
        subplot(1,nK,i); hold on; grid on; box on;
        getf = @(Rr) coord_col(Rr, joints{s});
        draw_row(getf, BL, R(i,:), okmask(i,:), cB, blabels);
        title(sprintf('%s (%s), %s', jt{s}, strrep(joints{s},'_','\_'), klabels{i}));
        xlabel('Ciclo de marcha [%]'); ylabel([strrep(joints{s},'_','\_') ' [deg]']);
        if i == 1, legend('Location','best','FontSize',8); end
    end
    savepage(fj, out_pdf);
end

fprintf('\nPDF: %s\nCSV: %s\n', out_pdf, out_csv);

%% ================= FUNCIONES LOCALES =================
function draw_row(getf, BL, Rrow, okrow, cB, blabels)
    for b = 1:numel(BL)
        if isempty(BL(b).R), continue; end
        y = getf(BL(b).R);
        if isempty(y), continue; end
        plot(linspace(0,100,numel(y)), y, 'Color',BL(b).color, 'LineStyle',BL(b).style, 'LineWidth',BL(b).width, 'DisplayName',BL(b).label);
    end
    for j = 1:numel(Rrow)
        if ~okrow(j), continue; end
        y = getf(Rrow{j});
        if isempty(y), continue; end
        plot(linspace(0,100,numel(y)), y, 'Color',cB(j,:), 'LineWidth',1.6, 'DisplayName',blabels{j});
    end
end

function draw_heat(M, klabels, blabels, ttl)
    imagesc(M); cb = colorbar; ylabel(cb, '[%]'); axis tight;
    set(gca,'XTick',1:numel(blabels),'XTickLabel',blabels,'YTick',1:numel(klabels),'YTickLabel',klabels);
    xlabel('Amortiguamiento B [N m s/rad]'); ylabel('Rigidez K [N m/rad]');
    title(ttl);
    for i = 1:size(M,1)
        for j = 1:size(M,2)
            if ~isnan(M(i,j))
                text(j, i, sprintf('%+.1f', M(i,j)), 'HorizontalAlignment','center','FontWeight','bold', ...
                     'Color','k','BackgroundColor',[1 1 1],'Margin',2);
            end
        end
    end
end

function dm = act_change(ab, ae)
    dm = NaN;
    if isempty(ab) || isempty(ae), return; end
    dm = 100*(mean(ae)-mean(ab))/mean(ab);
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

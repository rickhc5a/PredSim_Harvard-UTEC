%% figuras_master.m - A4 PDF with controls, PC parameters, sweep and continuation.
% Genera un PDF consolidado en tamaño A4 (horizontal) leyendo las subcarpetas
% exactas generadas por los 4 scripts: controls, PC, sweep, continue.
% Todo corre en segundo plano y aplica la normalización a 62 kg.

clear; close all; clc;

%% --- CONFIGURACIÓN DE RUTAS ---
root      = 'C:\PredSim\exo_project\PredSimResults\test_sebastian_k';
ctrl_dir  = fullfile(root, 'controls');
pc_dir    = fullfile(root, 'PC_params');
sweep_dir = fullfile(root, 'sweep');
cont_dir  = fullfile(root, 'continue');
ref_dir   = fullfile(root, 'direct_fix2');
base_dir  = fullfile(root, 'baselines', 'without_exo');

fig_dir   = fullfile(root, 'figuras_master');
if ~exist(fig_dir,'dir'), mkdir(fig_dir); end
pdf_file  = fullfile(fig_dir, 'Reporte_Resultados_A4.pdf');
if isfile(pdf_file), delete(pdf_file); end

mass_bio  = 62.000; % Masa para normalizar COT
cols      = lines(7);
set(groot, 'defaultAxesFontSize', 12, 'defaultAxesFontName', 'Helvetica', ...
           'defaultLineLineWidth', 1.8);

%% --- CARGA DEL BASELINE ---
R_base = load_R(base_dir);
if ~isempty(R_base)
    cot_base = get_norm_cot(R_base, mass_bio);
else
    cot_base = NaN;
    warning('No se encontró baseline en %s', base_dir);
end

fprintf('Generando reporte PDF en formato A4 (segundo plano)...\n');

%% =========================================================================
% SCRIPT 1: CONTROLES (run_exo_controls.m)
% =========================================================================
add_title_page_A4(pdf_file, 'SCRIPT 1: CONTROLES (Masa vs. Torque)');

dirs_ctrl = { ctrl_dir, 'ctrl0_base_noExo'; 
              ctrl_dir, 'ctrl1_exoModel_noExo'; 
              ctrl_dir, 'ctrl2_base_withExo' };
labels_ctrl = {'ctrl0_base_noExo', 'ctrl1_exoModel_noExo', 'ctrl2_base_withExo'};

f1 = create_A4_figure();
ax1 = axes(f1); hold(ax1,'on');
cot_ctrl = nan(1,3);
for i = 1:3
    R = load_R(fullfile(dirs_ctrl{i,1}, dirs_ctrl{i,2}));
    if ~isempty(R), cot_ctrl(i) = get_norm_cot(R, mass_bio); end
end

b = bar(ax1, diag(cot_ctrl), 'stacked');
b(1).FaceColor = [0.7 0.7 0.7]; b(2).FaceColor = [0.3 0.3 0.3]; b(3).FaceColor = cols(1,:);
yline(ax1, cot_base, '--r', sprintf('Baseline (%.3f)', cot_base), 'LineWidth', 1.5);
set(ax1, 'XTick', 1:3, 'XTickLabel', labels_ctrl, 'TickLabelInterpreter', 'none');
ylabel(ax1, 'COT Normalizado a 62kg (J/kg/m)');
title(ax1, 'Resultados de run_exo_controls.m', 'Interpreter', 'none');
for i = 1:3
    if ~isnan(cot_ctrl(i))
        text(ax1, i, cot_ctrl(i), sprintf('%.3f\n(%+.2f%%)', cot_ctrl(i), 100*(cot_ctrl(i)-cot_base)/cot_base), ...
            'HorizontalAlignment','center','VerticalAlignment','bottom','FontWeight','bold');
    end
end
style_ax(ax1);
exportgraphics(f1, pdf_file, 'Append', true); close(f1);

%% =========================================================================
% SCRIPT 2: PC PARAMS (run_exo_PC.m)
% =========================================================================
add_title_page_A4(pdf_file, 'SCRIPT 2: PARÁMETROS PC (Poggensee & Collins)');

dirs_pc = { ctrl_dir, 'ctrl0_base_noExo';
            ctrl_dir, 'ctrl1_exoModel_noExo';
            pc_dir, 'PC_base_half';
            pc_dir, 'PC_base_full';
            pc_dir, 'PC_exoModel' };
labels_pc = {'ctrl0 (ref)', 'ctrl1 (ref)', 'PC_base_half', 'PC_base_full', 'PC_exoModel'};

f2 = create_A4_figure();
ax2 = axes(f2); hold(ax2,'on');
cot_pc = nan(1,5);
for i = 1:5
    R = load_R(fullfile(dirs_pc{i,1}, dirs_pc{i,2}));
    if ~isempty(R), cot_pc(i) = get_norm_cot(R, mass_bio); end
end

b2 = bar(ax2, diag(cot_pc), 'stacked');
for i=1:5, b2(i).FaceColor = cols(mod(i,7)+1,:); end
yline(ax2, cot_base, '--r', 'Baseline', 'LineWidth', 1.5);
set(ax2, 'XTick', 1:5, 'XTickLabel', labels_pc, 'TickLabelInterpreter', 'none');
ylabel(ax2, 'COT Normalizado a 62kg (J/kg/m)');
title(ax2, 'Resultados de run_exo_PC.m', 'Interpreter', 'none');
for i = 1:5
    if ~isnan(cot_pc(i))
        text(ax2, i, cot_pc(i), sprintf('%.3f', cot_pc(i)), ...
            'HorizontalAlignment','center','VerticalAlignment','bottom','FontWeight','bold');
    end
end
style_ax(ax2);
exportgraphics(f2, pdf_file, 'Append', true); close(f2);

%% =========================================================================
% SCRIPT 3: BARRIDO (run_exo_sweep.m)
% =========================================================================
add_title_page_A4(pdf_file, 'SCRIPT 3: BARRIDO DE TIMING Y MAGNITUD (Sweep)');

% Sweep Timing
dirs_time = { sweep_dir, 'pk47p5_Mp0p55';
              root, 'direct_fix2';
              sweep_dir, 'pk52p0_Mp0p55';
              sweep_dir, 'pk54p5_Mp0p55' };
pk_times = [47.5, 49.5, 52.0, 54.5];

% Sweep Mp
dirs_sweep_mp = { sweep_dir, 'pk49p5_Mp0p40';
                  root, 'direct_fix2';
                  sweep_dir, 'pk49p5_Mp0p70';
                  sweep_dir, 'pk49p5_Mp0p85' };
mps_sweep = [0.40, 0.55, 0.70, 0.85];

f3 = create_A4_figure();
tl3 = tiledlayout(f3, 1, 2, 'TileSpacing', 'compact');

% Subplot 1: Timing
ax3a = nexttile(tl3); hold(ax3a,'on');
cot_time = nan(1,4);
for i = 1:4
    R = load_R(fullfile(dirs_time{i,1}, dirs_time{i,2}));
    if ~isempty(R), cot_time(i) = get_norm_cot(R, mass_bio); end
end
plot(ax3a, pk_times, cot_time, '-o', 'Color', cols(1,:), 'MarkerFaceColor', cols(1,:), 'LineWidth', 2);
yline(ax3a, cot_base, '--r', 'Baseline');
xlabel(ax3a, 'Peak Time [% zancada]'); ylabel(ax3a, 'COT Normalizado');
title(ax3a, 'Sweep: Peak Time (Mp = 0.55)');
style_ax(ax3a);

% Subplot 2: Mp
ax3b = nexttile(tl3); hold(ax3b,'on');
cot_sw_mp = nan(1,4);
for i = 1:4
    R = load_R(fullfile(dirs_sweep_mp{i,1}, dirs_sweep_mp{i,2}));
    if ~isempty(R), cot_sw_mp(i) = get_norm_cot(R, mass_bio); end
end
plot(ax3b, mps_sweep, cot_sw_mp, '-s', 'Color', cols(2,:), 'MarkerFaceColor', cols(2,:), 'LineWidth', 2);
yline(ax3b, cot_base, '--r', 'Baseline');
xlabel(ax3b, 'Magnitud Mp [Nm/kg]'); ylabel(ax3b, 'COT Normalizado');
title(ax3b, 'Sweep: Magnitud Mp (Pk = 49.5%)');
style_ax(ax3b);
exportgraphics(f3, pdf_file, 'Append', true); close(f3);

%% =========================================================================
% SCRIPT 4: CONTINUACIÓN (run_exo_continue.m)
% =========================================================================
add_title_page_A4(pdf_file, 'SCRIPT 4: CONTINUACIÓN HASTA Mp=1.15 (Continue)');

dirs_cont = { sweep_dir, 'pk49p5_Mp0p40';
              root, 'direct_fix2';
              sweep_dir, 'pk49p5_Mp0p70';
              sweep_dir, 'pk49p5_Mp0p85';
              cont_dir, 'Mp1p00';
              cont_dir, 'Mp1p15' };
mps_cont = [0.40, 0.55, 0.70, 0.85, 1.00, 1.15];

f4 = create_A4_figure();
tl4 = tiledlayout(f4, 1, 2, 'TileSpacing', 'compact');

% Subplot 1: Reducción COT
ax4a = nexttile(tl4); hold(ax4a,'on');
red_cont = nan(1,6);
for i = 1:6
    R = load_R(fullfile(dirs_cont{i,1}, dirs_cont{i,2}));
    if ~isempty(R)
        cot_val = get_norm_cot(R, mass_bio);
        red_cont(i) = 100 * (cot_base - cot_val) / cot_base;
    end
end
plot(ax4a, mps_cont, red_cont, '-s', 'Color', cols(3,:), 'MarkerFaceColor', cols(3,:), 'LineWidth', 2);
yline(ax4a, 0, '--k');
xlabel(ax4a, 'Magnitud Mp [Nm/kg]'); ylabel(ax4a, 'Reducción de COT [%]');
title(ax4a, 'Continuación: Reducción Metabólica (Pk = 49.5%)');
style_ax(ax4a);

% Subplot 2: Activación Tibialis Anterior
ax4b = nexttile(tl4); hold(ax4b,'on');
tib_cont = nan(1,6);
for i = 1:6
    R = load_R(fullfile(dirs_cont{i,1}, dirs_cont{i,2}));
    if ~isempty(R)
        j = find(contains(R.colheaders.muscles, 'tib_ant_r'), 1);
        if ~isempty(j), tib_cont(i) = mean(R.muscles.a(:,j)); end
    end
end
plot(ax4b, mps_cont, tib_cont, '-^', 'Color', cols(4,:), 'MarkerFaceColor', cols(4,:), 'LineWidth', 2);
xlabel(ax4b, 'Magnitud Mp [Nm/kg]'); ylabel(ax4b, 'Activación media Tibialis Ant.');
title(ax4b, 'Continuación: Esfuerzo del Tibialis Ant.');
style_ax(ax4b);
exportgraphics(f4, pdf_file, 'Append', true); close(f4);

fprintf('\n¡Éxito! El reporte A4 ha sido guardado en:\n%s\n', pdf_file);

%% ================= FUNCIONES LOCALES =================

function f = create_A4_figure()
    % Crea una figura oculta configurada estrictamente para A4 apaisado (Landscape)
    % A4 = 29.7 cm ancho x 21.0 cm alto.
    f = figure('Visible', 'off', 'Color', 'w');
    set(f, 'PaperUnits', 'centimeters');
    set(f, 'PaperSize', [29.7 21.0]); 
    set(f, 'PaperPositionMode', 'manual');
    set(f, 'PaperPosition', [0 0 29.7 21.0]);
    % Tamaño en píxeles aproximado en pantalla para un renderizado nítido
    set(f, 'Position', [100, 100, 1120, 790]); 
end

function add_title_page_A4(pdf_name, title_text)
    % Agrega una carátula A4 al PDF
    f = create_A4_figure();
    ax = axes(f, 'Position', [0 0 1 1], 'Visible', 'off');
    text(ax, 0.5, 0.5, title_text, 'FontSize', 26, 'FontWeight', 'bold', ...
        'HorizontalAlignment', 'center', 'Interpreter', 'none');
    exportgraphics(f, pdf_name, 'Append', true);
    close(f);
end

function R = load_R(folder)
    R = [];
    m = dir(fullfile(folder,'*.mat'));
    if isempty(m), return; end
    [~,i] = max([m.datenum]);
    try
        S = load(fullfile(folder, m(i).name), 'R');
        R = S.R;
    catch
    end
end

function c = get_norm_cot(R, mass_bio)
    c = NaN;
    try
        c_raw = R.metabolics.Bhargava2004.COT(1);
        mass_model = R.misc.body_mass;
        c = c_raw * (mass_model / mass_bio);
    catch
    end
end

function style_ax(ax)
    grid(ax,'on'); box(ax,'off');
    ax.GridAlpha = 0.15; ax.LineWidth = 1.0; ax.TickDir = 'out';
end
%% plot_pasividad_report.m - PDFs: passivity vs open loop and vs baselines.
% Genera dos reportes PDF con paleta académica (Stanford/Harvard):
%   1) pasividad_vs_lazo_abierto.pdf : condiciones PASS vs lazo abierto (+ ref exo on)
%   2) pasividad_vs_baselines.pdf     : condiciones PASS vs normal, exo off y exo on
%
% Muestra los 150 puntos de colocación sobre el eje [0, 100]% sin duplicar la curva.
%
% Uso: plot_pasividad_report

function plot_pasividad_report()
close all; clc;

%% ---------------- 1. CONFIGURACIÓN ----------------
cfg.pathRepo    = 'C:\PredSim';
cfg.res_root    = fullfile(cfg.pathRepo,'exo_project','PredSimResults','test_sebastian_k');
cfg.profile_dir = fullfile(cfg.pathRepo,'exo_project','PredSimResults','torque_KB');
cfg.batch_dir   = fullfile(cfg.res_root,'batch_KB');
cfg.cl_dir      = fullfile(cfg.res_root,'batch_KB_CL2');
cfg.base_dir    = fullfile(cfg.res_root,'baselines');

Kp          = 30;
Bp          = 1;
phase_shift = 0.22;
d_colloc    = 3;
sideIdx     = 1;           % 1 = derecha ('r'), 2 = izquierda ('l')
sufSide     = '_r';
sign_plot   = -1;          % -1 invierte el signo de tau_dev y tau_hum al graficar; usa 1 para signo crudo

metYlim     = [0 4.5];
metUnit     = 'W/kg';

cases = { ...
    'PASS_x3_dev30-1_hum90-3',  'PASS x3 (90,3)'; ...
    'PASS_x5_dev30-1_hum150-5', 'PASS x5 (150,5)' ...
};

pdf_ol = fullfile(cfg.cl_dir,'pasividad_vs_lazo_abierto.pdf');
pdf_bl = fullfile(cfg.cl_dir,'pasividad_vs_baselines.pdf');

%% ---------------- 2. PALETA STANFORD / HARVARD ----------------
pal.cardinal = [140 21 21]/255;     % Stanford Cardinal
pal.crimson  = [165 28 48]/255;     % Harvard Crimson
pal.charcoal = [46 45 41]/255;      % exo on
pal.slate    = [83 86 90]/255;      % exo off / prescrito
pal.stone    = [182 177 169]/255;   % normal
pal.sand     = [210 194 149]/255;   % lazo abierto
pal.ink      = [35 35 35]/255;

applyGlobalStyle(pal);

%% ---------------- 3. CARGA DE DATOS ----------------
Rnm  = tryLoad(fullfile(cfg.base_dir,'without_exo'));
Roff = tryLoad(fullfile(cfg.base_dir,'with_exo_off'));
Ron  = tryLoad(fullfile(cfg.base_dir,'with_exo_on'));
Rol  = tryLoad(fullfile(cfg.batch_dir,sprintf('K%d_B%d',Kp,Bp)));

metNm  = get_met(Rnm);
metOff = get_met(Roff);
metOn  = get_met(Ron);
metOl  = get_met(Rol);

nC = size(cases, 1);
runsCell = cell(1, nC);
allRList = {Rnm; Roff; Ron; Rol};

for i = 1:nC
    fdir = fullfile(cfg.cl_dir, cases{i,1});
    Ri   = tryLoad(fdir);
    runsCell{i} = struct( ...
        'folder', fdir, ...
        'label',  cases{i,2}, ...
        'R',      Ri, ...
        'met',    get_met(Ri) ...
    );
    allRList{size(allRList,1)+1, 1} = Ri; %#ok<AGROW>
end

[px, py] = safeGet(@() getProfileSim(cfg.profile_dir, Kp, Bp, phase_shift));
muscYlim = computeCommonMuscleYlim(allRList, sufSide);
items    = buildPlotItems(sufSide, muscYlim);

ctx = struct( ...
    'pal', pal, 'metYlim', metYlim, 'metUnit', metUnit, ...
    'Rnm', Rnm, 'Roff', Roff, 'Ron', Ron, 'Rol', Rol, ...
    'metNm', metNm, 'metOff', metOff, 'metOn', metOn, 'metOl', metOl, ...
    'runsCell', {runsCell}, 'px', px, 'py', py, ...
    'd_colloc', d_colloc, 'sideIdx', sideIdx, 'sign_plot', sign_plot, ...
    'items', {items} ...
);

%% ---------------- 4. GENERAR LOS 2 PDFs ----------------
exportReportPDF(ctx, 'ol', pdf_ol);
exportReportPDF(ctx, 'bl', pdf_bl);
fprintf('\nReportes generados:\n  - %s\n  - %s\n', pdf_ol, pdf_bl);
end

%% ========================================================================
%% CONSTRUCCIÓN DE REPORTES PDF
%% ========================================================================
function exportReportPDF(ctx, mode, pdfFile)
    if exist(pdfFile,'file'), delete(pdfFile); end

    if strcmp(mode,'ol')
        foot1 = 'Comparación directa frente a lazo abierto (K30, B1) y referencia exo on. Eje Y fijo en [0, 4.5] W/kg.';
        foot2 = 'Porcentajes negativos indican menor mean metabolic cost que la referencia indicada.';
    else
        foot1 = 'Comparación frente a normal, exo off y exo on. Eje Y fijo en [0, 4.5] W/kg.';
        foot2 = 'Porcentajes negativos indican menor mean metabolic cost respecto a exo off y normal.';
    end

    fig = pageMetabolicBars(ctx, mode);
    addFooter(fig, ctx.pal, foot1);
    exportPage(fig, pdfFile, true);

    fig = pageMetabolicPct(ctx, mode);
    addFooter(fig, ctx.pal, foot2);
    exportPage(fig, pdfFile, false);

    nRuns = size(ctx.runsCell, 2);
    for i = 1:nRuns
        fig = pageConditionDetail(ctx, mode, i);
        addFooter(fig, ctx.pal, sprintf('Detalle %s | Eje [0, 100]%% sin duplicar | Misma escala muscular.', ctx.runsCell{i}.label));
        exportPage(fig, pdfFile, false);
    end
end

%% ========================================================================
%% PÁGINA 1: BARRAS DE MEAN METABOLIC COST [0, 4.5] W/kg
%% ========================================================================
function fig = pageMetabolicBars(ctx, mode)
    pal = ctx.pal;
    fig = newPage();
    ax  = axes(fig); hold(ax,'on');

    [passMet, passLabs] = getRunsSummary(ctx);
    nPass = size(passMet, 2);

    if strcmp(mode,'ol')
        vals = [ctx.metOl, ctx.metOn, passMet];
        labs = [{'lazo abierto', 'exo on'}, passLabs];
        cols = [pal.sand; pal.charcoal; repmat(pal.cardinal, nPass, 1)];
        ttl  = 'Mean metabolic cost: condiciones de pasividad vs lazo abierto';
    else
        vals = [ctx.metNm, ctx.metOff, ctx.metOn, passMet];
        labs = [{'normal', 'exo off', 'exo on'}, passLabs];
        cols = [pal.stone; pal.slate; pal.charcoal; repmat(pal.cardinal, nPass, 1)];
        ttl  = 'Mean metabolic cost: condiciones de pasividad vs baselines';
    end

    bh = bar(ax, vals, 0.62, 'FaceColor', 'flat', 'EdgeColor', 'none');
    bh.CData = cols;

    nVals = size(vals, 2);
    for i = 1:nVals
        if ~isnan(vals(i))
            text(ax, i, vals(i) + 0.06, sprintf('%.2f', vals(i)), ...
                'HorizontalAlignment','center', 'VerticalAlignment','bottom', ...
                'FontSize', 8.5, 'FontWeight', 'bold', 'Color', pal.ink);
        end
    end

    set(ax, 'XTick', 1:nVals, 'XTickLabel', labs);
    ylim(ax, ctx.metYlim);
    ylabel(ax, sprintf('Mean metabolic cost (%s)', ctx.metUnit));
    title(ax, ttl, 'FontWeight', 'bold', 'FontSize', 12.5, 'Color', pal.cardinal);
    styleAx(ax); ax.XGrid = 'off';
end

%% ========================================================================
%% PÁGINA 2: CAMBIO PORCENTUAL RELATIVO A REFERENCIAS
%% ========================================================================
function fig = pageMetabolicPct(ctx, mode)
    pal = ctx.pal;
    fig = newPage();
    tl  = tiledlayout(fig, 2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');

    [passVals, passLabs] = getRunsSummary(ctx);
    nPass    = size(passVals, 2);
    passCols = repmat(pal.cardinal, nPass, 1);

    if strcmp(mode,'ol')
        t = title(tl, 'Cambio porcentual en mean metabolic cost (negativo = menor costo)', ...
            'FontWeight', 'bold', 'FontSize', 12.5);
        t.Color = pal.cardinal;

        pctOl = 100 * (passVals - ctx.metOl) / ctx.metOl;
        drawPctPanel(nexttile(tl), pctOl, passLabs, passCols, ...
            sprintf('Relativo a lazo abierto (media = %.2f %s)', ctx.metOl, ctx.metUnit), pal);

        vals2 = [ctx.metOl, passVals];
        labs2 = [{'lazo abierto'}, passLabs];
        cols2 = [pal.sand; passCols];
        pctOn = 100 * (vals2 - ctx.metOn) / ctx.metOn;
        drawPctPanel(nexttile(tl), pctOn, labs2, cols2, ...
            sprintf('Relativo a exo on (media = %.2f %s)', ctx.metOn, ctx.metUnit), pal);
    else
        t = title(tl, 'Cambio porcentual en mean metabolic cost relativo a exo off y normal', ...
            'FontWeight', 'bold', 'FontSize', 12.5);
        t.Color = pal.cardinal;

        allVals = [ctx.metNm, ctx.metOff, ctx.metOn, passVals];
        allLabs = [{'normal', 'exo off', 'exo on'}, passLabs];
        allCols = [pal.stone; pal.slate; pal.charcoal; passCols];
        nAll    = size(allVals, 2);

        idxOff = [1, 3, 4:nAll];
        pctOff = 100 * (allVals(idxOff) - ctx.metOff) / ctx.metOff;
        drawPctPanel(nexttile(tl), pctOff, allLabs(idxOff), allCols(idxOff,:), ...
            sprintf('Relativo a exo off (media = %.2f %s)', ctx.metOff, ctx.metUnit), pal);

        idxNm = [2, 3, 4:nAll];
        pctNm = 100 * (allVals(idxNm) - ctx.metNm) / ctx.metNm;
        drawPctPanel(nexttile(tl), pctNm, allLabs(idxNm), allCols(idxNm,:), ...
            sprintf('Relativo a normal (media = %.2f %s)', ctx.metNm, ctx.metUnit), pal);
    end
end

function drawPctPanel(ax, pct, labs, cols, ttl, pal)
    hold(ax,'on');
    bh = bar(ax, pct, 0.6, 'FaceColor', 'flat', 'EdgeColor', 'none');
    bh.CData = cols;
    yline(ax, 0, '-', 'Color', pal.ink, 'LineWidth', 0.9);

    nPct = size(pct, 2);
    for i = 1:nPct
        if isnan(pct(i)), continue; end
        if pct(i) >= 0
            va = 'bottom'; dy = 0.6;
        else
            va = 'top';    dy = -0.6;
        end
        text(ax, i, pct(i) + dy, sprintf('%+.1f%%', pct(i)), ...
            'HorizontalAlignment', 'center', 'VerticalAlignment', va, ...
            'FontSize', 8.5, 'FontWeight', 'bold', 'Color', pal.ink);
    end

    set(ax, 'XTick', 1:nPct, 'XTickLabel', labs);
    ylim(ax, autoPctYlim(pct));
    ylabel(ax, 'Cambio (%)');
    title(ax, ttl, 'FontWeight', 'bold', 'Color', pal.ink);
    styleAx(ax); ax.XGrid = 'off';
end

%% ========================================================================
%% PÁGINAS DE DETALLE POR CONDICIÓN
%% ========================================================================
function fig = pageConditionDetail(ctx, mode, idx)
    pal = ctx.pal;
    run = ctx.runsCell{idx};
    R   = run.R;

    fig = newPage();
    tl  = tiledlayout(fig, 3, 5, 'TileSpacing', 'compact', 'Padding', 'compact');

    hdr = sprintf('%s  |  Mean metabolic cost: %.2f %s', run.label, run.met, ctx.metUnit);
    if strcmp(mode,'ol') && ~isnan(ctx.metOl)
        hdr = sprintf('%s  |  vs lazo abierto: %+.1f%%', hdr, 100*(run.met-ctx.metOl)/ctx.metOl);
    elseif strcmp(mode,'bl')
        if ~isnan(ctx.metOff)
            hdr = sprintf('%s  |  vs exo off: %+.1f%%', hdr, 100*(run.met-ctx.metOff)/ctx.metOff);
        end
        if ~isnan(ctx.metNm)
            hdr = sprintf('%s  |  vs normal: %+.1f%%', hdr, 100*(run.met-ctx.metNm)/ctx.metNm);
        end
    end
    t = title(tl, hdr, 'FontWeight', 'bold', 'FontSize', 11.5);
    t.Color = pal.cardinal;

    % 1) Torques de exo_cl [0, 100]% sin duplicar
    drawTorquesTile(nexttile(tl), ctx, R);

    % 2) Modulación w_j [0, 100]% sin duplicar
    drawModulationTile(nexttile(tl), ctx, R);

    % 3..11) Cinemática y músculos
    if strcmp(mode,'ol')
        S = { ...
            mk('lazo abierto', ctx.Rol, '--', pal.sand,     1.8), ...
            mk('exo on',       ctx.Ron, ':',  pal.charcoal, 1.8), ...
            mk(run.label,      R,       '-',  pal.cardinal, 2.1) ...
        };
    else
        S = { ...
            mk('normal',  ctx.Rnm,  '-',  pal.stone,    1.7), ...
            mk('exo off', ctx.Roff, '-.', pal.slate,    1.6), ...
            mk('exo on',  ctx.Ron,  ':',  pal.charcoal, 1.8), ...
            mk(run.label, R,        '-',  pal.cardinal, 2.1) ...
        };
    end

    nItems = size(ctx.items, 1);
    for q = 1:nItems
        drawCurveTile(nexttile(tl), ctx.items(q,:), S);
    end

    % 12) Barra de mean metabolic cost [0, 4.5]
    drawMiniMetTile(nexttile(tl), ctx, S);

    % 13) Leyenda
    drawLegendTile(nexttile(tl), pal, S);
end

function drawTorquesTile(ax, ctx, R)
    pal = ctx.pal;
    s   = ctx.sign_plot;
    hold(ax,'on');

    if isfield(R,'exo_cl')
        E = R.exo_cl;
        if isfield(E,'tau_presc')
            [xp, yPresc] = getCollocSingle100XY(E.tau_presc, ctx.d_colloc, ctx.sideIdx);
            if ~isempty(yPresc), plot(ax, xp, yPresc, '--', 'Color', pal.slate, 'LineWidth', 1.3); end
        end
        if isfield(E,'tau_dev')
            [xt, yDev] = getCollocSingle100XY(E.tau_dev, ctx.d_colloc, ctx.sideIdx);
            if ~isempty(yDev), plot(ax, xt, s*yDev, '-.', 'Color', pal.crimson, 'LineWidth', 1.4); end
        end
        if isfield(E,'tau_hum')
            [~, yHum] = getCollocSingle100XY(E.tau_hum, ctx.d_colloc, ctx.sideIdx);
            if ~isempty(yHum), plot(ax, xt, s*yHum, ':', 'Color', pal.ink, 'LineWidth', 1.5); end
        end
        if isfield(E,'tau_total')
            [~, yTot] = getCollocSingle100XY(E.tau_total, ctx.d_colloc, ctx.sideIdx);
            if ~isempty(yTot), plot(ax, xt, yTot, '-', 'Color', pal.cardinal, 'LineWidth', 1.9); end
        end
    elseif ~isempty(ctx.px) && ~isempty(ctx.py)
        plot(ax, ctx.px, ctx.py, '--', 'Color', pal.slate, 'LineWidth', 1.3);
    end

    yline(ax, 0, '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 0.5);
    title(ax, 'Torques exo_cl'); ylabel(ax, 'Torque (Nm)'); xlabel(ax, '% gait cycle');
    xlim(ax, [0 100]); styleAx(ax);
end

function drawModulationTile(ax, ctx, R)
    pal = ctx.pal;
    hold(ax,'on');
    if isfield(R,'exo_cl') && isfield(R.exo_cl,'w')
        [xw, yw] = getCollocSingle100XY(R.exo_cl.w, ctx.d_colloc, ctx.sideIdx);
        if ~isempty(yw)
            plot(ax, xw, yw, '-', 'Color', pal.crimson, 'LineWidth', 1.8);
            ylim(ax, [0 max(1.1, max(yw)*1.1)]);
        end
    end
    title(ax, 'Modulación w_j'); ylabel(ax, 'w (-)'); xlabel(ax, '% gait cycle');
    xlim(ax, [0 100]); styleAx(ax);
end

function drawCurveTile(ax, it, S)
    hold(ax,'on');
    nS = size(S, 2);
    for i = 1:nS
        [x,y] = safeGet(@() it{3}(S{i}.R));
        if ~isempty(y)
            plot(ax, x, y, S{i}.ls, 'Color', S{i}.c, 'LineWidth', S{i}.lw);
        end
    end
    title(ax, it{1}); ylabel(ax, it{2}); xlabel(ax, '% gait cycle');
    xlim(ax, [0 100]);
    if ~isempty(it{4}), ylim(ax, it{4}); end
    styleAx(ax);
end

function drawMiniMetTile(ax, ctx, S)
    pal = ctx.pal;
    hold(ax,'on');
    n = size(S, 2);
    v = nan(1,n); cols = zeros(n,3); labs = cell(1,n);
    for i = 1:n
        v(i) = get_met(S{i}.R);
        cols(i,:) = S{i}.c;
        labs{i} = S{i}.lab;
    end
    bh = bar(ax, v, 0.65, 'FaceColor', 'flat', 'EdgeColor', 'none');
    bh.CData = cols;
    for i = 1:n
        if ~isnan(v(i))
            text(ax, i, v(i) + 0.08, sprintf('%.2f', v(i)), ...
                'HorizontalAlignment','center', 'VerticalAlignment','bottom', ...
                'FontSize', 7.5, 'Color', pal.ink);
        end
    end
    set(ax, 'XTick', 1:n, 'XTickLabel', labs, 'XTickLabelRotation', 25, 'TickLabelInterpreter', 'none');
    ylim(ax, ctx.metYlim);
    ylabel(ax, ctx.metUnit);
    title(ax, 'Mean metabolic cost');
    styleAx(ax); ax.XGrid = 'off';
end

function drawLegendTile(ax, pal, S)
    hold(ax,'on'); axis(ax,'off');
    n = size(S, 2);
    h1 = gobjects(1,n); l1 = cell(1,n);
    for i = 1:n
        h1(i) = plot(ax, nan, nan, S{i}.ls, 'Color', S{i}.c, 'LineWidth', S{i}.lw);
        l1{i} = S{i}.lab;
    end
    h2(1) = plot(ax, nan, nan, '--', 'Color', pal.slate,    'LineWidth', 1.3);
    h2(2) = plot(ax, nan, nan, '-.', 'Color', pal.crimson,  'LineWidth', 1.4);
    h2(3) = plot(ax, nan, nan, ':',  'Color', pal.ink,      'LineWidth', 1.5);
    h2(4) = plot(ax, nan, nan, '-',  'Color', pal.cardinal, 'LineWidth', 1.9);
    l2 = {'tau_presc', 'tau_dev', 'tau_hum', 'tau_total'};
    legend(ax, [h1 h2], [l1 l2], 'Location', 'northwest', 'Box', 'off', ...
        'FontSize', 7.8, 'Interpreter', 'none');
end

%% ========================================================================
%% HELPERS DE ESTILO, ESCALAS Y DATOS
%% ========================================================================
function [mets, labs] = getRunsSummary(ctx)
    n = size(ctx.runsCell, 2);
    mets = nan(1, n);
    labs = cell(1, n);
    for i = 1:n
        mets(i) = ctx.runsCell{i}.met;
        labs{i} = ctx.runsCell{i}.label;
    end
end

function applyGlobalStyle(pal)
    set(groot, ...
        'defaultAxesFontName', 'Helvetica', ...
        'defaultTextFontName', 'Helvetica', ...
        'defaultAxesFontSize', 8.5, ...
        'defaultAxesBox', 'off', ...
        'defaultAxesTickDir', 'out', ...
        'defaultLineLineWidth', 1.5, ...
        'defaultAxesXColor', pal.ink, ...
        'defaultAxesYColor', pal.ink);
end

function fig = newPage()
    fig = figure('Units','centimeters','Position',[0 0 29.7 21], ...
        'PaperPositionMode','auto','Color','w','Visible','off');
end

function exportPage(fig, file, isFirst)
    if isFirst
        exportgraphics(fig, file, 'ContentType', 'vector');
    else
        exportgraphics(fig, file, 'ContentType', 'vector', 'Append', true);
    end
    close(fig);
end

function addFooter(fig, pal, txt)
    tl = findall(fig,'Type','tiledlayout');
    if ~isempty(tl), tl(1).OuterPosition = [0 0.075 1 0.925]; end
    annotation(fig,'textbox',[0.04 0.005 0.92 0.06],'String',txt,'EdgeColor','none', ...
        'FontSize',7.8,'Color',pal.slate,'VerticalAlignment','bottom','FitBoxToText','off');
end

function styleAx(ax)
    ax.Box = 'off'; ax.TickDir = 'out'; ax.LineWidth = 0.8;
    ax.GridColor = [0.35 0.35 0.35]; ax.GridAlpha = 0.14; ax.Layer = 'bottom';
    grid(ax,'on');
end

function lim = autoPctYlim(v)
    lo = min([v(:); 0], [], 'omitnan');
    hi = max([v(:); 0], [], 'omitnan');
    step = 5;
    lim = [step*floor((lo - 4)/step), step*ceil((hi + 4)/step)];
    if lim(1) == lim(2), lim = [-10 10]; end
end

function muscYlim = computeCommonMuscleYlim(allR, sufSide)
    musc = {'soleus','med_gas','tib_ant','rect_fem','vas_lat','glut_max2'};
    mmax = 0;
    nR = size(allR, 1);
    nM = size(musc, 2);
    for i = 1:nR
        if isempty(allR{i}), continue; end
        for m = 1:nM
            [~,y] = safeGet(@() getMuscle(allR{i}, [musc{m} sufSide], 'a'));
            if ~isempty(y), mmax = max(mmax, max(y(:), [], 'omitnan')); end
        end
    end
    if mmax <= 0
        muscYlim = [0 1];
    else
        top = min(1.0, max(0.2, 0.2 * ceil(mmax / 0.2 - 1e-9)));
        muscYlim = [0 top];
    end
end

function items = buildPlotItems(sufSide, muscYlim)
    items = { ...
        'Ankle angle',          'Angle (deg)',    @(R) getQ(R,['ankle_angle' sufSide]),       []; ...
        'Knee angle',           'Angle (deg)',    @(R) getQ(R,['knee_angle' sufSide]),        []; ...
        'Hip flexion',          'Angle (deg)',    @(R) getQ(R,['hip_flexion' sufSide]),       []; ...
        'Soleus',               'Activation (-)', @(R) getMuscle(R,['soleus' sufSide],'a'),   muscYlim; ...
        'Medial gastrocnemius', 'Activation (-)', @(R) getMuscle(R,['med_gas' sufSide],'a'),  muscYlim; ...
        'Tibialis anterior',    'Activation (-)', @(R) getMuscle(R,['tib_ant' sufSide],'a'),  muscYlim; ...
        'Rectus femoris',       'Activation (-)', @(R) getMuscle(R,['rect_fem' sufSide],'a'), muscYlim; ...
        'Vastus lateralis',     'Activation (-)', @(R) getMuscle(R,['vas_lat' sufSide],'a'),  muscYlim; ...
        'Gluteus maximus',      'Activation (-)', @(R) getMuscle(R,['glut_max2' sufSide],'a'),muscYlim ...
    };
end

function s = mk(lab, R, ls, c, lw)
    s = struct('lab', lab, 'R', R, 'ls', ls, 'c', c, 'lw', lw);
end

function [x,y] = safeGet(fh)
    try, [x,y] = fh(); catch, x = []; y = []; end
end

function R = tryLoad(folder)
    R = [];
    try, R = load_R(folder); catch ME, warning('%s', ME.message); end
end

function R = load_R(folder)
    files = dir(fullfile(folder,'*.mat'));
    if isempty(files), error('No hay MAT en %s', folder); end
    [~,order] = sort([files.datenum],'descend');
    for i = order
        data = load(fullfile(folder,files(i).name),'R');
        if isfield(data,'R'), R = data.R; return; end
    end
    error('No se encontro R en %s', folder);
end

function m = get_met(R)
    m = NaN;
    if isempty(R), return; end
    try, Bh = R.metabolics.Bhargava2004; catch, return; end
    if isfield(Bh,'Edot_gait')
        m = mean(Bh.Edot_gait(:),'omitnan');
    elseif isfield(Bh,'Edot_int')
        m = mean(Bh.Edot_int(:),'omitnan');
    end
end

function [x,y] = getQ(R, name)
    x = []; y = [];
    try, names = R.colheaders.coordinates; catch, names = R.kinematics.coordinate_names; end
    i = find(strcmp(names,name),1);
    if isempty(i), return; end
    y = R.kinematics.Qs(:,i);
    x = linspace(0,100,size(y,1))';
end

function [x,y] = getMuscle(R, name, field)
    x = []; y = [];
    try, names = R.colheaders.muscles; catch, names = R.model_info.muscle_info.muscle_names; end
    i = find(strcmp(names,name),1);
    if isempty(i), return; end
    y = R.muscles.(field)(:,i);
    x = linspace(0,100,size(y,1))';
end

function [x,y] = getProfileSim(profile_dir, K, B, phase_shift)
    f = fullfile(profile_dir,sprintf('Torque_K%d_B%d.mat',K,B));
    P = load(f,'phaseGrid','Torque_out_cycle');
    x = linspace(0,100,201)';
    y = interp1(P.phaseGrid(:),P.Torque_out_cycle(:),mod(x/100+phase_shift,1),'linear');
end

function [x,y] = getCollocSingle100XY(A, d_colloc, sideIdx)
    x = []; y = [];
    if isempty(A) || size(A,1) < sideIdx || d_colloc ~= 3, return; end
    N = size(A,2)/d_colloc;
    tau = [0.1550510257 0.6449489743 1.0];
    Ah = ((0:N-1)' + tau)/N;
    x = reshape(Ah',[],1)*100;       % 0 a 100% sin duplicar la curva
    y = A(sideIdx,:)';
end
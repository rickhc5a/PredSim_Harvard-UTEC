%% plot_exo_cl_vs_ol.m - PDFs: closed loop vs open loop vs baselines.
% Genera 3 PDF (paleta cardenal / gris, estilo academico):
%   1) resultados_OL_vs_baselines.pdf : lazo ABIERTO (K,B) vs normal, exo off, exo on
%   2) resultados_CL_vs_OL.pdf        : lazo CERRADO vs lazo ABIERTO (mismos K,B)
%                                       + referencia exo on (= K=0, B=0)
%   3) resultados_CL_vs_baselines.pdf : lazo CERRADO vs normal, exo off, exo on
%
% "exo on" = exo con el torque prescrito solo (sin terminos K ni B), es decir K=0, B=0.
%
% Estructura de cada PDF:
%   p.1  Mean metabolic cost (barras, eje y 0-4.5)
%   p.2  Change in mean metabolic cost [%]
%   p.3+ Una pagina por (K,B): torque, cinematica, 6 musculos (misma escala),
%        costo metabolico y leyenda
%
% Requiere MATLAB R2020a+. Uso:  plot_exo_report

function plot_exo_report()
close all; clc;

%% ---------------- CONFIG ----------------
cfg.pathRepo    = 'C:\PredSim';
cfg.res_root    = fullfile(cfg.pathRepo,'exo_project','PredSimResults','test_sebastian_k');
cfg.profile_dir = fullfile(cfg.pathRepo,'exo_project','PredSimResults','torque_KB');
cfg.ol_dir      = fullfile(cfg.res_root,'batch_KB');       % lazo abierto
cfg.cl_dir      = fullfile(cfg.res_root,'batch_KB_CL');    % lazo cerrado
nominal_dir     = fullfile(cfg.res_root,'baselines','with_exo_on');

K_values = [30 150 2000];
B_values = [1 5 20];
side     = 'r';
sign_cl  = +1;          % igual que en run_exo_cl_batch
phase_shift = 0.22;     % igual que en ankleExoCustom
d_colloc = 3;           % puntos Radau por intervalo

metYlim = [0 4.5];      % eje y del costo metabolico
metUnit = 'W/kg';

pdfs.obl = fullfile(cfg.cl_dir,'resultados_OL_vs_baselines.pdf');
pdfs.ol  = fullfile(cfg.cl_dir,'resultados_CL_vs_OL.pdf');
pdfs.bl  = fullfile(cfg.cl_dir,'resultados_CL_vs_baselines.pdf');

%% ---------------- PALETA (Stanford) ----------------
pal.cardinal = [140 21 21]/255;     % lazo cerrado
pal.sky      = [66 152 181]/255;    % lazo abierto
pal.black    = [46 45 41]/255;      % exo on
pal.coolgrey = [83 86 90]/255;      % exo off
pal.stone    = [182 177 169]/255;   % normal

set(groot,'defaultAxesFontName','Helvetica','defaultTextFontName','Helvetica', ...
    'defaultAxesFontSize',9,'defaultAxesBox','off','defaultAxesTickDir','out', ...
    'defaultLineLineWidth',1.5);

sufR = ['_' side];
nK = numel(K_values); nB = numel(B_values);
if ~exist(cfg.cl_dir,'dir'), mkdir(cfg.cl_dir); end

%% ---------------- CARGA ----------------
Rnm  = tryLoad(fullfile(cfg.res_root,'baselines','without_exo'));
Roff = tryLoad(fullfile(cfg.res_root,'baselines','with_exo_off'));
Ron  = tryLoad(fullfile(cfg.res_root,'baselines','with_exo_on'));
metNm = get_met(Rnm); metOff = get_met(Roff); metOn = get_met(Ron);

Rol = cell(nK,nB); Rcl = cell(nK,nB);
metOL = nan(nK,nB); metCL = nan(nK,nB);
for k = 1:nK
    for b = 1:nB
        Rol{k,b} = tryLoad(fullfile(cfg.ol_dir,sprintf('K%d_B%d',K_values(k),B_values(b))));
        Rcl{k,b} = tryLoad(fullfile(cfg.cl_dir,sprintf('CL_K%d_B%d',K_values(k),B_values(b))));
        metOL(k,b) = get_met(Rol{k,b});
        metCL(k,b) = get_met(Rcl{k,b});
    end
end
dCLOL = 100*(metCL - metOL)./metOL;

fprintf('\nMean metabolic cost [%s]: normal %.3f | exo off %.3f | exo on (K=B=0) %.3f\n', ...
    metUnit,metNm,metOff,metOn);
disp(array2table([repelem(K_values(:),nB) repmat(B_values(:),nK,1) ...
    reshape(metOL',[],1) reshape(metCL',[],1) reshape(dCLOL',[],1)], ...
    'VariableNames',{'K','B','Met_OL','Met_CL','CLvsOL_pct'}));
if any([metNm metOff metOn metOL(:)' metCL(:)'] > metYlim(2))
    warning('Hay valores por encima de %.1f %s: las barras se cortan. Ajusta metYlim.',metYlim(2),metUnit);
end

%% ---------------- CORRECCION dT (solo lazo cerrado) ----------------
dT = cell(nK,nB);
try
    nomf = find_mat_with(nominal_dir,'q_col_opt_unsc');
    Sn = load(nomf,'q_col_opt_unsc','qdot_col_opt_unsc','model_info');
    ci = Sn.model_info.ExtFunIO.coordi;
    idxA = [ci.ankle_angle_r, ci.ankle_angle_l];
    th_nom = Sn.q_col_opt_unsc.rad(:,idxA)';
    om_nom = Sn.qdot_col_opt_unsc.rad(:,idxA)';
    for k = 1:nK
        for b = 1:nB
            try
                fcl = find_mat_with(fullfile(cfg.cl_dir,sprintf('CL_K%d_B%d',K_values(k),B_values(b))), ...
                    'q_col_opt_unsc');
                Sc = load(fcl,'q_col_opt_unsc','qdot_col_opt_unsc');
                th = Sc.q_col_opt_unsc.rad(:,idxA)';
                om = Sc.qdot_col_opt_unsc.rad(:,idxA)';
                dT{k,b} = sign_cl*(K_values(k)*(th-th_nom) + B_values(b)*(om-om_nom));
            catch ME
                warning('dT K%d_B%d: %s',K_values(k),B_values(b),ME.message);
            end
        end
    end
catch ME
    warning('No se pudo calcular dT: %s',ME.message);
end

%% ---------------- ESCALA COMUN DE MUSCULOS ----------------
musc = {'soleus','med_gas','tib_ant','rect_fem','vas_lat','glut_max2'};
mmax = 0;
allR = [{Rnm}; {Roff}; {Ron}; Rol(:); Rcl(:)];
for i = 1:numel(allR)
    if isempty(allR{i}), continue; end
    for m = 1:numel(musc)
        try
            [~,y] = getMuscle(allR{i},[musc{m} sufR],'a');
            mmax = max([mmax; y(:)]);
        catch
        end
    end
end
if mmax <= 0, muscYlim = [0 1]; else, muscYlim = [0 min(1,ceil(mmax*10-1e-9)/10)]; end
fprintf('Eje y de activaciones (todos los musculos, los 3 PDF): [%.1f %.1f]  (max = %.3f)\n',muscYlim,mmax);

%% ---------------- CONTEXTO ----------------
items = { ...
    'Ankle angle',              'Angle (deg)',    @(R) getQ(R,['ankle_angle' sufR]),       []; ...
    'Knee angle',               'Angle (deg)',    @(R) getQ(R,['knee_angle' sufR]),        []; ...
    'Hip flexion',              'Angle (deg)',    @(R) getQ(R,['hip_flexion' sufR]),       []; ...
    'Soleus',                   'Activation (-)', @(R) getMuscle(R,['soleus' sufR],'a'),   muscYlim; ...
    'Medial gastrocnemius',     'Activation (-)', @(R) getMuscle(R,['med_gas' sufR],'a'),  muscYlim; ...
    'Tibialis anterior',        'Activation (-)', @(R) getMuscle(R,['tib_ant' sufR],'a'),  muscYlim; ...
    'Rectus femoris',           'Activation (-)', @(R) getMuscle(R,['rect_fem' sufR],'a'), muscYlim; ...
    'Vastus lateralis',         'Activation (-)', @(R) getMuscle(R,['vas_lat' sufR],'a'),  muscYlim; ...
    'Gluteus maximus',          'Activation (-)', @(R) getMuscle(R,['glut_max2' sufR],'a'),muscYlim};

pairLab = cell(1,nK*nB);
for k = 1:nK
    for b = 1:nB
        pairLab{(k-1)*nB+b} = sprintf('K=%d\\newlineB=%d',K_values(k),B_values(b));
    end
end

ctx.cfg = cfg; ctx.pal = pal; ctx.K_values = K_values; ctx.B_values = B_values;
ctx.nK = nK; ctx.nB = nB; ctx.metYlim = metYlim; ctx.metUnit = metUnit;
ctx.Rnm = Rnm; ctx.Roff = Roff; ctx.Ron = Ron; ctx.Rol = Rol; ctx.Rcl = Rcl;
ctx.metNm = metNm; ctx.metOff = metOff; ctx.metOn = metOn;
ctx.metOL = metOL; ctx.metCL = metCL; ctx.dCLOL = dCLOL;
ctx.dT = dT; ctx.items = items; ctx.pairLab = pairLab;
ctx.phase_shift = phase_shift; ctx.d_colloc = d_colloc;

%% ---------------- GENERAR PDFs ----------------
buildPDF(ctx,'obl',pdfs.obl);
buildPDF(ctx,'ol', pdfs.ol);
buildPDF(ctx,'bl', pdfs.bl);
fprintf('\nListo.\n');

end % plot_exo_report

%% ===================== PDF =====================
% Modos:  'obl' = lazo abierto vs baselines
%         'ol'  = lazo cerrado vs lazo abierto (+ exo on como K=B=0)
%         'bl'  = lazo cerrado vs baselines

function buildPDF(ctx,mode,pdfFile)
    if exist(pdfFile,'file'), delete(pdfFile); end
    first = true;
    exportPage(pageMetabolic(ctx,mode),pdfFile,first); first = false;
    exportPage(pagePercent(ctx,mode),pdfFile,first);
    for k = 1:ctx.nK
        for b = 1:ctx.nB
            exportPage(pageRun(ctx,mode,k,b),pdfFile,first);
        end
    end
    fprintf('PDF guardado: %s\n',pdfFile);
end

function exportPage(fig,file,isFirst)
    if isFirst
        exportgraphics(fig,file,'ContentType','vector');
    else
        exportgraphics(fig,file,'ContentType','vector','Append',true);
    end
    close(fig);
end

function fig = newPage()
    fig = figure('Units','centimeters','Position',[0 0 29.7 21], ...
        'PaperPositionMode','auto','Color','w','Visible','off');
end

function rs = runSet(ctx,mode)
    % Conjunto de corridas 9 (K,B) usado en los modos con baselines
    if strcmp(mode,'obl')
        rs.met = ctx.metOL; rs.R = ctx.Rol; rs.c = ctx.pal.sky;      rs.lab = 'open loop';   rs.ls = '--';
    else
        rs.met = ctx.metCL; rs.R = ctx.Rcl; rs.c = ctx.pal.cardinal; rs.lab = 'closed loop'; rs.ls = '-';
    end
    rs.vec = reshape(rs.met',[],1)';
end

function [vals,names,cols] = allSet(ctx,mode)
    rs = runSet(ctx,mode);
    vals  = [ctx.metNm ctx.metOff ctx.metOn rs.vec];
    names = [{'normal','exo off','exo on'}, ctx.pairLab];
    cols  = [ctx.pal.stone; ctx.pal.coolgrey; ctx.pal.black; repmat(rs.c,ctx.nK*ctx.nB,1)];
end

%% ===================== PAGINAS =====================

function fig = pageMetabolic(ctx,mode)
    pal = ctx.pal; nPair = ctx.nK*ctx.nB;
    fig = newPage();
    ax = axes(fig); hold(ax,'on');
    if strcmp(mode,'ol')
        Y = [reshape(ctx.metOL',[],1) reshape(ctx.metCL',[],1)];
        bh = bar(ax,Y,'grouped');
        bh(1).FaceColor = pal.sky;      bh(1).EdgeColor = 'none';
        bh(2).FaceColor = pal.cardinal; bh(2).EdgeColor = 'none';
        for j = 1:2
            for i = 1:nPair
                if ~isnan(Y(i,j))
                    text(ax,bh(j).XEndPoints(i),Y(i,j),sprintf('%.2f',Y(i,j)), ...
                        'HorizontalAlignment','center','VerticalAlignment','bottom','FontSize',8);
                end
            end
        end
        yline(ax,ctx.metOn,'-.',sprintf('exo on (K = B = 0): %.2f',ctx.metOn),'Color',pal.black, ...
            'LineWidth',1.4,'LabelHorizontalAlignment','left','LabelVerticalAlignment','top');
        xline(ax,ctx.nB+0.5,':','Color',[0.6 0.6 0.6]);
        xline(ax,2*ctx.nB+0.5,':','Color',[0.6 0.6 0.6]);
        set(ax,'XTick',1:nPair,'XTickLabel',ctx.pairLab);
        legend(ax,bh,{'open loop','closed loop'},'Location','northeastoutside','Box','off');
        ttl = 'Mean metabolic cost: closed loop vs open loop (same K and B)';
    else
        [v,names,cols] = allSet(ctx,mode);
        bh = bar(ax,v,0.7,'FaceColor','flat','EdgeColor','none'); bh.CData = cols;
        for i = 1:numel(v)
            if ~isnan(v(i))
                text(ax,i,v(i),sprintf('%.2f',v(i)),'HorizontalAlignment','center', ...
                    'VerticalAlignment','bottom','FontSize',8);
            end
        end
        xline(ax,3.5,':','Color',[0.5 0.5 0.5]);
        xline(ax,3+ctx.nB+0.5,':','Color',[0.7 0.7 0.7]);
        xline(ax,3+2*ctx.nB+0.5,':','Color',[0.7 0.7 0.7]);
        set(ax,'XTick',1:numel(v),'XTickLabel',names);
        if strcmp(mode,'obl')
            ttl = 'Mean metabolic cost: baselines and open-loop runs';
        else
            ttl = 'Mean metabolic cost: baselines and closed-loop runs';
        end
    end
    ylim(ax,ctx.metYlim);
    ylabel(ax,sprintf('Mean metabolic cost (%s)',ctx.metUnit));
    styleAx(ax); ax.XGrid = 'off';
    title(ax,ttl,'FontWeight','bold','FontSize',13,'Color',pal.cardinal);
end

function fig = pagePercent(ctx,mode)
    pal = ctx.pal; nPair = ctx.nK*ctx.nB;
    fig = newPage();
    tl = tiledlayout(fig,2,1,'TileSpacing','compact','Padding','compact');
    if strcmp(mode,'ol')
        t = title(tl,'Change in mean metabolic cost (negative = lower than the reference)', ...
            'FontWeight','bold','FontSize',13);
        t.Color = pal.cardinal;
        % arriba: CL relativo a OL
        ax = nexttile(tl);
        v = reshape(ctx.dCLOL',[],1)';
        drawPct(ax,v,ctx.pairLab,repmat(pal.cardinal,nPair,1), ...
            'Closed loop relative to open loop (same K and B)',padLim(v));
        % abajo: OL y CL relativos a exo on (K=B=0)
        ax = nexttile(tl);
        vOL = 100*(reshape(ctx.metOL',[],1) - ctx.metOn)/ctx.metOn;
        vCL = 100*(reshape(ctx.metCL',[],1) - ctx.metOn)/ctx.metOn;
        drawPctGrouped(ax,[vOL vCL],ctx.pairLab,pal.sky,pal.cardinal, ...
            sprintf('Relative to exo on (K = B = 0, mean = %.2f %s)',ctx.metOn,ctx.metUnit), ...
            padLim([vOL;vCL]));
    else
        t = title(tl,'Change in mean metabolic cost (negative = lower than the reference)', ...
            'FontWeight','bold','FontSize',13);
        t.Color = pal.cardinal;
        [allv,names,cols] = allSet(ctx,mode);
        refs = [2 1]; refNames = {'exo off','normal'};
        vals = cell(1,2); keep = cell(1,2); acc = [];
        for r = 1:2
            keep{r} = setdiff(1:numel(allv),refs(r));
            vals{r} = 100*(allv(keep{r}) - allv(refs(r)))/allv(refs(r));
            acc = [acc vals{r}]; %#ok<AGROW>
        end
        lim = padLim(acc);
        for r = 1:2
            ax = nexttile(tl);
            drawPct(ax,vals{r},names(keep{r}),cols(keep{r},:), ...
                sprintf('Relative to "%s"  (mean = %.2f %s)',refNames{r},allv(refs(r)),ctx.metUnit),lim);
        end
    end
end

function drawPct(ax,vals,labels,cols,ttl,ylimv)
    hold(ax,'on');
    bh = bar(ax,vals,0.7,'FaceColor','flat','EdgeColor','none'); bh.CData = cols;
    yline(ax,0,'-','Color',[0.15 0.15 0.15],'LineWidth',0.8);
    for i = 1:numel(vals)
        if isnan(vals(i)), continue; end
        if vals(i) >= 0, va = 'bottom'; else, va = 'top'; end
        text(ax,i,vals(i),sprintf('%+.1f%%',vals(i)),'HorizontalAlignment','center', ...
            'VerticalAlignment',va,'FontSize',8,'FontWeight','bold');
    end
    set(ax,'XTick',1:numel(vals),'XTickLabel',labels);
    ylim(ax,ylimv); ylabel(ax,'Change (%)');
    title(ax,ttl,'FontWeight','bold');
    styleAx(ax); ax.XGrid = 'off';
end

function drawPctGrouped(ax,V,labels,c1,c2,ttl,ylimv)
    hold(ax,'on');
    bh = bar(ax,V,'grouped');
    bh(1).FaceColor = c1; bh(1).EdgeColor = 'none';
    bh(2).FaceColor = c2; bh(2).EdgeColor = 'none';
    yline(ax,0,'-','Color',[0.15 0.15 0.15],'LineWidth',0.8);
    for j = 1:2
        for i = 1:size(V,1)
            if isnan(V(i,j)), continue; end
            if V(i,j) >= 0, va = 'bottom'; else, va = 'top'; end
            text(ax,bh(j).XEndPoints(i),V(i,j),sprintf('%+.1f%%',V(i,j)),'HorizontalAlignment','center', ...
                'VerticalAlignment',va,'FontSize',7,'FontWeight','bold');
        end
    end
    set(ax,'XTick',1:size(V,1),'XTickLabel',labels);
    ylim(ax,ylimv); ylabel(ax,'Change (%)');
    title(ax,ttl,'FontWeight','bold');
    legend(ax,bh,{'open loop','closed loop'},'Location','northeastoutside','Box','off');
    styleAx(ax); ax.XGrid = 'off';
end

function lim = padLim(v)
    lo = min([v(:);0],[],'omitnan'); hi = max([v(:);0],[],'omitnan');
    pad = 0.2*max(hi-lo,1);
    lim = [lo-pad hi+pad];
end

function fig = pageRun(ctx,mode,k,b)
    S = seriesFor(ctx,mode,k,b);
    fig = newPage();
    tl = tiledlayout(fig,3,4,'TileSpacing','compact','Padding','compact');
    u = ctx.metUnit;
    switch mode
        case 'ol'
            mo = ctx.metOL(k,b); mc = ctx.metCL(k,b); me = ctx.metOn;
            l2 = sprintf('Mean metabolic cost:  open loop %.2f  |  closed loop %.2f  |  exo on (K=B=0) %.2f  %s', ...
                mo,mc,me,u);
            l3 = sprintf('Closed vs open %+.1f%%   |   open vs exo on %+.1f%%   |   closed vs exo on %+.1f%%', ...
                100*(mc-mo)/mo,100*(mo-me)/me,100*(mc-me)/me);
        otherwise
            rs = runSet(ctx,mode);
            mr = rs.met(k,b);
            l2 = sprintf('Mean metabolic cost, %s: %.2f %s',rs.lab,mr,u);
            l3 = sprintf('vs exo off %+.1f%%   |   vs normal %+.1f%%   |   vs exo on %+.1f%%', ...
                100*(mr-ctx.metOff)/ctx.metOff,100*(mr-ctx.metNm)/ctx.metNm,100*(mr-ctx.metOn)/ctx.metOn);
    end
    t = title(tl,{sprintf('K = %d,   B = %d',ctx.K_values(k),ctx.B_values(b)),l2,l3}, ...
        'FontWeight','bold','FontSize',12);
    t.Color = ctx.pal.cardinal;

    drawTorque(ctx,nexttile(tl),mode,k,b);
    order = {1,2,3,4,5,6,'met',7,8,9,'leg'};
    for q = 1:numel(order)
        ax = nexttile(tl); o = order{q};
        if ischar(o)
            if strcmp(o,'met'), drawMetTile(ctx,ax,S); else, drawLegendTile(ctx,ax,S,mode); end
        else
            drawItem(ax,ctx.items(o,:),S);
        end
    end
end

function S = seriesFor(ctx,mode,k,b)
    p = ctx.pal;
    switch mode
        case 'ol'
            S = {mk('exo on (K=B=0)',ctx.Ron,':',p.black,2.0), ...
                 mk('open loop',ctx.Rol{k,b},'--',p.sky,1.8), ...
                 mk('closed loop',ctx.Rcl{k,b},'-',p.cardinal,2.0)};
        otherwise
            rs = runSet(ctx,mode);
            S = {mk('normal',ctx.Rnm,'-',p.stone,1.8), ...
                 mk('exo off',ctx.Roff,'-.',p.coolgrey,1.6), ...
                 mk('exo on',ctx.Ron,':',p.black,2.0), ...
                 mk(rs.lab,rs.R{k,b},rs.ls,rs.c,2.0)};
    end
end

function s = mk(lab,R,ls,c,lw)
    s.lab = lab; s.R = R; s.ls = ls; s.c = c; s.lw = lw;
end

%% ===================== TILES =====================

function drawItem(ax,it,S)
    hold(ax,'on');
    for i = 1:numel(S)
        [x,y] = safeGet(@() it{3}(S{i}.R));
        if ~isempty(y), plot(ax,x,y,S{i}.ls,'Color',S{i}.c,'LineWidth',S{i}.lw); end
    end
    title(ax,it{1}); ylabel(ax,it{2}); xlabel(ax,'% gait cycle'); xlim(ax,[0 100]);
    if ~isempty(it{4}), ylim(ax,it{4}); end
    styleAx(ax);
end

function drawTorque(ctx,ax,mode,k,b)
    hold(ax,'on');
    [x,y] = safeGet(@() getProfileSim(ctx.cfg.profile_dir,ctx.K_values(k),ctx.B_values(b),ctx.phase_shift));
    if ~isempty(y), plot(ax,x,y,'--','Color',ctx.pal.black,'LineWidth',1.6); end
    if strcmp(mode,'obl')
        title(ax,'Exo torque: applied profile P(t)');
    else
        [x,y] = safeGet(@() getDTxy(ctx.dT{k,b},ctx.d_colloc));
        if ~isempty(y), plot(ax,x,y,'-','Color',ctx.pal.cardinal,'LineWidth',1.8); end
        title(ax,'Exo torque: P(t) dashed, \DeltaT solid');
    end
    yline(ax,0,'-','Color',[0.6 0.6 0.6],'LineWidth',0.5);
    ylabel(ax,'Torque (Nm)'); xlabel(ax,'% gait cycle'); xlim(ax,[0 100]);
    styleAx(ax);
end

function drawMetTile(ctx,ax,S)
    hold(ax,'on');
    n = numel(S); v = nan(1,n); cols = zeros(n,3); labs = cell(1,n);
    for i = 1:n
        v(i) = get_met(S{i}.R); cols(i,:) = S{i}.c; labs{i} = S{i}.lab;
    end
    bh = bar(ax,v,0.65,'FaceColor','flat','EdgeColor','none'); bh.CData = cols;
    for i = 1:n
        if ~isnan(v(i))
            text(ax,i,v(i),sprintf('%.2f',v(i)),'HorizontalAlignment','center', ...
                'VerticalAlignment','bottom','FontSize',8);
        end
    end
    set(ax,'XTick',1:n,'XTickLabel',labs,'XTickLabelRotation',30,'TickLabelInterpreter','none');
    ylim(ax,ctx.metYlim); ylabel(ax,ctx.metUnit); title(ax,'Mean metabolic cost');
    styleAx(ax); ax.XGrid = 'off';
end

function drawLegendTile(ctx,ax,S,mode)
    hold(ax,'on');
    h = gobjects(1,numel(S)); l = cell(1,numel(S));
    for i = 1:numel(S)
        h(i) = plot(ax,nan,nan,S{i}.ls,'Color',S{i}.c,'LineWidth',S{i}.lw);
        l{i} = S{i}.lab;
    end
    axis(ax,'off');
    legend(ax,h,l,'Location','northwest','Box','off','FontSize',10,'Interpreter','none');
    if strcmp(mode,'obl')
        note = {'Torque panel:','dashed = applied profile P(t)'};
    else
        note = {'Torque panel:','dashed = applied profile P(t)', ...
            'solid red = closed-loop correction \DeltaT'};
    end
    text(ax,0.02,0.30,note,'Units','normalized','FontSize',8,'Color',ctx.pal.coolgrey, ...
        'VerticalAlignment','top');
end

function styleAx(ax)
    ax.Box = 'off'; ax.TickDir = 'out'; ax.LineWidth = 0.8;
    ax.XColor = [0.2 0.2 0.2]; ax.YColor = [0.2 0.2 0.2];
    ax.GridColor = [0.3 0.3 0.3]; ax.GridAlpha = 0.15; ax.Layer = 'bottom';
    grid(ax,'on');
end

%% ===================== DATOS =====================

function [x,y] = safeGet(fh)
    try
        [x,y] = fh();
    catch
        x = []; y = [];
    end
end

function R = tryLoad(folder)
    R = [];
    try
        R = load_R(folder);
    catch ME
        warning('%s',ME.message);
    end
end

function R = load_R(folder)
    files = dir(fullfile(folder,'*.mat'));
    if isempty(files), error('No hay MAT en %s',folder); end
    [~,order] = sort([files.datenum],'descend');
    for i = order
        data = load(fullfile(folder,files(i).name),'R');
        if isfield(data,'R'), R = data.R; return; end
    end
    error('No se encontro R en %s',folder);
end

function m = get_met(R)
    % Costo metabolico medio del ciclo (Bhargava2004), W/kg.
    m = NaN;
    if isempty(R), return; end
    try
        Bh = R.metabolics.Bhargava2004;
    catch
        return;
    end
    if isfield(Bh,'Edot_gait')
        m = mean(Bh.Edot_gait(:),'omitnan');
    elseif isfield(Bh,'Edot_int')
        m = mean(Bh.Edot_int(:),'omitnan');
    end
end

function f = find_mat_with(folder,varname)
    files = dir(fullfile(folder,'*.mat'));
    [~,order] = sort([files.datenum],'descend');
    for i = order
        fp = fullfile(folder,files(i).name);
        if ~isempty(whos('-file',fp,varname)), f = fp; return; end
    end
    error('Ninguna corrida en %s contiene %s.',folder,varname);
end

function [x,y] = getQ(R,name)
    x = []; y = [];
    try, names = R.colheaders.coordinates; catch, names = R.kinematics.coordinate_names; end
    i = find(strcmp(names,name),1);
    if isempty(i), warning('Coordenada %s no encontrada',name); return; end
    y = R.kinematics.Qs(:,i);
    x = linspace(0,100,numel(y))';
end

function [x,y] = getMuscle(R,name,field)
    x = []; y = [];
    try, names = R.colheaders.muscles; catch, names = R.model_info.muscle_info.muscle_names; end
    i = find(strcmp(names,name),1);
    if isempty(i), warning('Musculo %s no encontrado',name); return; end
    M = R.muscles.(field);
    y = M(:,i);
    x = linspace(0,100,numel(y))';
end

function [x,y] = getProfileSim(profile_dir,K,B,phase_shift)
    % Perfil aplicado en fase de simulacion (incluye el desfase de ankleExoCustom)
    f = fullfile(profile_dir,sprintf('Torque_K%d_B%d.mat',K,B));
    P = load(f,'phaseGrid','Torque_out_cycle');
    x = linspace(0,100,201)';
    y = interp1(P.phaseGrid(:),P.Torque_out_cycle(:),mod(x/100+phase_shift,1),'linear');
end

function [x,y] = getDTxy(A,d_colloc)
    % dT en puntos de colocacion Radau (d=3). Tobillo derecho a ciclo completo:
    % 1a mitad = tobillo derecho de la sim, 2a mitad = tobillo izquierdo.
    x = []; y = [];
    if isempty(A) || d_colloc ~= 3, return; end
    N = size(A,2)/d_colloc;
    tau = [0.1550510257 0.6449489743 1.0];
    Ah = ((0:N-1)' + tau)/N;
    xh = reshape(Ah',[],1)*50;
    x = [xh; xh+50];
    y = [A(1,:)'; A(2,:)'];
end
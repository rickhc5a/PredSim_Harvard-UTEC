%% plot_exo_report.m - PDFs: with control law vs without control law.
% Genera 3 PDF (paleta cardenal / gris / acentos consistentes, estilo academico):
%   1) resultados_noCtrl_vs_baselines.pdf : sin ley de control (K,B) vs normal, exo off, exo on
%   2) resultados_Ctrl_vs_noCtrl.pdf      : con ley de control vs sin ley de control (mismos K,B)
%                                           + referencia exo on (= K=0, B=0)
%   3) resultados_Ctrl_vs_baselines.pdf  : con ley de control vs normal, exo off, exo on
%
% Nomenclatura:
%   - "con ley de control" (batch_KB_CL): aplica correccion por estado K*dtheta + B*domega.
%   - "sin ley de control" (batch_KB): corridas con etiqueta/perfil (K,B) sin ley de control
%     en tiempo real ni sumatoria de correccion de estado.
%   - "exo on": torque prescrito solo (K = B = 0).
%
% Requiere MATLAB R2020a+. Uso:  plot_exo_report

function plot_exo_report()
close all; clc;

%% ---------------- CONFIG ----------------
cfg.pathRepo    = 'C:\PredSim';
cfg.res_root    = fullfile(cfg.pathRepo,'exo_project','PredSimResults','test_sebastian_k');
cfg.profile_dir = fullfile(cfg.pathRepo,'exo_project','PredSimResults','torque_KB');
cfg.noctrl_dir  = fullfile(cfg.res_root,'batch_KB');       % sin ley de control: K%d_B%d
cfg.ctrl_dir    = fullfile(cfg.res_root,'batch_KB_CL');    % con ley de control: CL_K%d_B%d
cfg.base_dir    = fullfile(cfg.res_root,'baselines');

K_values    = [30 150 2000];
B_values    = [1 5 20];
side        = 'r';
sign_cl     = +1;          % igual que en run_exo_cl_batch
phase_shift = 0.22;        % igual que en ankleExoCustom
d_colloc    = 3;           % puntos Radau por intervalo

metYlim = [0 4.5];         % eje y del costo metabolico
metUnit = 'W/kg';

pdfs.nobl = fullfile(cfg.ctrl_dir,'resultados_noCtrl_vs_baselines.pdf');
pdfs.c_nc = fullfile(cfg.ctrl_dir,'resultados_Ctrl_vs_noCtrl.pdf');
pdfs.c_bl = fullfile(cfg.ctrl_dir,'resultados_Ctrl_vs_baselines.pdf');

%% ---------------- PALETA ----------------
pal.cardinal = [140 21 21]/255;     % con ley de control / torque total
pal.sky      = [66 152 181]/255;    % sin ley de control / componente spring (K)
pal.green    = [34 139 87]/255;     % componente damping (B)
pal.black    = [46 45 41]/255;      % exo on / prescribed P(t)
pal.coolgrey = [83 86 90]/255;      % exo off
pal.stone    = [182 177 169]/255;   % normal

set(groot,'defaultAxesFontName','Helvetica','defaultTextFontName','Helvetica', ...
    'defaultAxesFontSize',8.5,'defaultAxesBox','off','defaultAxesTickDir','out', ...
    'defaultLineLineWidth',1.5);

sufR = ['_' side];
nK = numel(K_values); nB = numel(B_values);
if ~exist(cfg.ctrl_dir,'dir'), mkdir(cfg.ctrl_dir); end

%% ---------------- CARGA ----------------
Rnm  = tryLoad(fullfile(cfg.base_dir,'without_exo'));
Roff = tryLoad(fullfile(cfg.base_dir,'with_exo_off'));
Ron  = tryLoad(fullfile(cfg.base_dir,'with_exo_on'));
metNm = get_met(Rnm); metOff = get_met(Roff); metOn = get_met(Ron);

Rnc = cell(nK,nB); Rc = cell(nK,nB);
metNC = nan(nK,nB); metC = nan(nK,nB);
for k = 1:nK
    for b = 1:nB
        Rnc{k,b} = tryLoad(fullfile(cfg.noctrl_dir,sprintf('K%d_B%d',K_values(k),B_values(b))));
        Rc{k,b}  = tryLoad(fullfile(cfg.ctrl_dir,sprintf('CL_K%d_B%d',K_values(k),B_values(b))));
        metNC(k,b) = get_met(Rnc{k,b});
        metC(k,b)  = get_met(Rc{k,b});
    end
end
dCtrlVsNoCtrl = 100*(metC - metNC)./metNC;

fprintf('\nMean metabolic cost [%s]: normal %.3f | exo off %.3f | exo on (K=B=0) %.3f\n', ...
    metUnit,metNm,metOff,metOn);
disp(array2table([repelem(K_values(:),nB) repmat(B_values(:),nK,1) ...
    reshape(metNC',[],1) reshape(metC',[],1) reshape(dCtrlVsNoCtrl',[],1)], ...
    'VariableNames',{'K','B','Met_noCtrl','Met_withCtrl','CtrlVsNoCtrl_pct'}));
if any([metNm metOff metOn metNC(:)' metC(:)'] > metYlim(2))
    warning('Hay valores por encima de %.1f %s: las barras se cortan. Ajusta metYlim.',metYlim(2),metUnit);
end

%% ---------------- REFERENCIA NOMINAL Y COMPONENTES DE TORQUE ----------------
nomDir = fullfile(cfg.base_dir,'with_exo_on');
[th_nom, om_nom, idxA, hasNom] = loadNominalKinematics(nomDir);

emptyTc = struct('presc_x',[],'presc_y',[],'spring_x',[],'spring_y',[], ...
                 'damp_x',[],'damp_y',[],'tot_x',[],'tot_y',[]);
NCT   = repmat(emptyTc, nK, nB);
CT    = repmat(emptyTc, nK, nB);
BaseT = repmat(struct('off',emptyTc,'on',emptyTc,'nm',emptyTc), nK, nB);

for k = 1:nK
    for b = 1:nB
        Kv = K_values(k); Bv = B_values(b);
        [px,py] = safeGet(@() getProfileSim(cfg.profile_dir,Kv,Bv,phase_shift));

        % Sin ley de control: solo perfil prescrito (sin sumatoria de ley de control)
        NCT(k,b).presc_x = px; NCT(k,b).presc_y = py;
        NCT(k,b).tot_x   = px; NCT(k,b).tot_y   = py;

        % Con ley de control: prescribed + K*dtheta + B*domega desde cinematica de la corrida
        cFolder = fullfile(cfg.ctrl_dir,sprintf('CL_K%d_B%d',Kv,Bv));
        CT(k,b) = buildRunTorque(cFolder, Rc{k,b}, px, py, Kv, Bv, sign_cl, ...
            th_nom, om_nom, idxA, hasNom, d_colloc, true);

        % Baselines bajo la misma base (K,B) para comparacion manzana con manzana:
        BaseT(k,b).off = buildRunTorque(fullfile(cfg.base_dir,'with_exo_off'), Roff, ...
            [], [], Kv, Bv, sign_cl, th_nom, om_nom, idxA, hasNom, d_colloc, false);
        BaseT(k,b).on  = buildRunTorque(fullfile(cfg.base_dir,'with_exo_on'), Ron, ...
            px, py, 0, 0, sign_cl, th_nom, om_nom, idxA, hasNom, d_colloc, true);
        BaseT(k,b).nm  = buildRunTorque(fullfile(cfg.base_dir,'without_exo'), Rnm, ...
            [], [], Kv, Bv, sign_cl, th_nom, om_nom, idxA, hasNom, d_colloc, false);
    end
end

%% ---------------- ESCALA COMUN DE MUSCULOS ----------------
musc = {'soleus','med_gas','tib_ant','rect_fem','vas_lat','glut_max2'};
mmax = 0;
allR = [{Rnm}; {Roff}; {Ron}; Rnc(:); Rc(:)];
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
ctx.Rnm = Rnm; ctx.Roff = Roff; ctx.Ron = Ron; ctx.Rnc = Rnc; ctx.Rc = Rc;
ctx.metNm = metNm; ctx.metOff = metOff; ctx.metOn = metOn;
ctx.metNC = metNC; ctx.metC = metC; ctx.dCtrlVsNoCtrl = dCtrlVsNoCtrl;
ctx.NCT = NCT; ctx.CT = CT; ctx.BaseT = BaseT;
ctx.items = items; ctx.pairLab = pairLab;
ctx.phase_shift = phase_shift; ctx.d_colloc = d_colloc;

%% ---------------- GENERAR PDFs ----------------
buildPDF(ctx,'nobl',pdfs.nobl);
buildPDF(ctx,'cnc', pdfs.c_nc);
buildPDF(ctx,'cbl', pdfs.c_bl);
fprintf('\nListo.\n');

end % plot_exo_report

%% ===================== PDF =====================
% Modos:  'nobl' = sin ley de control vs baselines
%         'cnc'  = con ley de control vs sin ley de control (+ exo on como K=B=0)
%         'cbl'  = con ley de control vs baselines

function buildPDF(ctx,mode,pdfFile)
    if exist(pdfFile,'file'), delete(pdfFile); end
    first = true;
    fig = pageMetabolic(ctx,mode); addFooter(fig,ctx,mode);
    exportPage(fig,pdfFile,first); first = false;
    fig = pagePercent(ctx,mode); addFooter(fig,ctx,mode);
    exportPage(fig,pdfFile,first);
    for k = 1:ctx.nK
        for b = 1:ctx.nB
            fig = pageRun(ctx,mode,k,b); addFooter(fig,ctx,mode);
            exportPage(fig,pdfFile,first);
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

function addFooter(fig,ctx,mode)
    ncTxt = 'Sin ley de control (batch_KB): etiqueta/perfil (K,B) sin correccion dinamica ni sumatoria en linea.';
    cTxt  = 'Con ley de control (batch_KB_CL): suma K*dtheta + B*domega desde la cinematica real.';
    tqTxt = 'Torque: prescribed = gris guionado, spring (K) = azul trazo-punto, damping (B) = verde punteado, total = cardenal solido.';

    switch mode
        case 'cnc'
            txt = {[ncTxt '  ' cTxt], [tqTxt '  exo on = prescrito solo (K = B = 0).']};
        case 'nobl'
            txt = {[ncTxt '  normal = sin exo; exo off = sin torque prescrito; exo on = prescrito solo (K = B = 0).'], tqTxt};
        otherwise
            txt = {[cTxt '  normal = sin exo; exo off = sin torque prescrito; exo on = prescrito solo (K = B = 0).'], tqTxt};
    end

    tl = findall(fig,'Type','tiledlayout');
    if ~isempty(tl)
        tl(1).OuterPosition = [0 0.095 1 0.905];
    else
        for a = findall(fig,'Type','axes')'
            p = a.Position; a.Position = [p(1) 0.22 p(3) 0.68];
        end
    end
    annotation(fig,'textbox',[0.04 0.005 0.92 0.085],'String',txt,'EdgeColor','none', ...
        'FontSize',7.8,'Color',ctx.pal.coolgrey,'VerticalAlignment','bottom','FitBoxToText','off');
end

function fig = newPage()
    fig = figure('Units','centimeters','Position',[0 0 29.7 21], ...
        'PaperPositionMode','auto','Color','w','Visible','off');
end

function rs = runSet(ctx,mode)
    if strcmp(mode,'nobl')
        rs.met = ctx.metNC; rs.R = ctx.Rnc; rs.c = ctx.pal.sky;      rs.lab = 'sin ley ctrl'; rs.ls = '--';
    else
        rs.met = ctx.metC;  rs.R = ctx.Rc;  rs.c = ctx.pal.cardinal; rs.lab = 'con ley ctrl'; rs.ls = '-';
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
    if strcmp(mode,'cnc')
        Y = [reshape(ctx.metNC',[],1) reshape(ctx.metC',[],1)];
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
        legend(ax,bh,{'sin ley ctrl','con ley ctrl'},'Location','northeastoutside','Box','off');
        ttl = 'Mean metabolic cost: con ley de control vs sin ley de control (mismos K y B)';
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
        if strcmp(mode,'nobl')
            ttl = 'Mean metabolic cost: baselines y sin ley de control';
        else
            ttl = 'Mean metabolic cost: baselines y con ley de control';
        end
    end
    ylim(ax,ctx.metYlim);
    ylabel(ax,sprintf('Mean metabolic cost (%s)',ctx.metUnit));
    styleAx(ax); ax.XGrid = 'off';
    title(ax,ttl,'FontWeight','bold','FontSize',12.5,'Color',pal.cardinal);
end

function fig = pagePercent(ctx,mode)
    pal = ctx.pal; nPair = ctx.nK*ctx.nB;
    fig = newPage();
    tl = tiledlayout(fig,2,1,'TileSpacing','compact','Padding','compact');
    if strcmp(mode,'cnc')
        t = title(tl,'Change in mean metabolic cost (negativo = menor que la referencia)', ...
            'FontWeight','bold','FontSize',12.5);
        t.Color = pal.cardinal;
        ax = nexttile(tl);
        v = reshape(ctx.dCtrlVsNoCtrl',[],1)';
        drawPct(ax,v,ctx.pairLab,repmat(pal.cardinal,nPair,1), ...
            'Con ley de control relativo a sin ley de control (mismos K y B)',padLim(v));
        ax = nexttile(tl);
        vNC = 100*(reshape(ctx.metNC',[],1) - ctx.metOn)/ctx.metOn;
        vC  = 100*(reshape(ctx.metC',[],1)  - ctx.metOn)/ctx.metOn;
        drawPctGrouped(ax,[vNC vC],ctx.pairLab,pal.sky,pal.cardinal, ...
            sprintf('Relativo a exo on (K = B = 0, media = %.2f %s)',ctx.metOn,ctx.metUnit), ...
            padLim([vNC;vC]));
    else
        t = title(tl,'Change in mean metabolic cost (negativo = menor que la referencia)', ...
            'FontWeight','bold','FontSize',12.5);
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
                sprintf('Relativo a "%s"  (media = %.2f %s)',refNames{r},allv(refs(r)),ctx.metUnit),lim);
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
    legend(ax,bh,{'sin ley ctrl','con ley ctrl'},'Location','northeastoutside','Box','off');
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
    tl = tiledlayout(fig,3,5,'TileSpacing','compact','Padding','compact');
    u = ctx.metUnit;
    switch mode
        case 'cnc'
            mnc = ctx.metNC(k,b); mc = ctx.metC(k,b); me = ctx.metOn;
            l2 = sprintf('Mean metabolic cost:  sin ley ctrl %.2f  |  con ley ctrl %.2f  |  exo on (K=B=0) %.2f  %s', ...
                mnc,mc,me,u);
            l3 = sprintf('Con vs sin ley %+.1f%%   |   sin ley vs exo on %+.1f%%   |   con ley vs exo on %+.1f%%', ...
                100*(mc-mnc)/mnc,100*(mnc-me)/me,100*(mc-me)/me);
        otherwise
            rs = runSet(ctx,mode);
            mr = rs.met(k,b);
            l2 = sprintf('Mean metabolic cost, %s: %.2f %s',rs.lab,mr,u);
            l3 = sprintf('vs exo off %+.1f%%   |   vs normal %+.1f%%   |   vs exo on %+.1f%%', ...
                100*(mr-ctx.metOff)/ctx.metOff,100*(mr-ctx.metNm)/ctx.metNm,100*(mr-ctx.metOn)/ctx.metOn);
    end
    t = title(tl,{sprintf('K = %d,   B = %d',ctx.K_values(k),ctx.B_values(b)),l2,l3}, ...
        'FontWeight','bold','FontSize',11.5);
    t.Color = ctx.pal.cardinal;

    % 1) Torque corrida activa
    if strcmp(mode,'nobl')
        drawTorqueComp(ctx, nexttile(tl), ctx.NCT(k,b), 'Torque: sin ley ctrl');
    else
        drawTorqueComp(ctx, nexttile(tl), ctx.CT(k,b), 'Torque: con ley ctrl');
    end

    % 2) Torque baselines / referencia bajo misma base (K,B)
    drawBaselineRefTorque(ctx, nexttile(tl), mode, k, b);

    % 3..11) 3 cinemáticas + 6 músculos
    order = {1,2,3,4,5,6,7,8,9};
    for q = 1:numel(order)
        drawItem(nexttile(tl), ctx.items(order{q},:), S);
    end

    % 12) Costo metabólico
    drawMetTile(ctx, nexttile(tl), S);

    % 13) Leyenda
    drawLegendTile(ctx, nexttile(tl), S, mode);
end

function S = seriesFor(ctx,mode,k,b)
    p = ctx.pal;
    switch mode
        case 'cnc'
            S = {mk('exo on (K=B=0)',ctx.Ron,':',p.black,2.0), ...
                 mk('sin ley ctrl',ctx.Rnc{k,b},'--',p.sky,1.8), ...
                 mk('con ley ctrl',ctx.Rc{k,b},'-',p.cardinal,2.0)};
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

function drawTorqueComp(ctx,ax,tc,ttl)
    hold(ax,'on');
    p = ctx.pal;
    if ~isempty(tc.presc_y)
        plot(ax,tc.presc_x,tc.presc_y,'--','Color',p.coolgrey,'LineWidth',1.4);
    end
    if ~isempty(tc.spring_y)
        plot(ax,tc.spring_x,tc.spring_y,'-.','Color',p.sky,'LineWidth',1.4);
    end
    if ~isempty(tc.damp_y)
        plot(ax,tc.damp_x,tc.damp_y,':','Color',p.green,'LineWidth',1.6);
    end
    if ~isempty(tc.tot_y)
        plot(ax,tc.tot_x,tc.tot_y,'-','Color',p.cardinal,'LineWidth',1.9);
    end
    title(ax,ttl);
    yline(ax,0,'-','Color',[0.6 0.6 0.6],'LineWidth',0.5);
    ylabel(ax,'Torque (Nm)'); xlabel(ax,'% gait cycle'); xlim(ax,[0 100]);
    styleAx(ax);
end

function drawBaselineRefTorque(ctx,ax,mode,k,b)
    hold(ax,'on');
    p = ctx.pal;
    bt = ctx.BaseT(k,b);

    if ~isempty(bt.on) && ~isempty(bt.on.presc_y)
        plot(ax,bt.on.presc_x,bt.on.presc_y,'--','Color',p.coolgrey,'LineWidth',1.3);
    end
    if ~isempty(bt.off) && ~isempty(bt.off.spring_y)
        plot(ax,bt.off.spring_x,bt.off.spring_y,'-.','Color',p.sky,'LineWidth',1.3);
    end
    if ~isempty(bt.off) && ~isempty(bt.off.damp_y)
        plot(ax,bt.off.damp_x,bt.off.damp_y,':','Color',p.green,'LineWidth',1.5);
    end
    if ~isempty(bt.off) && ~isempty(bt.off.tot_y)
        plot(ax,bt.off.tot_x,bt.off.tot_y,'-','Color',p.stone,'LineWidth',1.5);
    end

    if strcmp(mode,'cnc') && ~isempty(ctx.CT(k,b).tot_y)
        plot(ax,ctx.CT(k,b).tot_x,ctx.CT(k,b).tot_y,'-','Color',p.cardinal,'LineWidth',1.6);
        title(ax,'Ref: baselines + con ley');
    else
        title(ax,'Ref: baselines (exo off / on)');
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
    p = ctx.pal;

    h1 = gobjects(1,numel(S)); l1 = cell(1,numel(S));
    for i = 1:numel(S)
        h1(i) = plot(ax,nan,nan,S{i}.ls,'Color',S{i}.c,'LineWidth',S{i}.lw);
        l1{i} = S{i}.lab;
    end

    h2 = gobjects(1,4);
    h2(1) = plot(ax,nan,nan,'--','Color',p.coolgrey,'LineWidth',1.4);
    h2(2) = plot(ax,nan,nan,'-.','Color',p.sky,'LineWidth',1.4);
    h2(3) = plot(ax,nan,nan,':','Color',p.green,'LineWidth',1.6);
    h2(4) = plot(ax,nan,nan,'-','Color',p.cardinal,'LineWidth',1.9);
    l2 = {'Tq: prescribed','Tq: spring (K)','Tq: damping (B)','Tq: total'};

    axis(ax,'off');
    legend(ax,[h1 h2],[l1 l2],'Location','northwest','Box','off','FontSize',8,'Interpreter','none');
    note = sprintf('Modo: %s | Misma base (K,B).', upper(mode));
    text(ax,0.02,0.04,note,'Units','normalized','FontSize',7.2,'Color',p.coolgrey,'VerticalAlignment','bottom');
end

function styleAx(ax)
    ax.Box = 'off'; ax.TickDir = 'out'; ax.LineWidth = 0.8;
    ax.XColor = [0.2 0.2 0.2]; ax.YColor = [0.2 0.2 0.2];
    ax.GridColor = [0.3 0.3 0.3]; ax.GridAlpha = 0.15; ax.Layer = 'bottom';
    grid(ax,'on');
end

%% ===================== DATOS Y COMPONENTES =====================

function [th_nom, om_nom, idxA, hasNom] = loadNominalKinematics(nomDir)
    th_nom = []; om_nom = []; idxA = []; hasNom = false;
    try
        nomf = find_mat_with(nomDir,'q_col_opt_unsc');
        Sn = load(nomf,'q_col_opt_unsc','qdot_col_opt_unsc','model_info');
        ci = Sn.model_info.ExtFunIO.coordi;
        idxA = [ci.ankle_angle_r, ci.ankle_angle_l];
        th_nom = Sn.q_col_opt_unsc.rad(:,idxA)';
        om_nom = Sn.qdot_col_opt_unsc.rad(:,idxA)';
        hasNom = true;
    catch
    end
end

function tc = buildRunTorque(folder, R, px, py, Kv, Bv, sign_cl, ...
    th_nom, om_nom, idxA, hasNom, d_colloc, includePrescInTotal)
    tc = struct('presc_x',px,'presc_y',py,'spring_x',[],'spring_y',[], ...
                'damp_x',[],'damp_y',[],'tot_x',[],'tot_y',[]);
    tSp = []; tDp = [];
    if hasNom && (Kv ~= 0 || Bv ~= 0)
        try
            fcl = find_mat_with(folder,'q_col_opt_unsc');
            Sc = load(fcl,'q_col_opt_unsc','qdot_col_opt_unsc');
            th = Sc.q_col_opt_unsc.rad(:,idxA)';
            om = Sc.qdot_col_opt_unsc.rad(:,idxA)';
            tSp = sign_cl * Kv * (th - th_nom);
            tDp = sign_cl * Bv * (om - om_nom);
            [tc.spring_x, tc.spring_y] = getCollocXY(tSp, d_colloc);
            [tc.damp_x,   tc.damp_y]   = getCollocXY(tDp, d_colloc);
        catch
        end
    end

    if ~isempty(tSp) && ~isempty(tDp)
        [tx, ty_kb] = getCollocXY(tSp + tDp, d_colloc);
        tc.tot_x = tx;
        if includePrescInTotal && ~isempty(px) && ~isempty(py)
            p_at_tx = interp1(px, py, tx, 'linear', 'extrap');
            tc.tot_y = p_at_tx + ty_kb;
        else
            tc.tot_y = ty_kb;
        end
    elseif includePrescInTotal && ~isempty(px) && ~isempty(py)
        tc.tot_x = px;
        tc.tot_y = py;
    elseif ~isempty(R)
        [xq,yq] = safeGet(@() getQ(R,'ankle_angle_r'));
        if ~isempty(yq)
            tc.tot_x = xq;
            tc.tot_y = zeros(size(yq));
        end
    end
end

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
    f = fullfile(profile_dir,sprintf('Torque_K%d_B%d.mat',K,B));
    P = load(f,'phaseGrid','Torque_out_cycle');
    x = linspace(0,100,201)';
    y = interp1(P.phaseGrid(:),P.Torque_out_cycle(:),mod(x/100+phase_shift,1),'linear');
end

function [x,y] = getCollocXY(A,d_colloc)
    x = []; y = [];
    if isempty(A) || d_colloc ~= 3, return; end
    N = size(A,2)/d_colloc;
    tau = [0.1550510257 0.6449489743 1.0];
    Ah = ((0:N-1)' + tau)/N;
    xh = reshape(Ah',[],1)*50;
    x = [xh; xh+50];
    y = [A(1,:)'; A(2,:)'];
end
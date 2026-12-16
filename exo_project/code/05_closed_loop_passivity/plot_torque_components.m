%% plot_torque_components.m - PDF with the torque components for each (K, B).
% PDF "torque_components.pdf": una pagina por (K,B). Cada pagina es una grilla 4x4:
%
%   filas    : exo off | exo on | open loop | closed loop
%   columnas : prescribed (tau0) | spring (K*theta) | damping (B*omega) | total
%
% Color por COMPONENTE (igual en todo el PDF). Misma escala y en los 16 paneles de
% cada pagina, para ver cual componente domina.
%
% Definicion (tobillo derecho, theta en rad, omega en rad/s, K en Nm/rad, B en Nm*s/rad):
%   spring  = K * theta(t)
%   damping = B * omega(t)
%   total   = prescribed + spring + damping
%
%   exo off     : prescribed = 0; spring/damping evaluados sobre la cinematica de exo off
%   exo on      : prescribed = tau0; spring/damping sobre la cinematica de exo on
%   open loop   : componentes de la trayectoria de REFERENCIA con que se armo el perfil;
%                 total = perfil Torque_out_cycle tal como se envia (punteado = suma)
%   closed loop : spring/damping sobre la cinematica REAL de la corrida en lazo cerrado;
%                 punteado = torque realmente aplicado (perfil + dT del parche)
%
% IMPORTANTE: exo off y exo on se evaluan a posteriori sobre las cinematicas de esas
% corridas (en esas simulaciones no se aplico K ni B).
% La consola imprime un DIAGNOSTICO de cierre: si el error es grande, la suposicion
% sobre como se armaron los perfiles Torque_K*_B*.mat no se cumple.
%
% Requiere MATLAB R2020a+. Uso:  plot_torque_components

function plot_torque_components()
close all; clc;

%% ---------------- CONFIG ----------------
cfg.pathRepo    = 'C:\PredSim';
cfg.res_root    = fullfile(cfg.pathRepo,'exo_project','PredSimResults','test_sebastian_k');
cfg.profile_dir = fullfile(cfg.pathRepo,'exo_project','PredSimResults','torque_KB');
cfg.cl_dir      = fullfile(cfg.res_root,'batch_KB_CL');
nominal_dir     = fullfile(cfg.res_root,'baselines','with_exo_on');

K_values = [30 150 2000];
B_values = [1 5 20];
side     = 'r';
sign_cl  = +1;
phase_shift = 0.22;
d_colloc = 3;

ref_name    = 'exo on';      % trayectoria con la que se armaron los perfiles: 'exo on' | 'exo off' | 'normal'
align_shift = phase_shift;   % alineacion perfil -> fase de simulacion (ver diagnostico)

pdfFile = fullfile(cfg.cl_dir,'torque_components.pdf');

%% ---------------- PALETA (por componente) ----------------
pal.pres   = [83 86 90]/255;     % prescribed : cool grey
pal.spring = [45 113 111]/255;   % spring     : palo verde
pal.damp   = [98 0 89]/255;      % damping    : spirited purple
pal.total  = [140 21 21]/255;    % total      : cardinal
pal.text   = [0.15 0.15 0.15];

set(groot,'defaultAxesFontName','Helvetica','defaultTextFontName','Helvetica', ...
    'defaultAxesFontSize',8,'defaultAxesBox','off','defaultAxesTickDir','out', ...
    'defaultLineLineWidth',1.5);

sufR = ['_' side]; ankName = ['ankle_angle' sufR];
nK = numel(K_values); nB = numel(B_values);
if ~exist(cfg.cl_dir,'dir'), mkdir(cfg.cl_dir); end

%% ---------------- CARGA ----------------
Rnm  = tryLoad(fullfile(cfg.res_root,'baselines','without_exo'));
Roff = tryLoad(fullfile(cfg.res_root,'baselines','with_exo_off'));
Ron  = tryLoad(fullfile(cfg.res_root,'baselines','with_exo_on'));
switch ref_name
    case 'exo on',  Rref = Ron;
    case 'exo off', Rref = Roff;
    case 'normal',  Rref = Rnm;
    otherwise, error('ref_name invalido');
end

Rcl = cell(nK,nB); dT = cell(nK,nB);
for k = 1:nK
    for b = 1:nB
        Rcl{k,b} = tryLoad(fullfile(cfg.cl_dir,sprintf('CL_K%d_B%d',K_values(k),B_values(b))));
    end
end
try
    Sn = load(find_mat_with(nominal_dir,'q_col_opt_unsc'),'q_col_opt_unsc','qdot_col_opt_unsc','model_info');
    ci = Sn.model_info.ExtFunIO.coordi; idxA = [ci.ankle_angle_r, ci.ankle_angle_l];
    th_nom = Sn.q_col_opt_unsc.rad(:,idxA)'; om_nom = Sn.qdot_col_opt_unsc.rad(:,idxA)';
    for k = 1:nK
        for b = 1:nB
            try
                Sc = load(find_mat_with(fullfile(cfg.cl_dir,sprintf('CL_K%d_B%d',K_values(k),B_values(b))), ...
                    'q_col_opt_unsc'),'q_col_opt_unsc','qdot_col_opt_unsc');
                th = Sc.q_col_opt_unsc.rad(:,idxA)'; om = Sc.qdot_col_opt_unsc.rad(:,idxA)';
                dT{k,b} = sign_cl*(K_values(k)*(th-th_nom) + B_values(b)*(om-om_nom));
            catch ME
                warning('dT K%d_B%d: %s',K_values(k),B_values(b),ME.message);
            end
        end
    end
catch ME
    warning('No se pudo calcular dT: %s',ME.message);
end

%% ---------------- DIAGNOSTICO: como se armaron los perfiles ----------------
% Error relativo [%] entre el perfil enviado (Torque_out_cycle) y
% tau0 + K*theta + B*omega con la cinematica de cada candidato y dos alineaciones.
fprintf('\nDIAGNOSTICO (error relativo %% de  Torque_out  vs  tau0 + K*theta + B*omega):\n');
fprintf('%6s %6s | %-9s %-9s | %-9s %-9s | %-9s %-9s\n','K','B', ...
    'normal*','normal','exoOff*','exoOff','exoOn*','exoOn');
fprintf('       (* = alineacion con desfase %.2f; sin * = desfase 0)\n',align_shift);
cands = {Rnm,Roff,Ron};
for k = 1:nK
    for b = 1:nB
        K = K_values(k); B = B_values(b); e = nan(1,6);
        try
            P = loadProfile(cfg.profile_dir,K,B);
            q = 0;
            for c = 1:3
                for sh = [align_shift 0]
                    q = q + 1;
                    try
                        [x,th,om] = getAnkle(cands{c},ankName);
                        out = prof_at(P,'Torque_out_cycle',x,sh);
                        idl = prof_at(P,'Torque_ideal_cycle',x,sh);
                        e(q) = relErr(idl + K*th + B*om, out);
                    catch
                    end
                end
            end
        catch
        end
        fprintf('%6d %6d | %9.1f %9.1f | %9.1f %9.1f | %9.1f %9.1f\n',K,B,e);
    end
end

%% ---------------- PAGINAS ----------------
if exist(pdfFile,'file'), delete(pdfFile); end
first = true;
compKeys   = {'pres','spring','damp','total'};
compTitles = {'Prescribed  \tau_0','Spring  K\cdot\theta','Damping  B\cdot\omega','Total'};
rowNames   = {'exo off','exo on','open loop','closed loop'};
errOL = nan(nK,nB); errCL = nan(nK,nB);

for k = 1:nK
    for b = 1:nB
        K = K_values(k); B = B_values(b);
        try
            P = loadProfile(cfg.profile_dir,K,B);
        catch ME
            warning('Perfil K%d_B%d: %s',K,B,ME.message); continue;
        end
        rows = cell(1,4);

        try  % exo off
            [x,th,om] = getAnkle(Roff,ankName);
            rows{1} = mkRow(x,zeros(size(x)),K*th,B*om,K*th+B*om,[]);
        catch ME, warning('exo off: %s',ME.message); end

        try  % exo on
            [x,th,om] = getAnkle(Ron,ankName);
            idl = prof_at(P,'Torque_ideal_cycle',x,align_shift);
            rows{2} = mkRow(x,idl,K*th,B*om,idl+K*th+B*om,[]);
        catch ME, warning('exo on: %s',ME.message); end

        try  % open loop
            [x,th,om] = getAnkle(Rref,ankName);
            idl = prof_at(P,'Torque_ideal_cycle',x,align_shift);
            out = prof_at(P,'Torque_out_cycle',x,align_shift);
            rows{3} = mkRow(x,idl,K*th,B*om,out,idl+K*th+B*om);
            errOL(k,b) = relErr(idl+K*th+B*om,out);
        catch ME, warning('open loop: %s',ME.message); end

        try  % closed loop
            [x,th,om] = getAnkle(Rcl{k,b},ankName);
            idl = prof_at(P,'Torque_ideal_cycle',x,align_shift);
            out = prof_at(P,'Torque_out_cycle',x,align_shift);
            tot = idl + K*th + B*om;
            ex = [];
            [xd,yd] = getDTxy(dT{k,b},d_colloc);
            if ~isempty(yd)
                ex = out + interp1(xd,yd,x,'linear','extrap');
                errCL(k,b) = relErr(tot,ex);
            end
            rows{4} = mkRow(x,idl,K*th,B*om,tot,ex);
        catch ME, warning('closed loop: %s',ME.message); end

        % escala comun de la pagina
        allv = [];
        for r = 1:4
            if isempty(rows{r}), continue; end
            for c = 1:4, allv = [allv; rows{r}.(compKeys{c})(:)]; end %#ok<AGROW>
            allv = [allv; rows{r}.extra(:)]; %#ok<AGROW>
        end
        ylimv = padLim(allv);

        fig = figure('Units','centimeters','Position',[0 0 29.7 21],'PaperPositionMode','auto', ...
            'Color','w','Visible','off');
        tl = tiledlayout(fig,4,4,'TileSpacing','compact','Padding','compact');
        tl.OuterPosition = [0 0.12 1 0.88];
        t = title(tl,{sprintf('Torque components, right ankle:  K = %d,   B = %d',K,B), ...
            'Same y-axis in all panels (to see which component dominates)'}, ...
            'FontWeight','bold','FontSize',12);
        t.Color = [140 21 21]/255;

        for r = 1:4
            for c = 1:4
                ax = nexttile(tl); hold(ax,'on');
                if ~isempty(rows{r})
                    R_ = rows{r};
                    plot(ax,R_.x,R_.(compKeys{c}),'-','Color',pal.(compKeys{c}),'LineWidth',2.0);
                    if c == 4 && ~isempty(R_.extra)
                        plot(ax,R_.x,R_.extra,':','Color',[0.1 0.1 0.1],'LineWidth',1.3);
                    end
                else
                    text(ax,0.5,0.5,'no data','Units','normalized','HorizontalAlignment','center');
                end
                yline(ax,0,'-','Color',[0.7 0.7 0.7],'LineWidth',0.5);
                xlim(ax,[0 100]); ylim(ax,ylimv); grid(ax,'on');
                ax.GridAlpha = 0.15; ax.XColor = pal.text; ax.YColor = pal.text; ax.Layer = 'bottom';
                if r == 1, title(ax,compTitles{c},'FontWeight','bold'); end
                if c == 1, ylabel(ax,{rowNames{r},'Torque (Nm)'},'FontWeight','bold'); end
                if r == 4, xlabel(ax,'% gait cycle'); end
            end
        end

        foot = { ...
            ['exo off: exoskeleton worn but unpowered (prescribed = 0). Spring and damping are evaluated afterwards on the exo-off kinematics. ' ...
             'exo on: prescribed torque plus spring and damping evaluated on the exo-on kinematics.'], ...
            ['Open loop: the profile is computed once from a fixed reference trajectory and sent unchanged, so it does not react to the user''s motion ' ...
             '(dotted = sum of the three components).'], ...
            ['Closed loop: spring and damping are recomputed at every instant from the user''s actual ankle angle and velocity, so they adapt as the kinematics change ' ...
             '(dotted = torque actually applied in the simulation).']};
        annotation(fig,'textbox',[0.05 0.005 0.90 0.10],'String',foot,'EdgeColor','none', ...
            'FontSize',8,'Color',[83 86 90]/255,'VerticalAlignment','bottom','FitBoxToText','off');

        if first
            exportgraphics(fig,pdfFile,'ContentType','vector'); first = false;
        else
            exportgraphics(fig,pdfFile,'ContentType','vector','Append',true);
        end
        close(fig);
    end
end

%% ---------------- CIERRE ----------------
fprintf('\nCIERRE open loop: error relativo [%%] entre suma de componentes y perfil enviado\n');
disp(array2table(errOL,'RowNames',strcat('K',string(K_values)),'VariableNames',strcat('B',string(B_values))));
fprintf('CIERRE closed loop: error relativo [%%] entre suma de componentes y torque realmente aplicado\n');
disp(array2table(errCL,'RowNames',strcat('K',string(K_values)),'VariableNames',strcat('B',string(B_values))));
fprintf('PDF guardado: %s\n',pdfFile);

end % plot_torque_components

%% ===================== LOCALES =====================

function s = mkRow(x,pres,spring,damp,total,extra)
    s.x = x; s.pres = pres; s.spring = spring; s.damp = damp; s.total = total; s.extra = extra;
end

function e = relErr(a,b)
    e = 100*norm(a(:)-b(:))/max(norm(b(:)),eps);
end

function lim = padLim(v)
    lo = min([v(:);0],[],'omitnan'); hi = max([v(:);0],[],'omitnan');
    pad = 0.1*max(hi-lo,1);
    lim = [lo-pad hi+pad];
end

function P = loadProfile(profile_dir,K,B)
    f = fullfile(profile_dir,sprintf('Torque_K%d_B%d.mat',K,B));
    P = load(f,'phaseGrid','Torque_out_cycle','Torque_ideal_cycle');
    assert(isfield(P,'phaseGrid') && isfield(P,'Torque_out_cycle') && isfield(P,'Torque_ideal_cycle'), ...
        '%s debe tener phaseGrid, Torque_out_cycle y Torque_ideal_cycle',f);
end

function y = prof_at(P,var,x,shift)
    y = interp1(P.phaseGrid(:),P.(var)(:),mod(x/100+shift,1),'linear');
end

function [x,th,om] = getAnkle(R,name)
    % theta [rad], omega [rad/s] del tobillo en R.kinematics (que esta en grados)
    assert(~isempty(R),'resultado vacio');
    try, names = R.colheaders.coordinates; catch, names = R.kinematics.coordinate_names; end
    i = find(strcmp(names,name),1);
    assert(~isempty(i),'Coordenada %s no encontrada',name);
    assert(isfield(R.kinematics,'Qdots'),'R.kinematics no tiene Qdots. Campos: %s', ...
        strjoin(fieldnames(R.kinematics)',', '));
    th = R.kinematics.Qs(:,i)*pi/180;
    om = R.kinematics.Qdots(:,i)*pi/180;
    x  = linspace(0,100,numel(th))';
end

function [x,y] = getDTxy(A,d_colloc)
    x = []; y = [];
    if isempty(A) || d_colloc ~= 3, return; end
    N = size(A,2)/d_colloc;
    tau = [0.1550510257 0.6449489743 1.0];
    Ah = ((0:N-1)' + tau)/N;
    xh = reshape(Ah',[],1)*50;
    x = [xh; xh+50];
    y = [A(1,:)'; A(2,:)'];
end

function R = tryLoad(folder)
    R = [];
    try, R = load_R(folder); catch ME, warning('%s',ME.message); end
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

function f = find_mat_with(folder,varname)
    files = dir(fullfile(folder,'*.mat'));
    [~,order] = sort([files.datenum],'descend');
    for i = order
        fp = fullfile(folder,files(i).name);
        if ~isempty(whos('-file',fp,varname)), f = fp; return; end
    end
    error('Ninguna corrida en %s contiene %s.',folder,varname);
end

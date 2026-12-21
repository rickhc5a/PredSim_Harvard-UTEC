%% figuras_horizontal.m - Landscape PDF with figures only (free-body diagram and forces).
% PDF horizontal solo con figuras:
%   1. Diagrama de cuerpo libre simplificado
%   2. Fuerzas en el tejido (resorte-amortiguador) - casos D y E
%   3. Cinematica de cadera, rodilla y tobillo - 5 casos
% Salida: exo_project\results_by_week\week_11_timoshenko\figuras_horizontal.pdf

addpath('C:\PredSim\exo_project\code\08_timoshenko_interface');
root = 'C:\PredSim\exo_project\PredSimResults';
bl   = fullfile(root,'test_sebastian_k','baselines');
files = {fullfile(bl,'without_exo','Falisse_et_al_2022_v1.mat');
         fullfile(bl,'with_exo_off','Falisse_et_al_2022_exo_v1.mat');
         fullfile(bl,'with_exo_on','Falisse_et_al_2022_exo_v1.mat');
         fullfile(root,'timoshenko_SO2','dx0_dy0','Falisse_et_al_2022_exo_v1.mat');
         fullfile(root,'timoshenko_SO2','dx20mm_dy10mm','Falisse_et_al_2022_exo_v1.mat')};
leg  = {'A: sin exo','B: exo pasivo (solo masa)','C: SO2 (masa + torque ideal)', ...
        'D: Timoshenko alineado','E: Timoshenko desalineado (dx=20, dy=10 mm)'};
col  = [0.55 0.55 0.55; 0.47 0.67 0.19; 0 0 0; 0 0.45 0.74; 0.85 0.33 0.1];
lsty = {':','-.','-','-','-'};
pdf  = 'C:\PredSim\exo_project\results_by_week\week_11_timoshenko\figuras_horizontal.pdf';
if isfile(pdf), delete(pdf); end
A4h = [0 0 29.7 21];

n = numel(files); R = cell(n,1);
for i = 1:n, L = load(files{i},'R'); R{i} = L.R; end
gc = (1:100)';
Q  = @(r,c) r.kinematics.Qs(:, strcmp(r.colheaders.coordinates,c));
sep = @(i,s,f) fullcycle(R{i}.orthosis.separate{s}.(f)(:), R{i}.orthosis.separate{3-s}.(f)(:));

%% ---------- 1. DCL simplificado ----------
f = figure('Units','centimeters','Position',A4h,'Color','w','Visible','off');
t = tiledlayout(f,1,3,'TileSpacing','loose','Padding','compact');
title(t,'Diagrama de cuerpo libre (plano sagital)','FontSize',13);

% geometria del esquema (exagerada, no a escala) [cm]
Oh = [0 0]; Oe = [4 3]; A = [0 20]; B = [3.5 20]; P = [5 -4];
% (a) sistema
ax = nexttile(t); hold(ax,'on'); axis(ax,'equal','off'); title(ax,'(a) Sistema');
plot(ax,[0 0],[0 34],'-','Color',[.6 .6 .6],'LineWidth',7);            % pierna
plot(ax,[-6 14],[-2.5 -2.5],'-','Color',[.6 .6 .6],'LineWidth',7);     % pie
plot(ax,[Oe(1) B(1)],[Oe(2) B(2)],'b-','LineWidth',2.5);               % exo_shank
plot(ax,[-4 14],[-4 -4],'b-','LineWidth',2.5);                         % placa del pie
plot(ax,[Oe(1) P(1)],[Oe(2) P(2)],'b-','LineWidth',2.5);
resorte(ax, A+[0 1.2], B+[0 1.2]); amortiguador(ax, A-[0 1.2], B-[0 1.2]);
plot(ax,[A(1) A(1)],[A(2)-1.2 A(2)+1.2],'k-',[B(1) B(1)],[B(2)-1.2 B(2)+1.2],'k-');
plot(ax,Oh(1),Oh(2),'ko','MarkerFaceColor','w','MarkerSize',7);
plot(ax,Oe(1),Oe(2),'bo','MarkerFaceColor','w','MarkerSize',7);
plot(ax,P(1),P(2),'bs','MarkerFaceColor','b','MarkerSize',6);
text(ax,-2.6,0.3,'O_h'); text(ax,Oe(1)-2.6,Oe(2)+1.2,'O_e','Color','b');
text(ax,A(1)-2,A(2),'A'); text(ax,B(1)+0.5,B(2)-1.8,'B','Color','b'); text(ax,P(1)+0.6,P(2)-1,'P','Color','b');
text(ax,1.2,23.5,'k, b'); text(ax,-5,30,'pierna'); text(ax,4,10,'exo','Color','b'); text(ax,9,-1,'pie');
arco(ax, Oe, 1.8, 330, 470, 'b'); text(ax,Oe(1)+2.0,Oe(2)+1.2,'\tau_m','Color','b','FontSize',12);
text(ax,-6,-6.2,'O_e = O_h + (dx, dy)   (desalineamiento exagerado)','FontSize',9);
xlim(ax,[-7 15]); ylim(ax,[-8 36]);

% (b) barra del exo
ax = nexttile(t); hold(ax,'on'); axis(ax,'equal','off'); title(ax,'(b) Barra del exo');
plot(ax,[Oe(1) B(1)],[Oe(2) B(2)],'b-','LineWidth',2.5);
plot(ax,Oe(1),Oe(2),'bo','MarkerFaceColor','w','MarkerSize',7);
flecha(ax, B, B+[6 0], 'r'); text(ax,B(1)+6.3,B(2),'F_B','Color','r','FontSize',12);
arco(ax, B, 1.6, 100, 250, 'r'); text(ax,B(1)-4,B(2)+1.5,'M_B','Color','r','FontSize',12);
flecha(ax, Oe, Oe-[6 0], 'k'); text(ax,Oe(1)-8.5,Oe(2),'R_E','FontSize',12);
arco(ax, Oe, 1.8, 200, 320, 'b'); text(ax,Oe(1)+1.5,Oe(2)-2,'\tau_m','Color','b','FontSize',12);
text(ax,B(1)+0.5,B(2)-1.8,'B'); text(ax,Oe(1)+0.6,Oe(2)+0.8,'O_e');
text(ax,-6,-6,{'\SigmaM_{Oe} = 0:','\tau_m + b \times F_B + M_B = 0','(b = B - O_e)','incognita: \theta_e'},'FontSize',11);
xlim(ax,[-9 15]); ylim(ax,[-12 30]);

% (c) persona
ax = nexttile(t); hold(ax,'on'); axis(ax,'equal','off'); title(ax,'(c) Persona (pierna + pie)');
plot(ax,[0 0],[0 34],'-','Color',[.6 .6 .6],'LineWidth',7);
plot(ax,[-6 14],[-2.5 -2.5],'-','Color',[.6 .6 .6],'LineWidth',7);
plot(ax,Oh(1),Oh(2),'ko','MarkerFaceColor','w','MarkerSize',7); text(ax,-2.2,-0.3,'O_h');
flecha(ax, A+[6 0], A, 'r'); text(ax,A(1)+6.3,A(2),'F_A = -F_B','Color','r','FontSize',12);
arco(ax, A, 1.6, 100, 250, 'r'); text(ax,A(1)-4.5,A(2)+1.5,'M_A','Color','r','FontSize',12);
flecha(ax, [P(1) -2.5], [P(1)+6 -2.5], 'r'); text(ax,P(1)+6.3,-2.5,'F_{pie}','Color','r','FontSize',12);
arco(ax, [P(1) -2.5], 1.6, 200, 340, 'r'); text(ax,P(1)-5.5,-5,'M_{pie}','Color','r','FontSize',12);
text(ax,A(1)-2,A(2)-1.5,'A'); text(ax,P(1)-0.5,-0.8,'P');
text(ax,-6,-12,{'Torque en el tobillo:','\tau_h = A \times F_A + M_A','     = \tau_m + \DeltaO \times F_A','\DeltaO = (dx, dy)'},'FontSize',11);
xlim(ax,[-9 18]); ylim(ax,[-20 36]);
exportgraphics(f, pdf, 'ContentType','vector'); close(f);

%% ---------- 2. Fuerzas en el tejido (resorte-amortiguador) ----------
% N, m_A, m_B = K*z (+ C*zdot, pero b = 0 en las corridas). Se recalculan con
% timoshenkoInterface a partir de theta_exo y q guardados, y se validan contra
% tau_human_ST guardado.
cases = [4 5]; dxy = [0 0; 0.02 0.01];
Nf = nan(100,2); V = Nf; mA = Nf; mB = Nf; err = zeros(1,2);
for c = 1:2
    i = cases(c);
    p = exoInterfaceParams('dx',dxy(c,1),'dy',dxy(c,2));
    q = Q(R{i},'ankle_angle_r')*pi/180;
    te = sep(i,1,'theta_exo'); th = sep(i,1,'tau_human_ST');
    for k = 1:100
        o = timoshenkoInterface(p.th_h0 - q(k), te(k), 0, 0, p);
        Nf(k,c) = o.g(1); mA(k,c) = o.g(2); mB(k,c) = o.g(3);
        V(k,c)  = (o.g(2) + o.g(3))/o.L;
        err(c)  = max(err(c), abs(o.tau_h - th(k)));
    end
end
fprintf('validacion tau_h recalculado vs guardado: D %.2e Nm, E %.2e Nm\n', err);

f = figure('Units','centimeters','Position',A4h,'Color','w','Visible','off');
t = tiledlayout(f,2,2,'TileSpacing','compact','Padding','compact');
title(t,{'Fuerzas en el tejido blando (resorte k; amortiguador b = 0 en estas corridas, su fuerza es cero)', ...
         'pierna derecha'},'FontSize',12);
Y = {-Nf, V, mA, mB};
yl = {'compresion -N [N]','corte V [N]','m_A (lado pierna) [Nm]','m_B (lado exo) [Nm]'};
tt = {'Fuerza axial (compresion del tejido)','Fuerza de corte','Momento en el extremo de la pierna','Momento en el extremo del exo'};
for k = 1:4
    ax = nexttile(t); hold(ax,'on'); grid(ax,'on');
    for c = 1:2, plot(ax, gc, Y{k}(:,c), 'Color',col(cases(c),:),'LineWidth',1.5); end
    ylabel(ax,yl{k}); title(ax,tt{k}); xlim(ax,[1 100]);
    if k > 2, xlabel(ax,'% ciclo de marcha'); end
end
lg = legend(leg(cases),'Orientation','horizontal'); lg.Layout.Tile = 'south';
exportgraphics(f, pdf, 'ContentType','vector','Append',true); close(f);

%% ---------- 3. Cinematica cadera, rodilla, tobillo ----------
f = figure('Units','centimeters','Position',A4h,'Color','w','Visible','off');
t = tiledlayout(f,2,3,'TileSpacing','compact','Padding','compact');
title(t,'Cinematica articular','FontSize',13);
cc = {'hip_flexion','Cadera (flexion +)'; 'knee_angle','Rodilla'; 'ankle_angle','Tobillo (dorsiflexion +)'};
sd = {'r','derecha'; 'l','izquierda'};
for s = 1:2
    for j = 1:3
        ax = nexttile(t); hold(ax,'on'); grid(ax,'on');
        h = gobjects(n,1);
        for i = 1:n
            h(i) = plot(ax, gc, Q(R{i},[cc{j,1} '_' sd{s,1}]), lsty{i}, 'Color',col(i,:),'LineWidth',1.3);
        end
        title(ax,[cc{j,2} ' ' sd{s,2}]); ylabel(ax,'[deg]'); xlim(ax,[1 100]);
        if s == 2, xlabel(ax,'% ciclo de marcha'); end
    end
end
lg = legend(h, leg, 'Orientation','horizontal','NumColumns',3); lg.Layout.Tile = 'south';
exportgraphics(f, pdf, 'ContentType','vector','Append',true); close(f);

%% ---------- 4. COT ----------
cot = cellfun(@(r) r.metabolics.Bhargava2004.COT(1), R);
f = figure('Units','centimeters','Position',A4h,'Color','w','Visible','off');
ax = axes(f); hold(ax,'on'); grid(ax,'on');
b = bar(ax, 1:n, cot, 0.6, 'FaceColor','flat'); b.CData = col;
xl = {'A: sin exo', 'B: exo pasivo\newline(solo masa)', 'C: SO2\newline(masa + torque ideal)', ...
      'D: Timoshenko\newlinealineado', 'E: Timoshenko desalineado\newline(dx=20, dy=10 mm)'};
set(ax,'XTick',1:n,'XTickLabel',xl,'XTickLabelRotation',0,'FontSize',10,'TickLabelInterpreter','tex');
ylim(ax,[min(cot)*0.95, max(cot)*1.03]); ylabel(ax,'COT [J/kg/m]');
text(ax, 1:n, cot, compose('%.3f\n(%+.1f %% vs C)', cot, 100*(cot/cot(3)-1)), ...
    'HorizontalAlignment','center','VerticalAlignment','bottom','FontSize',10);
title(ax,'Costo metabolico de transporte (Bhargava 2004)','FontSize',13);
exportgraphics(f, pdf, 'ContentType','vector','Append',true); close(f);

%% ---------- 5-6. Activaciones musculares (0 a 1) ----------
grupos = {'Tobillo', {'soleus','Soleo'; 'med_gas','Gastrocnemio medial'; 'lat_gas','Gastrocnemio lateral'; ...
                      'tib_ant','Tibial anterior'; 'per_long','Peroneo largo'; 'tib_post','Tibial posterior'};
          'Rodilla', {'vas_lat','Vasto lateral'; 'vas_med','Vasto medial'; 'vas_int','Vasto intermedio'; ...
                      'rect_fem','Recto femoral'; 'bifemsh','Biceps femoral corto'; 'bifemlh','Biceps femoral largo'}};
act = @(r,m) r.muscles.a(:, strcmp(r.colheaders.muscles, m));
for g = 1:size(grupos,1)
    mus = grupos{g,2};
    f = figure('Units','centimeters','Position',A4h,'Color','w','Visible','off');
    t = tiledlayout(f,2,3,'TileSpacing','compact','Padding','compact');
    title(t,['Activacion muscular - ' grupos{g,1} ' (pierna derecha, 0 = nada, 1 = maxima)'],'FontSize',13);
    for j = 1:size(mus,1)
        ax = nexttile(t); hold(ax,'on'); grid(ax,'on');
        h = gobjects(n,1);
        for i = 1:n
            h(i) = plot(ax, gc, act(R{i},[mus{j,1} '_r']), lsty{i}, 'Color',col(i,:),'LineWidth',1.3);
        end
        title(ax, mus{j,2}); ylim(ax,[0 1]); xlim(ax,[1 100]); ylabel(ax,'activacion [-]');
        if j > 3, xlabel(ax,'% ciclo de marcha'); end
    end
    lg = legend(h, leg, 'Orientation','horizontal','NumColumns',3); lg.Layout.Tile = 'south';
    exportgraphics(f, pdf, 'ContentType','vector','Append',true); close(f);
end
fprintf('PDF: %s\n', pdf);

%% ================= funciones de dibujo =================
function v = fullcycle(a, b)
v = a; n = numel(a); k = find(isnan(a));
v(k) = b(mod(k - n/2 - 1, n) + 1);
end

function flecha(ax, p0, p1, c)
d = p1 - p0;
quiver(ax, p0(1), p0(2), d(1), d(2), 0, 'Color',c,'LineWidth',1.8,'MaxHeadSize',0.6);
end

function arco(ax, c0, r, a1, a2, c)
a = linspace(a1, a2, 30)*pi/180;
x = c0(1) + r*cos(a); y = c0(2) + r*sin(a);
plot(ax, x, y, '-', 'Color',c,'LineWidth',1.5);
d = [x(end)-x(end-1), y(end)-y(end-1)]; d = d/norm(d)*0.8;
quiver(ax, x(end)-d(1), y(end)-d(2), d(1), d(2), 0, 'Color',c,'LineWidth',1.5,'MaxHeadSize',3);
end

function resorte(ax, p0, p1)
L = p1(1) - p0(1); xs = linspace(0, L, 9); ys = [0 0 .5 -.5 .5 -.5 .5 0 0];
plot(ax, p0(1) + xs, p0(2) + ys, 'k-', 'LineWidth',1.2);
end

function amortiguador(ax, p0, p1)
L = p1(1) - p0(1); m = p0(1) + L/2; y = p0(2);
plot(ax, [p0(1) m-0.3], [y y], 'k-', [m+0.3 p1(1)], [y y], 'k-', 'LineWidth',1.2);
plot(ax, [m-0.3 m-0.3], [y-.5 y+.5], 'k-', 'LineWidth',1.2);
plot(ax, [m-0.6 m+0.3 m+0.3 m-0.6], [y+.7 y+.7 y-.7 y-.7], 'k-', 'LineWidth',1.2);
end

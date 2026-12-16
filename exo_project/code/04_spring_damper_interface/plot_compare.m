%% plot_compare.m - Plots no-exo vs exo (COT and activations).
% Compara el caso sin exo vs el caso con exo (resultado de run_noexo_and_K.m):
%   - coste metabolico (barras)
%   - activaciones musculares a lo largo de la zancada
%   - angulo de tobillo (chequeo de signo/cinematica)
% Tambien imprime una tabla de activacion media por musculo.
%
% Para comparar otros casos, edita sv_base / sv_exo / label_exo abajo.

clear; close all; clc;

%% --- RUTAS ---
res_root = 'C:\PredSim\exo_project\PredSimResults\test_sebastian_k';
idx_file = fullfile(res_root,'compare','compare_index.mat');
if isfile(idx_file)
    I = load(idx_file);  sv_base = I.sv_base;  sv_exo = I.sv_exo;  label_exo = I.label_exo;
else
    error('No existe %s. Corre run_noexo_and_K.m o define sv_base/sv_exo a mano.', idx_file);
end
% sv_base = '...\no_exo\xxx.mat';  sv_exo = '...\k2\xxx.mat';  label_exo = 'K=150';  % <- manual

% Patrones (regex) por musculo: cubren nombres tipo gait2392 (med_gas_r) y Rajagopal (gasmed_r)
muscles = {'^soleus_r$', '^(med_gas|gasmed)_r$', '^(lat_gas|gaslat)_r$', '^(tib_ant|tibant)_r$', ...
           '^(vas_med|vasmed)_r$', '^(rect_fem|recfem)_r$', '^(bifemlh|bflh)_r$', '^(glut_max2|glmax2|glut_max1|glmax1)_r$'};
coord   = 'ankle_angle_r';

Rb = load(sv_base,'R').R;   Re = load(sv_exo,'R').R;
c_base = [0.45 0.45 0.45];  c_exo = [0.85 0.33 0.10];

%% --- COSTE METABOLICO ---
mb = get_metabolic(Rb);  me = get_metabolic(Re);
fprintf('\nCoste metabolico: sin exo %.4f | %s %.4f | reduccion %+.2f%%\n', ...
        mb, label_exo, me, 100*(mb-me)/mb);

f1 = figure('Color','w','Position',[50 50 420 420]);
b = bar([1 2], [mb me], 0.6, 'FaceColor','flat');
b.CData(1,:) = c_base;  b.CData(2,:) = c_exo;
set(gca,'XTickLabel',{'Sin exo', label_exo},'FontSize',10); grid on; box on;
ylabel('Coste metabolico (Bhargava 2004)');
text(2, me, sprintf('%+.1f%%', 100*(mb-me)/mb), 'HorizontalAlignment','center','VerticalAlignment','bottom');
ylim([0 max([mb me])*1.15]);
title('Coste metabolico');
saveas(f1, fullfile(res_root,'compare','cot.png'));

%% --- ACTIVACIONES MUSCULARES ---
found = {};  A = struct();
fprintf('\nMusculos disponibles (pierna derecha):\n   %s\n', strjoin(Rb.colheaders.muscles(endsWith(Rb.colheaders.muscles,'_r')), ', '));
for k = 1:numel(muscles)
    nm = resolve_muscle(Rb, muscles{k});
    if isempty(nm), fprintf('   (sin coincidencia para %s)\n', muscles{k}); continue; end
    [ab, ok1] = muscle_a(Rb, nm);  [ae, ok2] = muscle_a(Re, nm);
    if ok1 && ok2, found{end+1} = nm; A.(nm) = {ab, ae}; end %#ok<SAGROW>
end
if isempty(found)
    disp('Musculos disponibles:'); disp(Rb.colheaders.muscles(:)');
    error('Ningun musculo de la lista coincide; edita la lista "muscles".');
end

n = numel(found);  nc = min(n,3);  nr = ceil(n/nc);
f2 = figure('Color','w','Position',[50 50 430*nc 300*nr]);
fprintf('\n%-10s %12s %12s %8s | %8s %8s\n','Musculo','media base','media exo','cambio','pico b','pico e');
for k = 1:n
    ab = A.(found{k}){1};  ae = A.(found{k}){2};
    subplot(nr,nc,k); hold on; grid on; box on;
    plot(linspace(0,100,numel(ab)), ab, 'Color', c_base, 'LineWidth', 2, 'DisplayName','Sin exo');
    plot(linspace(0,100,numel(ae)), ae, 'Color', c_exo,  'LineWidth', 2, 'DisplayName', label_exo);
    xlabel('Ciclo de marcha [%]'); ylabel('Activacion [-]'); title(strrep(found{k},'_','\_'));
    if k == 1, legend('Location','best'); end
    fprintf('%-10s %12.4f %12.4f %+7.1f%% | %8.3f %8.3f\n', found{k}, mean(ab), mean(ae), ...
            100*(mean(ae)-mean(ab))/mean(ab), max(ab), max(ae));
end
sgtitle('Activaciones musculares: sin exo vs con exo');
saveas(f2, fullfile(res_root,'compare','activaciones.png'));

%% --- ANGULO DE TOBILLO ---
qb = col(Rb, coord);  qe = col(Re, coord);
f3 = figure('Color','w','Position',[50 50 520 380]); hold on; grid on; box on;
plot(linspace(0,100,numel(qb)), qb, 'Color', c_base, 'LineWidth', 2, 'DisplayName','Sin exo');
plot(linspace(0,100,numel(qe)), qe, 'Color', c_exo,  'LineWidth', 2, 'DisplayName', label_exo);
xlabel('Ciclo de marcha [%]'); ylabel([strrep(coord,'_','\_') ' [deg]']);
title('Angulo de tobillo (dorsiflexion +)'); legend('Location','best');
saveas(f3, fullfile(res_root,'compare','tobillo.png'));
fprintf('\nTobillo: base min %.1f / max %.1f deg | exo min %.1f / max %.1f deg\n', min(qb), max(qb), min(qe), max(qe));
fprintf('PNG en %s\n', fullfile(res_root,'compare'));

%% ================= FUNCIONES LOCALES =================
function nm = resolve_muscle(R, pattern)
    nm = '';
    try
        names = R.colheaders.muscles;
        hit = find(~cellfun(@isempty, regexp(names, pattern, 'once')), 1);
        if ~isempty(hit), nm = names{hit}; end
    catch
    end
end

function [a, ok] = muscle_a(R, name)
    a = [];  ok = false;
    try
        idx = find(strcmp(R.colheaders.muscles, name), 1);
        if ~isempty(idx), a = R.muscles.a(:,idx);  ok = true; end
    catch
    end
end

function q = col(R, coord)
    nQ = size(R.kinematics.Qs,2);  idx = [];
    fn = fieldnames(R.colheaders);
    for f = 1:numel(fn)
        h = R.colheaders.(fn{f});
        if iscellstr(h) && numel(h) == nQ && any(strcmp(h, coord))
            idx = find(strcmp(h, coord), 1);  break
        end
    end
    if isempty(idx), error('No encontre %s en R.colheaders.', coord); end
    q = R.kinematics.Qs(:,idx);   q = q(:);
end

function m = get_metabolic(R)
    m = get_field(R, {'metabolics.Bhargava2004.cost_of_transport', ...
                      'metabolics.Bhargava2004.cost_per_distance', ...
                      'metabolics.cost_of_transport'}, NaN);
    if ~isnan(m), m = m(1); return; end
    if ~isfield(R,'metabolics'), error('R no tiene el campo metabolics.'); end
    found = scan_struct(R.metabolics, 'metabolics');
    if isempty(found), disp(R.metabolics); error('Sin escalares de coste en R.metabolics.'); end
    names = found(:,1);  vals = found(:,2);
    iscost = contains(lower(names),'cost') | contains(lower(names),'cot');
    pick = find(iscost & contains(lower(names),'bhargava'), 1);
    if isempty(pick), pick = find(iscost, 1); end
    if isempty(pick), pick = 1; end
    persistent shown
    if isempty(shown)
        fprintf('Campos metabolicos encontrados:\n');
        for k = 1:numel(names), fprintf('   %s = %g\n', names{k}, vals{k}); end
        fprintf('--> uso: %s\n', names{pick});  shown = true;
    end
    m = vals{pick};
end

function out = scan_struct(s, prefix)
    out = cell(0,2);  fn = fieldnames(s);
    for k = 1:numel(fn)
        v = s.(fn{k});  nm = [prefix '.' fn{k}];
        if isstruct(v),                      out = [out; scan_struct(v, nm)]; %#ok<AGROW>
        elseif isnumeric(v) && isscalar(v),  out(end+1,:) = {nm, double(v)}; %#ok<AGROW>
        end
    end
end

function v = get_field(R, candidates, default)
    v = default;
    for c = 1:numel(candidates)
        parts = strsplit(candidates{c}, '.');  x = R;  ok = true;
        for p = 1:numel(parts)
            if isstruct(x) && isfield(x, parts{p}), x = x.(parts{p}); else, ok = false; break; end
        end
        if ok, v = x; return; end
    end
end

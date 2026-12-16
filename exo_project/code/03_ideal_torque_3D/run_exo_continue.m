%% run_exo_continue.m - Continues the Mp sweep up to 1.00 and 1.15.
% Continuacion en Mp (1.00 y 1.15) con peak_time = 49.5.
% Cadena de hot start: sweep\pk49p5_Mp0p85 -> Mp1p00 -> Mp1p15.
% El estado del solver se lee de 'stats' dentro del .mat de PredSim.
%
% Requiere ankleExoZhang2017_shift.m (con "+ phase_shift") en exo_project.

clear; close all; clc;
import org.opensim.modeling.*
setenv('PATH', ['C:\hsl;' getenv('PATH')]);

%% --- CONFIG ---
cfg.pathRepo     = 'C:\PredSim';
cfg.zhang_path   = 'C:\Users\rickh\Downloads\aal5054_zhang_sm_data_s2';
cfg.settingsBase = 'Falisse_et_al_2022';
cfg.res_root     = fullfile(cfg.pathRepo,'exo_project','PredSimResults','test_sebastian_k');
cfg.sweep_dir    = fullfile(cfg.res_root,'sweep');
cfg.cont_dir     = fullfile(cfg.res_root,'continue');
cfg.v_target     = 1.25;
cfg.lin_solver   = 'ma57';
cfg.fun_name     = 'ankleExoZhang2017_shift';
cfg.peak_time    = 49.5;
cfg.rise_time    = 29.5;
cfg.fall_time    = 9.1;

subj_exo = 'Falisse_et_al_2022_exo';
osim_exo = fullfile(cfg.pathRepo,'exo_project','Subjects',subj_exo,[subj_exo '.osim']);
assert(isfile(osim_exo), 'No existe %s', osim_exo);

C = struct('name', {'Mp1p00','Mp1p15'}, 'Mp', {1.00, 1.15});

%% --- PREPARACION ---
addpath(cfg.pathRepo);
addpath(fullfile(cfg.pathRepo,'DefaultSettings'));
addpath(genpath(fullfile(cfg.pathRepo,'exo_project')));
addpath(cfg.zhang_path);
rehash;
assert(~isempty(which(cfg.fun_name)), 'No se encuentra %s.m en el path', cfg.fun_name);
if ~exist(cfg.cont_dir,'dir'), mkdir(cfg.cont_dir); end

mass_human = model_mass(osim_exo);
fprintf('Continuacion en Mp. Masa: %.2f kg\n', mass_human);

prev_dir = fullfile(cfg.sweep_dir,'pk49p5_Mp0p85');

%% --- BUCLE (cadena de hot start) ---
for k = 1:numel(C)
    dest = fullfile(cfg.cont_dir, C(k).name);
    ruta_ig = fullfile(prev_dir,'Falisse_et_al_2022_exo_v1.mot');
    assert(isfile(ruta_ig), 'No se encontro el hot start: %s', ruta_ig);

    if has_result(dest)
        fprintf('\n[%s] ya tiene resultado: se salta.\n', C(k).name);
        prev_dir = dest;
        continue
    end
    if ~exist(dest,'dir'), mkdir(dest); end

    fprintf('\n=== %s (Mp=%.2f, pico = %.1f Nm) | hot start: %s ===\n', ...
        C(k).name, C(k).Mp, C(k).Mp*mass_human, ruta_ig);

    S = initializeSettings(cfg.settingsBase);
    S.subject.name         = subj_exo;
    S.misc.save_folder     = dest;
    S.solver.linear_solver = cfg.lin_solver;
    S.misc.v_pelvis_x_trgt = cfg.v_target;

    exo = struct();
    exo.function_name         = cfg.fun_name;
    exo.dependencies_path     = cfg.zhang_path;
    exo.peak_torque           = C(k).Mp * mass_human;
    exo.peak_time             = cfg.peak_time;
    exo.rise_time             = cfg.rise_time;
    exo.fall_time             = cfg.fall_time;
    exo.plotAssistanceProfile = false;
    exo.left_right = 'r';  S.orthosis.settings{1} = exo;
    exo.left_right = 'l';  S.orthosis.settings{2} = exo;

    S.subject.IGset.guess_from_other_model = 0;
    S.solver.IG_selection = ruta_ig;
    S.solver.IG_selection_gaitCyclePercent = 100;

    try
        runPredSim(S, osim_exo);
    catch ME
        fprintf('ERROR en %s: %s\n', C(k).name, ME.message);
        break   % la cadena depende del paso anterior
    end
    prev_dir = dest;
end

%% --- TABLA (incluye referencias del barrido con peak = 49.5) ---
names = {'Mp0p40','Mp0p55','Mp0p70','Mp0p85','Mp1p00','Mp1p15'};
Mps   = [0.40 0.55 0.70 0.85 1.00 1.15];
dirs  = {fullfile(cfg.sweep_dir,'pk49p5_Mp0p40'), ...
         fullfile(cfg.res_root,'direct_fix2'), ...
         fullfile(cfg.sweep_dir,'pk49p5_Mp0p70'), ...
         fullfile(cfg.sweep_dir,'pk49p5_Mp0p85'), ...
         fullfile(cfg.cont_dir,'Mp1p00'), ...
         fullfile(cfg.cont_dir,'Mp1p15')};

Rb = load_R(fullfile(cfg.res_root,'baselines','without_exo'));
cot_b = get_cot(Rb);
[~, tib_b] = exo_metrics(Rb, false);

n = numel(names);
cot = nan(n,1); red = nan(n,1); Wp = nan(n,1); tib = nan(n,1);
status = repmat({'sin resultado'}, n, 1);
for i = 1:n
    R = load_R(dirs{i});
    if isempty(R), continue; end
    cot(i) = get_cot(R);
    red(i) = 100*(cot_b - cot(i))/cot_b;
    [Wp(i), tib(i)] = exo_metrics(R, true);
    status{i} = solver_status(dirs{i});
end

pico_Nm = Mps(:)*mass_human;
T = table(names(:), Mps(:), pico_Nm, cot, red, Wp, tib, status, ...
    'VariableNames', {'caso','Mp','pico_exo_Nm','COT','reduccion_pct','trabajo_pos_exo_J','tib_ant_act','solver'});
fprintf('\nCOT baseline = %.4f | tib_ant_r baseline = %.3f\n\n', cot_b, tib_b);
disp(T);
writetable(T, fullfile(cfg.cont_dir,'continue_resultados.csv'));
fprintf('Tabla guardada en %s\n', fullfile(cfg.cont_dir,'continue_resultados.csv'));

%% ================= FUNCIONES LOCALES =================
function m = model_mass(osim_p)
    model = org.opensim.modeling.Model(osim_p);  model.initSystem();
    m = 0;
    for b = 0:model.getBodySet().getSize()-1
        m = m + model.getBodySet().get(b).get_mass();
    end
end

function tf = has_result(folder)
    tf = false;
    if ~isfolder(folder), return; end
    tf = ~isempty(dir(fullfile(folder,'*.mat')));
end

function f = newest_mat(folder)
    f = '';
    m = dir(fullfile(folder,'*.mat'));
    if isempty(m), return; end
    [~,i] = max([m.datenum]);
    f = fullfile(folder, m(i).name);
end

function R = load_R(folder)
    R = [];
    f = newest_mat(folder);
    if isempty(f), return; end
    S = load(f, 'R');
    R = S.R;
end

function c = get_cot(R)
    c = NaN;
    try, c = R.metabolics.Bhargava2004.COT(1); catch, end
end

function s = solver_status(folder)
    s = 'sin stats';
    f = newest_mat(folder);
    if isempty(f), return; end
    v = whos('-file', f);
    if ~any(strcmp({v.name},'stats')), return; end
    D = load(f, 'stats');
    s = '';
    if isfield(D.stats,'return_status'), s = char(string(D.stats.return_status)); end
    if isfield(D.stats,'success') && ~D.stats.success, s = [s ' (NO exitoso)']; end
    if isempty(s), s = 'stats sin campos conocidos'; end
end

function [Wp, tib] = exo_metrics(R, has_exo)
    Wp = NaN; tib = NaN;
    coords = R.colheaders.coordinates;
    if has_exo
        T  = 1/R.spatiotemp.stride_freq;
        dt = T/99;
        pct = linspace(0,100,100)';
        Wp = 0;
        for s = {'r','l'}
            i  = find(strcmp(coords, ['ankle_angle_' s{1}]));
            Te = R.orthosis.combined.T_coord(:,i);
            w  = gradient(deg2rad(R.kinematics.Qs(:,i)), dt);
            P  = Te .* w;
            Wp = Wp + trapz(pct/100*T, max(P,0));
        end
    end
    j = find(contains(R.colheaders.muscles, 'tib_ant_r'), 1);
    if ~isempty(j), tib = mean(R.muscles.a(:,j)); end
end

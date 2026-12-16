%% run_exo_PC.m - Runs with the Poggensee & Collins parameters (Mp = 0.68 Nm/kg).
% Simulaciones con los parametros del documento del proyecto
% (Poggensee & Collins, Sci. Robot.): tp = 54.1, tr = 27.9, tf = 9.6, Mp = 0.68 Nm/kg.
%
% IMPORTANTE: Mp se multiplica por la masa del HUMANO (modelo original, 62 kg),
% no por la masa del modelo con exo (67.987 kg), que fue lo que se uso antes.
%
% Casos:
%   PC_exoModel : modelo con exo + torque PC.      Hot start: sweep Mp0.70.   -> SO4 (compara vs ctrl1)
%   PC_base_half: modelo original, medio torque.   Hot start: baseline.       (paso intermedio)
%   PC_base_full: modelo original, torque PC.      Hot start: PC_base_half.   -> SO2 (compara vs ctrl0)
%
% Requiere ankleExoZhang2017_shift.m (con "+ phase_shift") en exo_project.
% Cambia run_cases para correr solo algunos (p. ej. [1] para el caso SO4 primero).

clear; close all; clc;
import org.opensim.modeling.*
setenv('PATH', ['C:\hsl;' getenv('PATH')]);

%% --- CONFIG ---
run_cases = [1 2 3];

cfg.pathRepo     = 'C:\PredSim';
cfg.zhang_path   = 'C:\Users\rickh\Downloads\aal5054_zhang_sm_data_s2';
cfg.settingsBase = 'Falisse_et_al_2022';
cfg.res_root     = fullfile(cfg.pathRepo,'exo_project','PredSimResults','test_sebastian_k');
cfg.ctrl_dir     = fullfile(cfg.res_root,'controls');
cfg.out_dir      = fullfile(cfg.res_root,'PC_params');
cfg.v_target     = 1.25;
cfg.lin_solver   = 'ma57';
cfg.fun_name     = 'ankleExoZhang2017_shift';
cfg.Mp           = 0.68;     % Nm/kg de masa del humano
cfg.peak_time    = 54.1;
cfg.rise_time    = 27.9;
cfg.fall_time    = 9.6;

subj_exo  = 'Falisse_et_al_2022_exo';
subj_base = 'Falisse_et_al_2022';
osim_exo  = fullfile(cfg.pathRepo,'exo_project','Subjects',subj_exo,[subj_exo '.osim']);
cand = {fullfile(cfg.pathRepo,'Subjects',subj_base,[subj_base '.osim']), ...
        fullfile(cfg.pathRepo,'exo_project','Subjects',subj_base,[subj_base '.osim'])};
osim_base = '';
for i = 1:numel(cand)
    if isfile(cand{i}), osim_base = cand{i}; break; end
end
assert(isfile(osim_exo), 'No existe %s', osim_exo);
assert(~isempty(osim_base), 'No encuentro el .osim original de Falisse');

%% --- PREPARACION ---
addpath(cfg.pathRepo);
addpath(fullfile(cfg.pathRepo,'DefaultSettings'));
addpath(genpath(fullfile(cfg.pathRepo,'exo_project')));
addpath(cfg.zhang_path);
rehash;
assert(~isempty(which(cfg.fun_name)), 'No se encuentra %s.m en el path', cfg.fun_name);
if ~exist(cfg.out_dir,'dir'), mkdir(cfg.out_dir); end

mass_human = model_mass(osim_base);
peak_full  = cfg.Mp * mass_human;
fprintf('Masa humano: %.2f kg | torque pico PC: %.2f Nm\n', mass_human, peak_full);

hot_base = fullfile(cfg.res_root,'baselines','without_exo','Falisse_et_al_2022_v1.mot');
hot_exo  = fullfile(cfg.res_root,'sweep','pk49p5_Mp0p70','Falisse_et_al_2022_exo_v1.mot');
hot_half = fullfile(cfg.out_dir,'PC_base_half','Falisse_et_al_2022_v1.mot');

C = struct( ...
  'name', {'PC_exoModel','PC_base_half','PC_base_full'}, ...
  'osim', {osim_exo, osim_base, osim_base}, ...
  'subj', {subj_exo, subj_base, subj_base}, ...
  'peak', {peak_full, 0.5*peak_full, peak_full}, ...
  'hot',  {hot_exo, hot_base, hot_half});

%% --- BUCLE ---
for k = run_cases
    dest = fullfile(cfg.out_dir, C(k).name);
    if has_result(dest)
        fprintf('\n[%s] ya tiene resultado: se salta.\n', C(k).name);
        continue
    end
    if ~isfile(C(k).hot)
        fprintf('\n[%s] falta el hot start %s. Se omite.\n', C(k).name, C(k).hot);
        continue
    end
    if ~exist(dest,'dir'), mkdir(dest); end
    fprintf('\n=== %s | pico %.1f Nm | hot start: %s ===\n', C(k).name, C(k).peak, C(k).hot);

    S = initializeSettings(cfg.settingsBase);
    S.subject.name         = C(k).subj;
    S.misc.save_folder     = dest;
    S.solver.linear_solver = cfg.lin_solver;
    S.misc.v_pelvis_x_trgt = cfg.v_target;

    exo = struct();
    exo.function_name         = cfg.fun_name;
    exo.dependencies_path     = cfg.zhang_path;
    exo.peak_torque           = C(k).peak;
    exo.peak_time             = cfg.peak_time;
    exo.rise_time             = cfg.rise_time;
    exo.fall_time             = cfg.fall_time;
    exo.plotAssistanceProfile = false;
    exo.left_right = 'r';  S.orthosis.settings{1} = exo;
    exo.left_right = 'l';  S.orthosis.settings{2} = exo;

    S.subject.IGset.guess_from_other_model = 0;
    S.solver.IG_selection = C(k).hot;
    S.solver.IG_selection_gaitCyclePercent = 100;

    try
        runPredSim(S, C(k).osim);
    catch ME
        fprintf('ERROR en %s: %s\n', C(k).name, ME.message);
    end
end

%% --- TABLA ---
names = {'ctrl0_base_noExo','ctrl1_exoModel_noExo','PC_base_half','PC_base_full','PC_exoModel'};
dirs  = {fullfile(cfg.ctrl_dir,'ctrl0_base_noExo'), fullfile(cfg.ctrl_dir,'ctrl1_exoModel_noExo'), ...
         fullfile(cfg.out_dir,'PC_base_half'), fullfile(cfg.out_dir,'PC_base_full'), ...
         fullfile(cfg.out_dir,'PC_exoModel')};
refs  = [NaN NaN 1 1 2];                       % fila de referencia sin torque (mismo modelo)
peaks = [0 0 0.5*peak_full peak_full peak_full];

n = numel(names);
cot = nan(n,1); red = nan(n,1); tib = nan(n,1);
status = repmat({'sin resultado'}, n, 1);
for i = 1:n
    R = load_R(dirs{i});
    if isempty(R), continue; end
    cot(i) = get_cot(R);
    j = find(contains(R.colheaders.muscles,'tib_ant_r'),1);
    if ~isempty(j), tib(i) = mean(R.muscles.a(:,j)); end
    status{i} = solver_status(dirs{i});
end
for i = 1:n
    if ~isnan(refs(i)), red(i) = 100*(cot(refs(i)) - cot(i))/cot(refs(i)); end
end
T = table(names(:), peaks(:), cot, red, tib, status, ...
    'VariableNames', {'caso','pico_Nm','COT','reduccion_vs_sin_torque_pct','tib_ant_act','solver'});
disp(T);
writetable(T, fullfile(cfg.out_dir,'PC_resultados.csv'));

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

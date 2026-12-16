%% run_exo_controls.m - Control cases: separates the effect of exo mass from the effect of torque.
% Controles para aislar si la baja reduccion de COT viene del modelo exo
% (masa/inercia agregadas en el .osim) o del torque en si.
%
%   ctrl0_base_noExo   : modelo Falisse ORIGINAL, sin exo.        Debe reproducir el baseline (4.2195).
%   ctrl1_exoModel_noExo: modelo con exo (.osim exo), SIN torque. Mide el efecto de la masa/inercia del exo.
%   ctrl2_base_withExo : modelo Falisse ORIGINAL, con el mismo    Mide la reduccion sin el peso del exo.
%                        torque absoluto que direct Mp=0.85.
%
% Todos parten del hot start del baseline y usan los mismos settings.
% Requiere ankleExoZhang2017_shift.m (con "+ phase_shift") en exo_project.

clear; close all; clc;
import org.opensim.modeling.*
setenv('PATH', ['C:\hsl;' getenv('PATH')]);

%% --- CONFIG ---
cfg.pathRepo     = 'C:\PredSim';
cfg.zhang_path   = 'C:\Users\rickh\Downloads\aal5054_zhang_sm_data_s2';
cfg.settingsBase = 'Falisse_et_al_2022';
cfg.res_root     = fullfile(cfg.pathRepo,'exo_project','PredSimResults','test_sebastian_k');
cfg.out_dir      = fullfile(cfg.res_root,'controls');
cfg.v_target     = 1.25;
cfg.lin_solver   = 'ma57';
cfg.fun_name     = 'ankleExoZhang2017_shift';
cfg.Mp           = 0.85;
cfg.peak_time    = 49.5;
cfg.rise_time    = 29.5;
cfg.fall_time    = 9.1;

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
assert(~isempty(osim_base), ['No encuentro el .osim original de Falisse. ' ...
    'Ponlo a mano en osim_base. Probe: %s | %s'], cand{1}, cand{2});

ruta_ig = fullfile(cfg.res_root,'baselines','without_exo','Falisse_et_al_2022_v1.mot');
assert(isfile(ruta_ig), 'No se encontro el hot start: %s', ruta_ig);

%% --- PREPARACION ---
addpath(cfg.pathRepo);
addpath(fullfile(cfg.pathRepo,'DefaultSettings'));
addpath(genpath(fullfile(cfg.pathRepo,'exo_project')));
addpath(cfg.zhang_path);
rehash;
assert(~isempty(which(cfg.fun_name)), 'No se encuentra %s.m en el path', cfg.fun_name);
if ~exist(cfg.out_dir,'dir'), mkdir(cfg.out_dir); end

mass_exo  = model_mass(osim_exo);
mass_base = model_mass(osim_base);
peak_abs  = cfg.Mp * mass_exo;     % mismo torque absoluto que la corrida de Mp=0.85
fprintf('\nMasa modelo original : %.3f kg\n', mass_base);
fprintf('Masa modelo con exo  : %.3f kg\n', mass_exo);
fprintf('Diferencia           : %.3f kg\n', mass_exo - mass_base);
fprintf('Torque pico absoluto : %.2f Nm\n\n', peak_abs);

% name | osim | sujeto | con torque | guess_from_other_model
C = struct( ...
  'name',  {'ctrl0_base_noExo','ctrl1_exoModel_noExo','ctrl2_base_withExo'}, ...
  'osim',  {osim_base, osim_exo, osim_base}, ...
  'subj',  {subj_base, subj_exo, subj_base}, ...
  'exo',   {false, false, true}, ...
  'other', {0, 1, 0});

%% --- BUCLE ---
for k = 1:numel(C)
    dest = fullfile(cfg.out_dir, C(k).name);
    if has_result(dest)
        fprintf('\n[%s] ya tiene resultado: se salta (borra la carpeta para repetir).\n', C(k).name);
        continue
    end
    if ~exist(dest,'dir'), mkdir(dest); end
    fprintf('\n=== %s ===\n', C(k).name);

    S = initializeSettings(cfg.settingsBase);
    S.subject.name         = C(k).subj;
    S.misc.save_folder     = dest;
    S.solver.linear_solver = cfg.lin_solver;
    S.misc.v_pelvis_x_trgt = cfg.v_target;

    if C(k).exo
        exo = struct();
        exo.function_name         = cfg.fun_name;
        exo.dependencies_path     = cfg.zhang_path;
        exo.peak_torque           = peak_abs;
        exo.peak_time             = cfg.peak_time;
        exo.rise_time             = cfg.rise_time;
        exo.fall_time             = cfg.fall_time;
        exo.plotAssistanceProfile = false;
        exo.left_right = 'r';  S.orthosis.settings{1} = exo;
        exo.left_right = 'l';  S.orthosis.settings{2} = exo;
    end

    S.subject.IGset.guess_from_other_model = C(k).other;
    S.solver.IG_selection = ruta_ig;
    S.solver.IG_selection_gaitCyclePercent = 100;

    try
        runPredSim(S, C(k).osim);
    catch ME
        fprintf('ERROR en %s: %s\n', C(k).name, ME.message);
    end
end

%% --- TABLA ---
names = {'baseline (guardado)','ctrl0_base_noExo','ctrl1_exoModel_noExo','ctrl2_base_withExo','exo 0.85 (sweep)'};
dirs  = {fullfile(cfg.res_root,'baselines','without_exo'), ...
         fullfile(cfg.out_dir,'ctrl0_base_noExo'), ...
         fullfile(cfg.out_dir,'ctrl1_exoModel_noExo'), ...
         fullfile(cfg.out_dir,'ctrl2_base_withExo'), ...
         fullfile(cfg.res_root,'sweep','pk49p5_Mp0p85')};

Rb = load_R(dirs{1});
cot_b = get_cot(Rb);
n = numel(names);
cot = nan(n,1); red = nan(n,1); mass = nan(n,1); tib = nan(n,1);
status = repmat({'sin resultado'}, n, 1);
for i = 1:n
    R = load_R(dirs{i});
    if isempty(R), continue; end
    cot(i)  = get_cot(R);
    red(i)  = 100*(cot_b - cot(i))/cot_b;
    try, mass(i) = R.misc.body_mass; catch, end
    j = find(contains(R.colheaders.muscles,'tib_ant_r'),1);
    if ~isempty(j), tib(i) = mean(R.muscles.a(:,j)); end
    status{i} = solver_status(dirs{i});
end
T = table(names(:), cot, red, mass, tib, status, ...
    'VariableNames', {'caso','COT','cambio_vs_baseline_pct','body_mass_kg','tib_ant_act','solver'});
fprintf('\nCOT baseline guardado = %.4f\n\n', cot_b);
disp(T);
writetable(T, fullfile(cfg.out_dir,'controls_resultados.csv'));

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

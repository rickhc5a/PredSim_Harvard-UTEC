%% run_exo_direct.m - Exo run without homotopy, starting from the no-exo solution.
% Corrida directa (sin homotopia) del exoesqueleto de tobillo.
% Hot start: solucion del baseline sin exo (Falisse_et_al_2022_v1.mot).
% Usa ankleExoZhang2017_shift (perfil de Zhang con fase corregida).

clear; close all; clc;
import org.opensim.modeling.*
setenv('PATH', ['C:\hsl;' getenv('PATH')]);

%% --- CONFIG ---
cfg.pathRepo     = 'C:\PredSim';
cfg.zhang_path   = 'C:\Users\rickh\Downloads\aal5054_zhang_sm_data_s2';
cfg.settingsBase = 'Falisse_et_al_2022';
cfg.res_root     = fullfile(cfg.pathRepo,'exo_project','PredSimResults','test_sebastian_k');
cfg.run_name     = 'direct_fix2';                       % carpeta nueva de salida
cfg.out_dir      = fullfile(cfg.res_root, cfg.run_name);
cfg.v_target     = 1.25;
cfg.lin_solver   = 'ma57';

cfg.Mp           = 0.55;      % Nm/kg (torque pico = Mp * masa)
cfg.exo.peak_time = 49.5;
cfg.exo.rise_time = 29.5;e
cfg.exo.fall_time = 9.1;
cfg.exo.function_name = 'ankleExoZhang2017_shift';

subj_exo = 'Falisse_et_al_2022_exo';
osim_exo = fullfile(cfg.pathRepo,'exo_project','Subjects',subj_exo, [subj_exo '.osim']);
assert(isfile(osim_exo), 'No existe %s', osim_exo);

% Hot start: baseline de Falisse sin exo
ruta_ig = fullfile(cfg.res_root,'baselines','without_exo','Falisse_et_al_2022_v1.mot');
assert(isfile(ruta_ig), 'No se encontro el HOT START MOT: %s', ruta_ig);

%% --- PREPARACION ---
addpath(cfg.pathRepo);
addpath(fullfile(cfg.pathRepo,'DefaultSettings'));
addpath(genpath(fullfile(cfg.pathRepo,'exo_project')));
addpath(cfg.zhang_path);
rehash;
assert(~isempty(which(cfg.exo.function_name)), ...
    'No se encuentra %s.m en el path (copiala a exo_project)', cfg.exo.function_name);
if ~exist(cfg.out_dir,'dir'), mkdir(cfg.out_dir); end

mass_human = model_mass(osim_exo);
fprintf('Corrida directa. Masa: %.2f kg | Mp = %.2f | pico = %.2f Nm\n', ...
    mass_human, cfg.Mp, cfg.Mp*mass_human);
fprintf('>>> HOT START MOT: %s\n', ruta_ig);

%% --- SETTINGS ---
S = initializeSettings(cfg.settingsBase);
S.subject.name         = subj_exo;
S.misc.save_folder     = cfg.out_dir;
S.solver.linear_solver = cfg.lin_solver;
S.misc.v_pelvis_x_trgt = cfg.v_target;

exo = struct();
exo.function_name         = cfg.exo.function_name;
exo.dependencies_path     = cfg.zhang_path;
exo.peak_torque           = cfg.Mp * mass_human;
exo.peak_time             = cfg.exo.peak_time;
exo.rise_time             = cfg.exo.rise_time;
exo.fall_time             = cfg.exo.fall_time;
exo.plotAssistanceProfile = false;
exo.left_right = 'r';  S.orthosis.settings{1} = exo;
exo.left_right = 'l';  S.orthosis.settings{2} = exo;

S.subject.IGset.guess_from_other_model = 1;
S.solver.IG_selection = ruta_ig;
S.solver.IG_selection_gaitCyclePercent = 100;

%% --- CORRER ---
runPredSim(S, osim_exo);

%% --- RESUMEN VS BASELINE ---
Rb = load_R(fullfile(cfg.res_root,'baselines','without_exo'));
Re = load_R(cfg.out_dir);
cot_b = get_cot(Rb);
cot_e = get_cot(Re);
fprintf('\n--- RESULTADO ---\n');
fprintf('COT baseline = %.4f\n', cot_b);
fprintf('COT con exo  = %.4f\n', cot_e);
fprintf('Reduccion    = %.2f %%\n', 100*(cot_b-cot_e)/cot_b);

%% ================= FUNCIONES LOCALES =================
function m = model_mass(osim_p)
    model = org.opensim.modeling.Model(osim_p);  model.initSystem();
    m = 0;
    for b = 0:model.getBodySet().getSize()-1
        m = m + model.getBodySet().get(b).get_mass();
    end
end

function R = load_R(folder)
    R = [];
    m = dir(fullfile(folder,'*.mat'));
    if isempty(m), return; end
    [~,i] = max([m.datenum]);
    S = load(fullfile(folder, m(i).name), 'R');
    R = S.R;
end

function c = get_cot(R)
    c = NaN;
    try, c = R.metabolics.Bhargava2004.COT(1); catch, end
end

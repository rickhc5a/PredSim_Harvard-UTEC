%% homotopy.m - Raises the exo torque in steps (Mp 0.15 -> 0.35 -> 0.55) so it converges.
% Implementa el escalado gradual (Homotopía) del torque del exoesqueleto
% para forzar una reducción masiva del COT sin congelar el solver.
% Paso 1: Mp = 0.15 | Paso 2: Mp = 0.35 | Paso 3: Mp = 0.55

clear; close all; clc;
import org.opensim.modeling.*
setenv('PATH', ['C:\hsl;' getenv('PATH')]);

%% --- CONFIG ---
cfg.pathRepo     = 'C:\PredSim';
cfg.zhang_path   = 'C:\Users\rickh\Downloads\aal5054_zhang_sm_data_s2';
cfg.settingsBase = 'Falisse_et_al_2022';
cfg.res_root     = fullfile(cfg.pathRepo,'exo_project','PredSimResults','test_sebastian_k');
cfg.out_dir      = fullfile(cfg.res_root,'homotopy'); % Carpeta nueva para la homotopía
cfg.v_target     = 1.25;
cfg.lin_solver   = 'ma57';

% Tiempos de Zhang optimizados para tu marcha
cfg.exo.peak_time = 49.5;
cfg.exo.rise_time = 29.5;
cfg.exo.fall_time = 9.1;

subj_exo = 'Falisse_et_al_2022_exo';
osim_exo = fullfile(cfg.pathRepo,'exo_project','Subjects',subj_exo, [subj_exo '.osim']);
assert(isfile(osim_exo), 'No existe %s', osim_exo);

% Definimos los 3 pasos de la homotopía
H = struct( ...
  'name', {'step1_low', 'step2_med', 'step3_high'}, ...
  'Mp',   {0.15, 0.35, 0.55} ...
);

%% --- PREPARACION ---
addpath(cfg.pathRepo);
addpath(fullfile(cfg.pathRepo,'DefaultSettings'));
addpath(genpath(fullfile(cfg.pathRepo,'exo_project')));
addpath(cfg.zhang_path);
rehash;
if ~exist(cfg.out_dir,'dir'), mkdir(cfg.out_dir); end

mass_human = model_mass(osim_exo);
fprintf('Iniciando Homotopía. Masa: %.2f kg\n', mass_human);
info_file = fullfile(cfg.out_dir,'homotopy_info.txt');

%% --- BUCLE DE HOMOTOPÍA ---
for k = 1:numel(H)
    dest = fullfile(cfg.out_dir, H(k).name);
    if has_result(dest)
        fprintf('\n[%s] ya existe resultado: NO se toca.\n', H(k).name);
        continue
    end
    if ~exist(dest,'dir'), mkdir(dest); end

    fprintf('\n=== Resolviendo %s (Mp = %.2f) ===\n', H(k).name, H(k).Mp);
    S = base_settings(cfg, subj_exo, dest);

    % Configurar el torque de este paso
    exo = struct();
    exo.function_name = 'ankleExoZhang2017_shift';
    exo.dependencies_path     = cfg.zhang_path;
    exo.peak_torque           = H(k).Mp * mass_human;
    exo.peak_time             = cfg.exo.peak_time;
    exo.rise_time             = cfg.exo.rise_time;
    exo.fall_time             = cfg.exo.fall_time;
    exo.plotAssistanceProfile = false;
    exo.left_right = 'r';  S.orthosis.settings{1} = exo;
    exo.left_right = 'l';  S.orthosis.settings{2} = exo;

    % --- HOT START: SIEMPRE USAR ARCHIVOS .mot ---
    if k == 1
        % Paso 1: baseline sin exoesqueleto
        ruta_ig = fullfile(cfg.res_root, 'baselines', ...
            'without_exo', 'Falisse_et_al_2022_v1.mot');

        S.subject.IGset.guess_from_other_model = 1;

    else
        % Pasos 2 y 3: usar el .mot del paso anterior
        ruta_ig = fullfile(cfg.out_dir, H(k-1).name, ...
            'Falisse_et_al_2022_exo_v1.mot');

        S.subject.IGset.guess_from_other_model = 0;
    end

    if ~isfile(ruta_ig)
        error('No se encontró el HOT START MOT: %s', ruta_ig);
    end

    fprintf('>>> HOT START MOT: %s\n', ruta_ig);

    S.solver.IG_selection = ruta_ig;
    S.solver.IG_selection_gaitCyclePercent = 100;

    

    runPredSim(S, osim_exo);
    lock_files(dest);
    log_info(info_file, H(k), cfg, mass_human, 'resuelto');
end

%% --- RESUMEN DE RESULTADOS ---
fprintf('\n--- RESULTADOS DE LA HOMOTOPÍA ---\n');
for k = 1:numel(H)
    dest = fullfile(cfg.out_dir, H(k).name);
    R = load_R(dest);
    if isempty(R), continue; end
    fprintf('%-13s (Mp=%.2f): COT = %.4f J/m\n', H(k).name, H(k).Mp, get_cot(R));
end

%% ================= FUNCIONES LOCALES =================
function S = base_settings(cfg, subject, save_folder)
    S = initializeSettings(cfg.settingsBase);
    S.subject.name     = subject;
    S.misc.save_folder = save_folder;
    S.solver.linear_solver = cfg.lin_solver;
    S.misc.v_pelvis_x_trgt = cfg.v_target;
end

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
    m = dir(fullfile(folder,'*.mat'));
    if ~isempty(m), m = m(~strcmp({m.name},'exo_diag.mat')); end
    tf = ~isempty(m);
end

function lock_files(folder)
    for pat = {'*.mat','*.mot','*.txt'}
        f = dir(fullfile(folder, pat{1}));
        for k = 1:numel(f), fileattrib(fullfile(f(k).folder, f(k).name), '-w'); end
    end
end

function log_info(info_file, Hk, cfg, mass_human, how)
    fid = fopen(info_file,'a');
    fprintf(fid, '[%s] %s | Mp=%.2f | %s\n', datestr(now,'yyyy-mm-dd HH:MM'), Hk.name, Hk.Mp, how);
    fclose(fid);
end

function R = load_R(folder)
    R = [];
    m = dir(fullfile(folder,'*.mat'));
    if ~isempty(m), m = m(~strcmp({m.name},'exo_diag.mat')); end
    if isempty(m), return; end
    [~,i] = max([m.datenum]);
    S = load(fullfile(folder, m(i).name), 'R');
    R = S.R;
end

function m = get_cot(R)
    m = NaN;
    try, m = R.metabolics.Bhargava2004.COT(1); catch, end
end
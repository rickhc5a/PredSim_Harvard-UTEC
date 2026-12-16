%% run_baselines.m - Runs the 3 baselines: no exo, exo off (mass only) and exo on (Zhang).
% Resuelve los 3 baselines INAMOVIBLES (ninguno tiene soft tissue):
%   without_exo : modelo sin exo (Subjects\Falisse_et_al_2022), sin torque
%   with_exo_off: modelo con exo (masa/geometria), SIN torque
%   with_exo_on : modelo con exo + torque ideal de Zhang 2017 (ankleExoZhang2017)
% Salida: <res_root>\baselines\<nombre>\
% Reglas de inmutabilidad:
%   - Si una carpeta ya tiene resultado (.mat), NO se vuelve a resolver ni se sobreescribe.
%   - Los archivos resultantes se marcan como solo lectura.
%   - Para rehacer un baseline hay que borrar su carpeta a mano.
% Mismos ajustes en los 3: solver ma57, guess IK_Guess_Full_GC, v = 1.25 m/s.

clear; close all; clc;
import org.opensim.modeling.*
setenv('PATH', ['C:\hsl;' getenv('PATH')]);

%% --- CONFIG ---
cfg.pathRepo     = 'C:\PredSim';
cfg.zhang_path   = 'C:\Users\rickh\Downloads\aal5054_zhang_sm_data_s2';
cfg.settingsBase = 'Falisse_et_al_2022';
cfg.res_root     = fullfile(cfg.pathRepo,'exo_project','PredSimResults','test_sebastian_k');
cfg.out_dir      = fullfile(cfg.res_root,'baselines');
cfg.v_target     = 1.25;
cfg.lin_solver   = 'ma57';

cfg.exo.Mp        = 0.55;       % [Nm/kg], igual que en los barridos
cfg.exo.peak_time = 49.5;
cfg.exo.rise_time = 29.5;
cfg.exo.fall_time = 9.1;

% with_exo_off es identico a compare\no_exo (mismos ajustes). Si existe, se COPIA en vez de re-resolver (ahorra ~37 min).
cfg.reuse_exo_off_from = '';   % '' para forzar nueva resolucion

subj_noexo = 'Falisse_et_al_2022';
subj_exo   = 'Falisse_et_al_2022_exo';
osim_noexo = fullfile(cfg.pathRepo,'exo_project','Subjects',subj_noexo,[subj_noexo '.osim']);
osim_exo   = fullfile(cfg.pathRepo,'exo_project','Subjects',subj_exo,  [subj_exo   '.osim']);
assert(isfile(osim_noexo), 'No existe %s (ajusta la ruta del modelo sin exo)', osim_noexo);
assert(isfile(osim_exo),   'No existe %s', osim_exo);

% nombre | sujeto | osim | exo (none/zhang)
B = struct( ...
  'name',    {'without_exo','with_exo_off','with_exo_on'}, ...
  'subject', {subj_noexo,   subj_exo,      subj_exo}, ...
  'osim',    {osim_noexo,   osim_exo,      osim_exo}, ...
  'exo',     {'none',       'none',        'zhang'});

%% --- PREPARACION ---
addpath(cfg.pathRepo);
addpath(fullfile(cfg.pathRepo,'DefaultSettings'));
addpath(genpath(fullfile(cfg.pathRepo,'exo_project')));
addpath(cfg.zhang_path);
rehash;
if ~exist(cfg.out_dir,'dir'), mkdir(cfg.out_dir); end

% masa para el torque pico: la del modelo CON exo (igual que en los barridos)
mass_human = model_mass(osim_exo);
fprintf('Masa del modelo con exo: %.2f kg | pico de torque Zhang: %.2f Nm\n', mass_human, cfg.exo.Mp*mass_human);

info_file = fullfile(cfg.out_dir,'baselines_info.txt');

%% --- BASELINES ---
for c = 1:numel(B)
    dest = fullfile(cfg.out_dir, B(c).name);
    if has_result(dest)
        fprintf('\n[%s] ya existe resultado: NO se toca.\n', B(c).name);
        continue
    end
    if ~exist(dest,'dir'), mkdir(dest); end

    % with_exo_off: reutilizar el caso ya resuelto con los mismos ajustes
    if strcmp(B(c).name,'with_exo_off') && ~isempty(cfg.reuse_exo_off_from) && has_result(cfg.reuse_exo_off_from)
        fprintf('\n[%s] copiando desde %s\n', B(c).name, cfg.reuse_exo_off_from);
        copyfile(fullfile(cfg.reuse_exo_off_from,'*'), dest);
        lock_files(dest);
        log_info(info_file, B(c), cfg, mass_human, 'copiado de compare\no_exo');
        continue
    end

    fprintf('\n=== Resolviendo %s ===\n', B(c).name);
    S = base_settings(cfg, B(c).subject, dest);

    if strcmp(B(c).exo,'zhang')
        % 1. Configurar el Exoesqueleto con tus tiempos perfectos
        exo = struct();
        exo.function_name         = 'ankleExoZhang2017';
        exo.dependencies_path     = cfg.zhang_path;
        exo.peak_torque           = cfg.exo.Mp * mass_human;
        exo.peak_time             = cfg.exo.peak_time;
        exo.rise_time             = cfg.exo.rise_time;
        exo.fall_time             = cfg.exo.fall_time;
        exo.plotAssistanceProfile = false;
        exo.left_right = 'r';  S.orthosis.settings{1} = exo;
        exo.left_right = 'l';  S.orthosis.settings{2} = exo;

        % 2. Usamos el guess genérico de PredSim para evitar el "shock" matemático
        fprintf('>>> Usando guess genérico (IK_Guess_Full_GC.mot) para estabilidad inicial...\n');
    end

    runPredSim(S, B(c).osim);
    lock_files(dest);
    log_info(info_file, B(c), cfg, mass_human, 'resuelto');
end

%% --- RESUMEN ---
fprintf('\n--- BASELINES ---\n');
for c = 1:numel(B)
    dest = fullfile(cfg.out_dir, B(c).name);
    R = load_R(dest);
    if isempty(R), fprintf('%-13s (sin resultado)\n', B(c).name); continue; end
    q = coord_col(R, 'ankle_angle_r');
    fprintf('%-13s COT = %.4f | tobillo min %.1f / max %.1f deg\n', B(c).name, get_cot(R), min(q), max(q));
    mots = dir(fullfile(dest,'*.mot'));
    for k = 1:numel(mots), fprintf('              .mot: %s\n', fullfile(mots(k).folder, mots(k).name)); end
end

%% ================= FUNCIONES LOCALES =================
function S = base_settings(cfg, subject, save_folder)
    S = initializeSettings(cfg.settingsBase);
    S.subject.name     = subject;
    S.misc.save_folder = save_folder;
    ig_file = fullfile(S.misc.main_path,'OCP','IK_Guess_Full_GC.mot');
    assert(isfile(ig_file), 'No existe el guess: %s', ig_file);
    S.solver.IG_selection = ig_file;
    S.solver.IG_selection_gaitCyclePercent  = 100;
    S.subject.IG_selection_gaitCyclePercent = 100;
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

function log_info(info_file, Bc, cfg, mass_human, how)
    fid = fopen(info_file,'a');
    fprintf(fid, '[%s] %s | sujeto=%s | exo=%s | %s\n', datestr(now,'yyyy-mm-dd HH:MM'), Bc.name, Bc.subject, Bc.exo, how);
    fprintf(fid, '   solver=%s v=%.2f m/s | masa_modelo_exo=%.2f kg | Mp=%.2f Nm/kg peak_time=%.1f rise=%.1f fall=%.1f\n', ...
            cfg.lin_solver, cfg.v_target, mass_human, cfg.exo.Mp, cfg.exo.peak_time, cfg.exo.rise_time, cfg.exo.fall_time);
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

function q = coord_col(R, coord)
    nQ = size(R.kinematics.Qs,2);  idx = [];
    fn = fieldnames(R.colheaders);
    for f = 1:numel(fn)
        h = R.colheaders.(fn{f});
        if iscellstr(h) && numel(h) == nQ && any(strcmp(h, coord))
            idx = find(strcmp(h, coord), 1);  break
        end
    end
    if isempty(idx), error('No encontre %s en R.colheaders.', coord); end
    q = R.kinematics.Qs(:,idx);  q = q(:);
end

function m = get_cot(R)
    m = NaN;
    try, m = R.metabolics.Bhargava2004.COT(1); catch, end
end

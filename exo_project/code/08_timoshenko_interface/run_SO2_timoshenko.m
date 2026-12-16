%% run_SO2_timoshenko.m - Runs cases D (aligned) and E (misaligned).
% Copia de run_baselines.m (caso with_exo_on = SO2) con UNICOS cambios:
%   - function_name = 'ankleExoTimoshenko' (en vez de 'ankleExoZhang2017')
%   - 08_timoshenko_interface en el path
%   - interface.dx / interface.dy por caso; solo se corre el caso con exo
% Mismos ajustes que SO2: Falisse_et_al_2022_exo, ma57, IK_Guess_Full_GC,
% v = 1.25 m/s, Mp = 0.55 Nm/kg * masa modelo exo, tp 49.5 tr 29.5 tf 9.1.
% Salida: <res_root>\timoshenko_SO2\<caso>\  (no toca resultados existentes)
%
% Uso: run_cases = [1 2] por defecto; se puede definir antes de llamar:
%   run_cases = 1; run_SO2_timoshenko

if ~exist('run_cases','var'), run_cases = [1 2]; end
keep_run_cases = run_cases;
clearvars -except keep_run_cases; close all; clc;
run_cases = keep_run_cases;
import org.opensim.modeling.*
setenv('PATH', ['C:\hsl;' getenv('PATH')]);

%% --- CONFIG ---
cfg.pathRepo     = 'C:\PredSim';
cfg.zhang_path   = 'C:\Users\rickh\Downloads\aal5054_zhang_sm_data_s2';
cfg.fea_path     = fullfile(cfg.pathRepo,'exo_project','code','08_timoshenko_interface');
cfg.settingsBase = 'Falisse_et_al_2022';
cfg.res_root     = fullfile(cfg.pathRepo,'exo_project','PredSimResults');
cfg.out_dir      = fullfile(cfg.res_root,'timoshenko_SO2');
cfg.v_target     = 1.25;
cfg.lin_solver   = 'ma57';

cfg.exo.Mp        = 0.55;       % [Nm/kg], igual que SO2
cfg.exo.peak_time = 49.5;
cfg.exo.rise_time = 29.5;
cfg.exo.fall_time = 9.1;

subj_exo = 'Falisse_et_al_2022_exo';
osim_exo = fullfile(cfg.pathRepo,'exo_project','Subjects',subj_exo,[subj_exo '.osim']);
assert(isfile(osim_exo), 'No existe %s', osim_exo);

% nombre | dx | dy  [m]
B = struct( ...
  'name', {'dx0_dy0', 'dx20mm_dy10mm'}, ...
  'dx',   {0,         0.02}, ...
  'dy',   {0,         0.01});

%% --- PREPARACION ---
addpath(cfg.pathRepo);
addpath(fullfile(cfg.pathRepo,'DefaultSettings'));
addpath(genpath(fullfile(cfg.pathRepo,'exo_project')));
addpath(cfg.fea_path);
addpath(cfg.zhang_path);
rehash;
if ~exist(cfg.out_dir,'dir'), mkdir(cfg.out_dir); end
fprintf('ankleExoTimoshenko: %s\n', which('ankleExoTimoshenko'));

mass_human = model_mass(osim_exo);
fprintf('Masa del modelo con exo: %.2f kg | pico de torque Zhang: %.2f Nm\n', mass_human, cfg.exo.Mp*mass_human);

info_file = fullfile(cfg.out_dir,'timoshenko_info.txt');

%% --- CASOS ---
for c = run_cases
    dest = fullfile(cfg.out_dir, B(c).name);
    if has_result(dest)
        fprintf('\n[%s] ya existe resultado: NO se toca.\n', B(c).name);
        continue
    end
    if ~exist(dest,'dir'), mkdir(dest); end

    fprintf('\n=== Resolviendo %s (dx = %.3f m, dy = %.3f m) ===\n', B(c).name, B(c).dx, B(c).dy);
    S = base_settings(cfg, subj_exo, dest);

    exo = struct();
    exo.function_name         = 'ankleExoTimoshenko';
    exo.dependencies_path     = cfg.zhang_path;
    exo.peak_torque           = cfg.exo.Mp * mass_human;
    exo.peak_time             = cfg.exo.peak_time;
    exo.rise_time             = cfg.exo.rise_time;
    exo.fall_time             = cfg.exo.fall_time;
    exo.plotAssistanceProfile = false;
    exo.interface.dx          = B(c).dx;
    exo.interface.dy          = B(c).dy;
    exo.left_right = 'r';  S.orthosis.settings{1} = exo;
    exo.left_right = 'l';  S.orthosis.settings{2} = exo;

    t0 = tic;
    runPredSim(S, osim_exo);
    fprintf('[%s] terminado en %.1f min\n', B(c).name, toc(t0)/60);
    lock_files(dest);
    log_info(info_file, B(c), cfg, mass_human);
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

function log_info(info_file, Bc, cfg, mass_human)
    fid = fopen(info_file,'a');
    fprintf(fid, '[%s] %s | ankleExoTimoshenko | dx=%.3f dy=%.3f m\n', datestr(now,'yyyy-mm-dd HH:MM'), Bc.name, Bc.dx, Bc.dy);
    fprintf(fid, '   solver=%s v=%.2f m/s | masa_modelo_exo=%.2f kg | Mp=%.2f Nm/kg peak_time=%.1f rise=%.1f fall=%.1f\n', ...
            cfg.lin_solver, cfg.v_target, mass_human, cfg.exo.Mp, cfg.exo.peak_time, cfg.exo.rise_time, cfg.exo.fall_time);
    fclose(fid);
end

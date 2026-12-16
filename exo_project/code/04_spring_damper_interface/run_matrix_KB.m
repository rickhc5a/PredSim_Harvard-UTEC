%% run_matrix_KB.m - 3 x 3 matrix of K and B (9 simulations).
% Matriz de casos K (k1..k3) x B (b1..b3) -> 9 simulaciones.
% Usa ankleExoSoftTissue:  tau_i = K*delta + B*ddelta
% Solo corre y lista los .mot. Carpetas: <res_root>\matrixKB\k#_b#
% Caso base (sin exo) compartido en <res_root>\no_exo: si ya existe, se reutiliza.

clear; close all; clc;
import org.opensim.modeling.*
setenv('PATH', ['C:\hsl;' getenv('PATH')]);

%% --- CONFIG ---
cfg.pathRepo     = 'C:\PredSim';
cfg.zhang_path   = 'C:\Users\rickh\Downloads\aal5054_zhang_sm_data_s2';
cfg.subject      = 'Falisse_et_al_2022_exo';
cfg.settingsBase = 'Falisse_et_al_2022';
cfg.res_root     = fullfile(cfg.pathRepo,'exo_project','PredSimResults','test_sebastian_k');
cfg.matrix_dir   = fullfile(cfg.res_root,'matrixKB');
cfg.v_target     = 1.25;
cfg.lin_solver   = 'ma57';
cfg.ankle_coord  = 'ankle_angle_r';
cfg.reuse_base   = true;

cfg.exo.Mp        = 0.34;
cfg.exo.peak_time = 54.8;
cfg.exo.rise_time = 21.0;
cfg.exo.fall_time = 9.6;

K_list = [30 150 2000];      % [N*m/rad]    k1 k2 k3 (editar aqui)
B_list = [1 5 20];           % [N*m*s/rad]  b1 b2 b3 (editar aqui)

%% --- PREPARACION ---
addpath(cfg.pathRepo);
addpath(fullfile(cfg.pathRepo,'DefaultSettings'));
addpath(genpath(fullfile(cfg.pathRepo,'exo_project')));
addpath(cfg.zhang_path);
rehash;
which ankleExoSoftTissue -all

osim_p = fullfile(cfg.pathRepo,'exo_project','Subjects',cfg.subject,[cfg.subject '.osim']);
if ~exist(cfg.matrix_dir,'dir'), mkdir(cfg.matrix_dir); end
mass_human = model_mass(osim_p);
fprintf('Masa del modelo: %.2f kg\n', mass_human);

%% --- CASO BASE ---
sv_base = get_base_case(cfg, osim_p);
[th_ref, T_stride] = get_theta_h_and_T(load(sv_base,'R').R, cfg.ankle_coord);

%% --- MATRIZ K x B ---
names = {};
for i = 1:numel(K_list)
    for j = 1:numel(B_list)
        name = sprintf('k%d_b%d', i, j);
        names{end+1} = name; %#ok<SAGROW>
        case_dir = fullfile(cfg.matrix_dir, name);
        fprintf('\n=== %s: K = %g N*m/rad, B = %g N*m*s/rad ===\n', name, K_list(i), B_list(j));
        run_case(cfg, osim_p, case_dir, mass_human, th_ref, T_stride, K_list(i), B_list(j));
    end
end

%% --- .mot generados ---
fprintf('\n--- Archivos .mot ---\n');
list_mots(fullfile(cfg.res_root,'compare','no_exo'));
for n = 1:numel(names), list_mots(fullfile(cfg.matrix_dir, names{n})); end

%% ================= FUNCIONES LOCALES =================
function run_case(cfg, osim_p, case_dir, mass_human, th_ref, T_stride, K, C)
    S = base_settings(cfg, case_dir);
    exo = struct();
    exo.function_name         = 'ankleExoSoftTissue';
    exo.dependencies_path     = cfg.zhang_path;
    exo.peak_torque           = cfg.exo.Mp * mass_human;
    exo.peak_time             = cfg.exo.peak_time;
    exo.rise_time             = cfg.exo.rise_time;
    exo.fall_time             = cfg.exo.fall_time;
    exo.plotAssistanceProfile = false;
    exo.K_rot                 = K;
    exo.C_rot                 = C;
    exo.theta_h_ref           = th_ref;
    exo.T_stride              = T_stride;
    exo.postproc              = false;
    exo.left_right = 'r';  S.orthosis.settings{1} = exo;
    exo.left_right = 'l';  S.orthosis.settings{2} = exo;
    try
        runPredSim(S, osim_p);
    catch ME
        fprintf(2,'ERROR en %s: %s\n', case_dir, ME.message);
    end
end

function m = model_mass(osim_p)
    model = org.opensim.modeling.Model(osim_p);  model.initSystem();
    m = 0;
    for b = 0:model.getBodySet().getSize()-1
        m = m + model.getBodySet().get(b).get_mass();
    end
end

function sv_base = get_base_case(cfg, osim_p)
    base_dir = fullfile(cfg.res_root,'compare','no_exo');
    mats = dir(fullfile(base_dir,'*.mat'));
    if cfg.reuse_base && ~isempty(mats)
        [~,ib] = max([mats.datenum]);
        sv_base = fullfile(base_dir, mats(ib).name);
        fprintf('Reutilizo caso base: %s\n', sv_base);
    else
        fprintf('Resolviendo caso base (sin exo)...\n');
        sv_base = resolve_sv(runPredSim(base_settings(cfg, base_dir), osim_p), base_dir);
    end
end

function S = base_settings(cfg, save_folder)
    S = initializeSettings(cfg.settingsBase);
    S.subject.name     = cfg.subject;
    S.misc.save_folder = save_folder;
    if ~exist(save_folder,'dir'), mkdir(save_folder); end
    ig_file = fullfile(S.misc.main_path,'OCP','IK_Guess_Full_GC.mot');
    assert(isfile(ig_file), 'No existe el guess: %s', ig_file);
    S.solver.IG_selection = ig_file;
    S.solver.IG_selection_gaitCyclePercent  = 100;
    S.subject.IG_selection_gaitCyclePercent = 100;
    S.solver.linear_solver = cfg.lin_solver;
    S.misc.v_pelvis_x_trgt = cfg.v_target;
end

function p = resolve_sv(p, folder)
    if ~isfile(p)
        [d,n,e] = fileparts(p);
        if isempty(e), e = '.mat'; end
        if isempty(d), d = folder; end
        p = fullfile(d, [n e]);
    end
    assert(isfile(p), 'No encuentro el resultado: %s', p);
end

function list_mots(folder)
    mots = dir(fullfile(folder,'*.mot'));
    for k = 1:numel(mots), fprintf('%s\n', fullfile(mots(k).folder, mots(k).name)); end
end

function [th_pf, T] = get_theta_h_and_T(R, coord)
    nQ = size(R.kinematics.Qs,2);  idx = [];
    fn = fieldnames(R.colheaders);
    for f = 1:numel(fn)
        h = R.colheaders.(fn{f});
        if iscellstr(h) && numel(h) == nQ && any(strcmp(h, coord))
            idx = find(strcmp(h, coord), 1);  break
        end
    end
    if isempty(idx), error('No encontre %s en R.colheaders.', coord); end
    th_pf = -deg2rad(R.kinematics.Qs(:,idx));      % plantarflexion +

    T = get_field(R, {'spatiotemp.stride_time','spatiotemp.duration', ...
                      'spatiotemp.gait_cycle_duration','spatiotemp.tf', ...
                      'time.stride','misc.stride_time'}, NaN);
    if isnan(T)
        f = get_field(R, {'spatiotemp.stride_freq','spatiotemp.stride_frequency'}, NaN);
        if ~isnan(f), T = 1/f(1); end
    end
    if isnan(T), disp(fieldnames(R.spatiotemp)); error('No encontre el tiempo de zancada.'); end
    fprintf('theta_h: %d muestras | T zancada: %.3f s\n', numel(th_pf), T);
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

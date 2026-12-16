%% run_single_K.m - Runs one (K, C) case and compares it with no-exo.
% Corre UN solo caso (K, C) con ankleExoSoftTissue y hace chequeos rapidos
% contra el caso sin exo. Reutiliza <res_root>\no_exo si ya existe.

clear; close all; clc;
import org.opensim.modeling.*
setenv('PATH', ['C:\hsl;' getenv('PATH')]);

%% --- CONFIG ---
K = 150;                 % [N*m/rad]
C = 0;                   % [N*m*s/rad]
case_name = 'k2';        % carpeta de salida

cfg.pathRepo     = 'C:\PredSim';
cfg.zhang_path   = 'C:\Users\rickh\Downloads\aal5054_zhang_sm_data_s2';
cfg.subject      = 'Falisse_et_al_2022_exo';
cfg.settingsBase = 'Falisse_et_al_2022';
cfg.res_root     = fullfile(cfg.pathRepo,'exo_project','PredSimResults','test_sebastian_k');
cfg.v_target     = 1.25;
cfg.lin_solver   = 'ma57';
cfg.ankle_coord  = 'ankle_angle_r';
cfg.reuse_base   = true;
cfg.postproc     = false;    % true: guarda tau_i y delta en R.orthosis (probar despues)

cfg.exo.Mp        = 0.34;
cfg.exo.peak_time = 54.8;
cfg.exo.rise_time = 21.0;
cfg.exo.fall_time = 9.6;

%% --- PREPARACION ---
addpath(cfg.pathRepo);
addpath(fullfile(cfg.pathRepo,'DefaultSettings'));
addpath(genpath(fullfile(cfg.pathRepo,'exo_project')));
addpath(cfg.zhang_path);
rehash;
which ankleExoSoftTissue -all

osim_p = fullfile(cfg.pathRepo,'exo_project','Subjects',cfg.subject,[cfg.subject '.osim']);
mass_human = model_mass(osim_p);
fprintf('Masa del modelo: %.2f kg\n', mass_human);

%% --- CASO BASE ---
base_dir = fullfile(cfg.res_root,'no_exo');
mats = dir(fullfile(base_dir,'*.mat'));
if cfg.reuse_base && ~isempty(mats)
    [~,ib] = max([mats.datenum]);
    sv_base = fullfile(base_dir, mats(ib).name);
    fprintf('Reutilizo caso base: %s\n', sv_base);
else
    fprintf('Resolviendo caso base (sin exo)...\n');
    sv_base = resolve_sv(runPredSim(base_settings(cfg, base_dir), osim_p), base_dir);
end
Rb = load(sv_base,'R').R;
[th_ref, T_stride] = get_theta_h_and_T(Rb, cfg.ankle_coord);

%% --- CHEQUEO 1: signo de ankle_angle_r en el caso base ---
[q_deg, gc] = get_coord_deg(Rb, cfg.ankle_coord);
[qmin, imin] = min(q_deg);  [qmax, imax] = max(q_deg);
fprintf('\n[Chequeo 1] %s base: min %.1f deg en %.0f%% | max %.1f deg en %.0f%%\n', ...
        cfg.ankle_coord, qmin, gc(imin), qmax, gc(imax));
fprintf('            Esperado: min (plantarflexion) ~ -15 deg cerca de 55-60%%; max (dorsiflexion) ~ +10 deg\n');

%% --- CASO CON EXO ---
case_dir = fullfile(cfg.res_root,'singleK',case_name);
fprintf('\n=== %s: K = %g N*m/rad, C = %g ===\n', case_name, K, C);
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
exo.postproc              = cfg.postproc;
exo.left_right = 'r';  S.orthosis.settings{1} = exo;
exo.left_right = 'l';  S.orthosis.settings{2} = exo;

sv = resolve_sv(runPredSim(S, osim_p), case_dir);
Re = load(sv,'R').R;

%% --- CHEQUEO 2: efecto del exo vs sin exo ---
fprintf('\n[Chequeo 2] exo (K=%g, C=%g) vs sin exo\n', K, C);
try, fprintf('   Solver base: %s | exo: %s\n', solver_status(Rb), solver_status(Re)); catch, end
for mname = {'soleus_r','gasmed_r','med_gas_r'}
    [ab, ok1] = muscle_a(Rb, mname{1});  [ae, ok2] = muscle_a(Re, mname{1});
    if ok1 && ok2
        fprintf('   %-10s activacion media: %.4f -> %.4f (%+.1f%%) | pico: %.3f -> %.3f\n', ...
                mname{1}, mean(ab), mean(ae), 100*(mean(ae)-mean(ab))/mean(ab), max(ab), max(ae));
    end
end
mb = get_metabolic(Rb);  me = get_metabolic(Re);
if ~isnan(mb) && ~isnan(me)
    fprintf('   Coste metabolico: %.4f -> %.4f (reduccion %+.2f%%)\n', mb, me, 100*(mb-me)/mb);
end
[qe, gce] = get_coord_deg(Re, cfg.ankle_coord);
fprintf('   %s con exo: min %.1f deg | max %.1f deg (base: %.1f | %.1f)\n', ...
        cfg.ankle_coord, min(qe), max(qe), qmin, qmax);

fprintf('\n--- .mot ---\n');
mots = dir(fullfile(case_dir,'*.mot'));
for k = 1:numel(mots), fprintf('%s\n', fullfile(mots(k).folder, mots(k).name)); end

%% ================= FUNCIONES LOCALES =================
function m = model_mass(osim_p)
    model = org.opensim.modeling.Model(osim_p);  model.initSystem();
    m = 0;
    for b = 0:model.getBodySet().getSize()-1
        m = m + model.getBodySet().get(b).get_mass();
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

function idx = find_coord(R, coord)
    nQ = size(R.kinematics.Qs,2);  idx = [];
    fn = fieldnames(R.colheaders);
    for f = 1:numel(fn)
        h = R.colheaders.(fn{f});
        if iscellstr(h) && numel(h) == nQ && any(strcmp(h, coord))
            idx = find(strcmp(h, coord), 1);  return
        end
    end
    error('No encontre %s en R.colheaders.', coord);
end

function [q, gc] = get_coord_deg(R, coord)
    q  = R.kinematics.Qs(:, find_coord(R, coord));   % PredSim guarda rotaciones en grados
    q  = q(:);
    gc = linspace(0,100,numel(q))';
end

function [th_pf, T] = get_theta_h_and_T(R, coord)
    q = get_coord_deg(R, coord);
    th_pf = -deg2rad(q);                             % plantarflexion +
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

function [a, ok] = muscle_a(R, name)
    a = [];  ok = false;
    try
        idx = find(strcmp(R.colheaders.muscles, name), 1);
        if ~isempty(idx), a = R.muscles.a(:,idx);  ok = true; end
    catch
    end
end

function s = solver_status(R)
    s = get_field(R, {'solution.stats.return_status','solver.stats.return_status', ...
                      'stats.return_status'}, 'desconocido');
    if ~ischar(s) && ~isstring(s), s = 'desconocido'; end
end

function m = get_metabolic(R)
    m = get_field(R, {'metabolics.Bhargava2004.cost_of_transport', ...
                      'metabolics.Bhargava2004.cost_per_distance', ...
                      'metabolics.cost_of_transport'}, NaN);
    if isnan(m)
        if isfield(R,'metabolics'), fprintf('   (campos de R.metabolics:)\n'); disp(R.metabolics); end
    else
        m = m(1);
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

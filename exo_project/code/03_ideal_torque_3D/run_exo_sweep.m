%% run_exo_sweep.m - Sweep of peak torque (Mp) and peak time.
% Barrido de parametros del exo de tobillo (Zhang 2017) alrededor de la
% solucion direct_fix2. Una carpeta por caso, hot start desde direct_fix2,
% estado de IPOPT capturado de la consola con diary, tabla final.
%
% Casos (uno a la vez respecto al caso de referencia Mp=0.55, peak=49.5):
%   peak_time: 47.5, 52.0, 54.5   (Mp = 0.55)
%   Mp:        0.40, 0.70, 0.85   (peak_time = 49.5)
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
cfg.ref_dir      = fullfile(cfg.res_root,'direct_fix2');          % referencia + hot start
cfg.sweep_dir    = fullfile(cfg.res_root,'sweep');
cfg.v_target     = 1.25;
cfg.lin_solver   = 'ma57';
cfg.fun_name     = 'ankleExoZhang2017_shift';
cfg.rise_time    = 29.5;
cfg.fall_time    = 9.1;

subj_exo = 'Falisse_et_al_2022_exo';
osim_exo = fullfile(cfg.pathRepo,'exo_project','Subjects',subj_exo,[subj_exo '.osim']);
assert(isfile(osim_exo), 'No existe %s', osim_exo);

ruta_ig = fullfile(cfg.ref_dir,'Falisse_et_al_2022_exo_v1.mot');
assert(isfile(ruta_ig), 'No se encontro el hot start: %s', ruta_ig);

% Casos: nombre | Mp [Nm/kg] | peak_time [% zancada]
C = struct( ...
  'name', {'pk47p5_Mp0p55','pk52p0_Mp0p55','pk54p5_Mp0p55', ...
           'pk49p5_Mp0p40','pk49p5_Mp0p70','pk49p5_Mp0p85'}, ...
  'Mp',   {0.55,0.55,0.55, 0.40,0.70,0.85}, ...
  'peak', {47.5,52.0,54.5, 49.5,49.5,49.5});

%% --- PREPARACION ---
addpath(cfg.pathRepo);
addpath(fullfile(cfg.pathRepo,'DefaultSettings'));
addpath(genpath(fullfile(cfg.pathRepo,'exo_project')));
addpath(cfg.zhang_path);
rehash;
assert(~isempty(which(cfg.fun_name)), 'No se encuentra %s.m en el path', cfg.fun_name);
if ~exist(cfg.sweep_dir,'dir'), mkdir(cfg.sweep_dir); end

mass_human = model_mass(osim_exo);
fprintf('Barrido de %d casos. Masa: %.2f kg\n', numel(C), mass_human);

%% --- BUCLE ---
for k = 1:numel(C)
    dest = fullfile(cfg.sweep_dir, C(k).name);
    if has_result(dest)
        fprintf('\n[%s] ya tiene resultado: se salta (borra la carpeta para repetir).\n', C(k).name);
        continue
    end
    if ~exist(dest,'dir'), mkdir(dest); end

    fprintf('\n=== Caso %d/%d: %s (Mp=%.2f, peak=%.1f) ===\n', ...
        k, numel(C), C(k).name, C(k).Mp, C(k).peak);

    S = initializeSettings(cfg.settingsBase);
    S.subject.name         = subj_exo;
    S.misc.save_folder     = dest;
    S.solver.linear_solver = cfg.lin_solver;
    S.misc.v_pelvis_x_trgt = cfg.v_target;

    exo = struct();
    exo.function_name         = cfg.fun_name;
    exo.dependencies_path     = cfg.zhang_path;
    exo.peak_torque           = C(k).Mp * mass_human;
    exo.peak_time             = C(k).peak;
    exo.rise_time             = cfg.rise_time;
    exo.fall_time             = cfg.fall_time;
    exo.plotAssistanceProfile = false;
    exo.left_right = 'r';  S.orthosis.settings{1} = exo;
    exo.left_right = 'l';  S.orthosis.settings{2} = exo;

    % Hot start: .mot de la solucion con exo (direct_fix2)
    S.subject.IGset.guess_from_other_model = 0;
    S.solver.IG_selection = ruta_ig;
    S.solver.IG_selection_gaitCyclePercent = 100;

    % Captura la consola para leer el estado de IPOPT
    logf = fullfile(dest,'console_log.txt');
    diary off; diary(logf);
    try
        runPredSim(S, osim_exo);
    catch ME
        fprintf('ERROR en %s: %s\n', C(k).name, ME.message);
    end
    diary off;
end

%% --- TABLA ---
names = ['direct_fix2', {C.name}];
Mps   = [0.55, C.Mp];
pks   = [49.5, C.peak];
dirs  = [{cfg.ref_dir}, arrayfun(@(c) fullfile(cfg.sweep_dir,c.name), C, 'UniformOutput', false)];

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
    status{i} = ipopt_status(fullfile(dirs{i},'console_log.txt'));
end
status{1} = 'ver consola de esa corrida';   % direct_fix2 no se corrio con diary

T = table(names(:), pks(:), Mps(:), cot, red, Wp, tib, status, ...
    'VariableNames', {'caso','peak_time','Mp','COT','reduccion_pct','trabajo_pos_exo_J','tib_ant_act','IPOPT'});
fprintf('\nCOT baseline = %.4f | tib_ant_r baseline = %.3f\n\n', cot_b, tib_b);
disp(T);
writetable(T, fullfile(cfg.sweep_dir,'sweep_resultados.csv'));
fprintf('Tabla guardada en %s\n', fullfile(cfg.sweep_dir,'sweep_resultados.csv'));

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
    m = dir(fullfile(folder,'*.mat'));
    tf = ~isempty(m);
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

function s = ipopt_status(logfile)
    s = 'log no encontrado';
    if ~isfile(logfile), return; end
    txt = fileread(logfile);
    tok = regexp(txt, 'EXIT:\s*([^\r\n]*)', 'tokens');
    if isempty(tok)
        s = 'sin linea EXIT (revisar log)';
    else
        s = strtrim(tok{end}{1});
    end
end

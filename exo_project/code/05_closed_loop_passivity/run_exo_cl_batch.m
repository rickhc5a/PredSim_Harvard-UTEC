%% run_exo_cl_batch.m - 9 closed-loop simulations with the same K-B profiles, plus a control.
% Batch en LAZO CERRADO (9 simulaciones + 1 control), basado en run_exo_direct.m.
% Cada simulacion usa el MISMO perfil Torque_K{K}_B{B}.mat que el batch de lazo
% abierto, y ademas agrega la correccion de estado:
%
%     dTau = sign_cl * ( K*(theta - theta_nom) + B*(omega - omega_nom) )
%
% Requisito: haber aplicado patch_predsim_exo_cl() a OCP_formulation.m.

clear; close all; clc;
import org.opensim.modeling.*

setenv('PATH',['C:\hsl;' getenv('PATH')]);

%% CONFIGURACION (igual que tu script)

cfg.pathRepo = 'C:\PredSim';
cfg.zhang_path = 'C:\Users\rickh\Downloads\aal5054_zhang_sm_data_s2';
cfg.settingsBase = 'Falisse_et_al_2022';

cfg.res_root    = fullfile(cfg.pathRepo,'exo_project','PredSimResults','test_sebastian_k');
cfg.profile_dir = fullfile(cfg.pathRepo,'exo_project','PredSimResults','torque_KB');
cfg.batch_dir   = fullfile(cfg.res_root,'batch_KB');      % lazo ABIERTO (ya corrido)
cfg.cl_dir      = fullfile(cfg.res_root,'batch_KB_CL');   % lazo CERRADO (este script)

cfg.v_target = 1.25;
cfg.lin_solver = 'ma57';
cfg.function_name = 'ankleExoCustom';

K_values = [30 150 2000];
B_values = [1 5 20];

% sign_cl = +1 -> ley absoluta tau0 + K*theta + B*omega  (la que planteaste)
% sign_cl = -1 -> resorte-amortiguador estabilizador sobre el error
sign_cl = +1;

% Corrida de la que salen theta_nom / omega_nom (la usada para generar los perfiles).
% Debe haberse corrido con el parche (contiene q_col_opt_unsc).   <-- VERIFICAR
nominal_dir = fullfile(cfg.res_root,'baselines','with_exo_on');

subj_exo = 'Falisse_et_al_2022_exo';
osim_exo = fullfile(cfg.pathRepo,'exo_project','Subjects',subj_exo,[subj_exo '.osim']);
ruta_ig  = fullfile(cfg.res_root,'baselines','without_exo','Falisse_et_al_2022_v1.mot');

%% VERIFICACIONES

assert(isfile(osim_exo), 'No existe el modelo: %s',osim_exo);
assert(isfile(ruta_ig),  'No existe el HOT START: %s',ruta_ig);
assert(isfolder(cfg.profile_dir), 'No existe la carpeta de perfiles: %s',cfg.profile_dir);

addpath(cfg.pathRepo);
addpath(fullfile(cfg.pathRepo,'DefaultSettings'));
addpath(genpath(fullfile(cfg.pathRepo,'exo_project')));
addpath(cfg.zhang_path);
rehash;
addpath('C:\PredSim\exo_project\code\04_spring_damper_interface','-begin');
clear(cfg.function_name); rehash
assert(~isempty(which(cfg.function_name)),'No se encuentra %s.',cfg.function_name);

if ~exist(cfg.cl_dir,'dir'), mkdir(cfg.cl_dir); end

nominal_mat = find_mat_with(nominal_dir, 'q_col_opt_unsc');
fprintf('\nNominal: %s\n', nominal_mat);

%% BASELINE (COT sin exo)

cot_baseline = get_cot(load_R(fullfile(cfg.res_root,'baselines','without_exo')));
fprintf('COT baseline = %.5f\n\n', cot_baseline);

%% LISTA DE CORRIDAS: [k_cl b_cl  K_perfil B_perfil]
% Fila 1 = CONTROL: perfil del primer par pero k=b=0 -> debe igualar al lazo abierto.

runs = [0 0 K_values(1) B_values(1)];
for k = 1:numel(K_values)
    for b = 1:numel(B_values)
        runs = [runs; K_values(k) B_values(b) K_values(k) B_values(b)]; %#ok<AGROW>
    end
end

summary = nan(size(runs,1), 7);   % kcl bcl Kperf Bperf COT_CL COT_OL diff%

%% BATCH

for r = 1:size(runs,1)

    kcl = runs(r,1); bcl = runs(r,2); Kp = runs(r,3); Bp = runs(r,4);

    if kcl==0 && bcl==0
        run_name = sprintf('CTRL_K%d_B%d',Kp,Bp);
    else
        run_name = sprintf('CL_K%d_B%d',kcl,bcl);
    end

    profile_file = fullfile(cfg.profile_dir, sprintf('Torque_K%d_B%d.mat',Kp,Bp));
    out_dir = fullfile(cfg.cl_dir, run_name);

    fprintf('\n====================================\n');
    fprintf('SIMULACION %d/%d: %s (k=%g, b=%g)\n', r, size(runs,1), run_name, kcl, bcl);
    fprintf('====================================\n');

    assert(isfile(profile_file),'No existe el perfil: %s',profile_file);
    if ~exist(out_dir,'dir'), mkdir(out_dir); end

    try
        %% SETTINGS
        S = initializeSettings(cfg.settingsBase);
        S.subject.name = subj_exo;
        S.misc.save_folder = out_dir;
        S.solver.linear_solver = cfg.lin_solver;
        S.misc.v_pelvis_x_trgt = cfg.v_target;

        exo = struct();
        exo.function_name = cfg.function_name;
        exo.dependencies_path = cfg.zhang_path;
        exo.torque_profile_file = profile_file;
        exo.plotAssistanceProfile = false;

        exo.left_right = 'r'; S.orthosis.settings{1} = exo;
        exo.left_right = 'l'; S.orthosis.settings{2} = exo;

        % Lazo cerrado. El parche calcula  -k_exo*(dTheta) - b_exo*(dOmega),
        % por eso se pasa el signo invertido.
        S.exo_cl.k = -sign_cl*kcl;
        S.exo_cl.b = -sign_cl*bcl;
        S.exo_cl.nominal_mat = nominal_mat;

        %% HOT START
        S.subject.IGset.guess_from_other_model = 1;
        S.solver.IG_selection = ruta_ig;
        S.solver.IG_selection_gaitCyclePercent = 100;

        %% EJECUTAR
        runPredSim(S, osim_exo);

        %% RESULTADOS
        cot_cl = get_cot(load_R(out_dir));
        cot_ol = NaN;
        try
            cot_ol = get_cot(load_R(fullfile(cfg.batch_dir,sprintf('K%d_B%d',Kp,Bp))));
        catch
            warning('No se encontro el resultado de lazo abierto K%d_B%d.',Kp,Bp);
        end

        summary(r,:) = [kcl bcl Kp Bp cot_cl cot_ol 100*(cot_cl-cot_ol)/cot_ol];
        fprintf('COT lazo cerrado = %.5f | lazo abierto = %.5f | dif = %.4f %%\n', ...
            cot_cl, cot_ol, summary(r,7));
    catch ME
        warning('Fallo %s: %s', run_name, ME.message);
        summary(r,1:4) = [kcl bcl Kp Bp];
    end

    T = array2table(summary,'VariableNames', ...
        {'k_cl','b_cl','K_perfil','B_perfil','COT_CL','COT_OL','dif_percent'});
    writetable(T, fullfile(cfg.cl_dir,'batch_CL_summary.csv'));
end

fprintf('\n===== RESUMEN FINAL =====\n'); disp(T);
fprintf('Esperado: dif_percent ~ 0 en la fila de control (k=b=0).\n');

%% FUNCIONES LOCALES

function R = load_R(folder)
    files = dir(fullfile(folder,'*.mat'));
    if isempty(files), error('No hay archivos MAT en %s',folder); end
    [~,order] = sort([files.datenum],'descend');
    for i = order
        data = load(fullfile(folder,files(i).name),'R');
        if isfield(data,'R'), R = data.R; return; end
    end
    error('No se encontro una variable R en %s',folder);
end

function c = get_cot(R)
    c = NaN;
    try, c = R.metabolics.Bhargava2004.COT(1);
    catch, warning('No se pudo extraer el COT.'); end
end

function f = find_mat_with(folder, varname)
    files = dir(fullfile(folder,'*.mat'));
    [~,order] = sort([files.datenum],'descend');
    for i = order
        fp = fullfile(folder,files(i).name);
        if ~isempty(whos('-file',fp,varname)), f = fp; return; end
    end
    error(['Ninguna corrida en %s contiene %s. Aplica el parche y re-corre ' ...
           'esa corrida nominal.'], folder, varname);
end

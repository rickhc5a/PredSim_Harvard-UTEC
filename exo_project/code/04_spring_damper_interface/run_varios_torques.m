%% run_varios_torques.m - Batch of 9 simulations, one per filtered profile (batch_KB, open loop).
% Batch de 9 simulaciones con perfiles de torque filtrados.
% Cada simulacion utiliza un archivo MAT diferente.

clear; close all; clc;
import org.opensim.modeling.*

setenv('PATH',['C:\hsl;' getenv('PATH')]);

%% CONFIGURACION

cfg.pathRepo = 'C:\PredSim';

cfg.zhang_path = ...
    'C:\Users\rickh\Downloads\aal5054_zhang_sm_data_s2';

cfg.settingsBase = 'Falisse_et_al_2022';

cfg.res_root = fullfile(cfg.pathRepo, ...
    'exo_project','PredSimResults','test_sebastian_k');

cfg.profile_dir = fullfile(cfg.pathRepo, ...
    'exo_project','PredSimResults','torque_KB');

cfg.batch_dir = fullfile(cfg.res_root,'batch_KB');

cfg.v_target = 1.25;
cfg.lin_solver = 'ma57';
cfg.function_name = 'ankleExoCustom'; 

K_values = [30 150 2000];
B_values = [1 5 20];

subj_exo = 'Falisse_et_al_2022_exo';

osim_exo = fullfile(cfg.pathRepo, ...
    'exo_project','Subjects',subj_exo, ...
    [subj_exo '.osim']);

ruta_ig = fullfile(cfg.res_root, ...
    'baselines','without_exo', ...
    'Falisse_et_al_2022_v1.mot');

%% VERIFICACIONES

assert(isfile(osim_exo), ...
    'No existe el modelo: %s',osim_exo);

assert(isfile(ruta_ig), ...
    'No existe el HOT START: %s',ruta_ig);

assert(isfolder(cfg.profile_dir), ...
    'No existe la carpeta de perfiles: %s',cfg.profile_dir);

addpath(cfg.pathRepo);
addpath(fullfile(cfg.pathRepo,'DefaultSettings'));
addpath(genpath(fullfile(cfg.pathRepo,'exo_project')));
addpath(cfg.zhang_path);
rehash;
addpath( ...
    'C:\PredSim\exo_project\code\04_spring_damper_interface', ...
    '-begin');

clear ankleExoZhang2017_shift
rehash

assert(~isempty(which(cfg.function_name)), ...
    'No se encuentra %s.',cfg.function_name);

if ~exist(cfg.batch_dir,'dir')
    mkdir(cfg.batch_dir);
end

%% MASA DEL MODELO

mass_human = model_mass(osim_exo);

fprintf('\nMasa del modelo: %.3f kg\n',mass_human);
fprintf('Solver: %s\n',cfg.lin_solver);
fprintf('Hot start: %s\n\n',ruta_ig);

%% BASELINE

baseline_dir = fullfile(cfg.res_root, ...
    'baselines','without_exo');

Rb = load_R(baseline_dir);
cot_baseline = get_cot(Rb);

fprintf('COT baseline = %.5f\n\n',cot_baseline);

%% BATCH DE 9 SIMULACIONES

summary = [];

counter = 0;

for k = 1:length(K_values)

    for b = 1:length(B_values)

        counter = counter + 1;

        K = K_values(k);
        B = B_values(b);

        run_name = sprintf('K%d_B%d',K,B);

        profile_file = fullfile(cfg.profile_dir, ...
            sprintf('Torque_K%d_B%d.mat',K,B));

        out_dir = fullfile(cfg.batch_dir,run_name);

        fprintf('\n====================================\n');
        fprintf('SIMULACION %d/9: %s\n',counter,run_name);
        fprintf('====================================\n');

        assert(isfile(profile_file), ...
            'No existe el perfil: %s',profile_file);

        if ~exist(out_dir,'dir')
            mkdir(out_dir);
        end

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

        exo.left_right = 'r';
        S.orthosis.settings{1} = exo;

        exo.left_right = 'l';
        S.orthosis.settings{2} = exo;

        %% HOT START

        S.subject.IGset.guess_from_other_model = 1;

        S.solver.IG_selection = ruta_ig;
        S.solver.IG_selection_gaitCyclePercent = 100;

        %% EJECUTAR PREDSIM

        fprintf('Perfil: %s\n',profile_file);
        fprintf('Salida: %s\n',out_dir);
        clear ankleExoZhang2017_shift
        rehash

        fprintf('\nFUNCION QUE ESTA UTILIZANDO MATLAB:\n');
        disp(which('ankleExoZhang2017_shift'));

        dbtype ankleExoZhang2017_shift 60:85

        runPredSim(S,osim_exo);

        %% RESULTADOS

        Re = load_R(out_dir);
        cot_exo = get_cot(Re);

        reduction = 100*(cot_baseline-cot_exo)/cot_baseline;

        summary = [summary; ...
            K B cot_exo reduction];

        fprintf('\nResultado %s\n',run_name);
        fprintf('COT = %.5f\n',cot_exo);
        fprintf('Reduccion vs baseline = %.3f %%\n',reduction);

        %% GUARDAR RESUMEN PARCIAL

        T = array2table(summary, ...
            'VariableNames', ...
            {'K','B','COT','Reduction_percent'});

        writetable(T,fullfile(cfg.batch_dir, ...
            'batch_summary.csv'));

    end
end

%% RESUMEN FINAL

fprintf('\n====================================\n');
fprintf('RESUMEN FINAL\n');
fprintf('====================================\n');

disp(T);

fprintf('\nResultados guardados en:\n%s\n',cfg.batch_dir);

%% FUNCIONES LOCALES

function m = model_mass(osim_p)

    model = org.opensim.modeling.Model(osim_p);
    model.initSystem();

    m = 0;

    for b = 0:model.getBodySet().getSize()-1
        m = m + model.getBodySet().get(b).get_mass();
    end

end

function R = load_R(folder)

    R = [];

    files = dir(fullfile(folder,'*.mat'));

    if isempty(files)
        error('No hay archivos MAT en %s',folder);
    end

    [~,order] = sort([files.datenum],'descend');

    for i = order

        filepath = fullfile(folder,files(i).name);

        data = load(filepath,'R');

        if isfield(data,'R')
            R = data.R;
            return;
        end

    end

    error('No se encontro una variable R en %s',folder);

end

function c = get_cot(R)

    c = NaN;

    try
        c = R.metabolics.Bhargava2004.COT(1);
    catch
        warning('No se pudo extraer el COT.');
    end

end

%% run_interfaz_fuerzas.m - Runs PredSim with the torque that reaches the ankle through the cuff (dx = 0 and 2 cm).
% Copia del setup de baselines\with_exo_on (run_baselines.m, resultado _v1, Zhang ideal),
% con el torque tau(j) reemplazado por M_ef(j) = momento que llega al tobillo a traves del cuff
% (interfaz_exo_2d: Lc = 0.30, kn = 20e3, kt = 10e3, kphi = 5, b = 0).
% Unica otra diferencia: guess = cinematica de with_exo_on _v1 (alineada a su malla 1).
%
% Uso:  casos = {'dx2cm', 0.02, 0};  run_interfaz_fuerzas      (por defecto: dx2cm)
%       casos = {'dx0', 0, 0};       run_interfaz_fuerzas

if ~exist('casos','var'), casos = {'dx2cm', 0.02, 0}; end
import org.opensim.modeling.*
setenv('PATH', ['C:\hsl;' getenv('PATH')]);

cfg.pathRepo     = 'C:\PredSim';
cfg.zhang_path   = 'C:\Users\rickh\Downloads\aal5054_zhang_sm_data_s2';
cfg.settingsBase = 'Falisse_et_al_2022';
cfg.ref_dir      = fullfile(cfg.pathRepo,'exo_project','PredSimResults','test_sebastian_k','baselines','with_exo_on');
cfg.ref_mat      = fullfile(cfg.ref_dir,'Falisse_et_al_2022_exo_v1.mat');   % Zhang ideal (NO el _v2)
cfg.ref_mot      = fullfile(cfg.ref_dir,'Falisse_et_al_2022_exo_v1.mot');
cfg.out_root     = fullfile(cfg.pathRepo,'exo_project','PredSimResults','interfaz_fuerzas');
cfg.v_target     = 1.25;
cfg.lin_solver   = 'ma57';
subj_exo = 'Falisse_et_al_2022_exo';
osim_exo = fullfile(cfg.pathRepo,'exo_project','Subjects',subj_exo,[subj_exo '.osim']);

addpath(cfg.pathRepo);
addpath(fullfile(cfg.pathRepo,'DefaultSettings'));
addpath(cfg.zhang_path);
addpath(fullfile(cfg.pathRepo,'exo_project','code','07_interface_2D'));
addpath(fullfile(cfg.pathRepo,'exo_project','code','07_interface_2D','predsim'),'-begin');
rehash;
assert(isfile(cfg.ref_mat) && isfile(cfg.ref_mot) && isfile(osim_exo));

for c = 1:size(casos,1)
    nombre = casos{c,1}; dx = casos{c,2}; dz = casos{c,3};
    out_dir = fullfile(cfg.out_root, nombre);
    if ~isempty(dir(fullfile(out_dir,'Falisse*.mat')))
        fprintf('[%s] ya tiene resultado: no se toca.\n', nombre); continue
    end
    fprintf('\n===== %s (dx = %.3f, dz = %.3f) =====\n', nombre, dx, dz);
    preparar_perfil_Mef(cfg.ref_mat, cfg.ref_mot, cfg.zhang_path, dx, dz, out_dir);

    S = initializeSettings(cfg.settingsBase);
    S.subject.name     = subj_exo;
    S.misc.save_folder = out_dir;
    S.solver.IG_selection = fullfile(out_dir,'guess_alineado.mot');   % 1 ciclo -> 100 %
    S.solver.IG_selection_gaitCyclePercent  = 100;
    S.subject.IG_selection_gaitCyclePercent = 100;
    S.solver.linear_solver = cfg.lin_solver;
    S.misc.v_pelvis_x_trgt = cfg.v_target;

    exo = struct();
    exo.function_name = 'ankleExoPerfilMef';
    exo.perfil_file   = fullfile(out_dir,'perfil_Mef.mat');
    exo.left_right = 'r';  S.orthosis.settings{1} = exo;
    exo.left_right = 'l';  S.orthosis.settings{2} = exo;

    runPredSim(S, osim_exo);
end

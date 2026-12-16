%% run_exo_cl_pasividad.m - Two conditions with the passivity constraint (interface cannot generate energy).
% Requisito: apply_exo_cl_patch.py (v3) aplicado a C:\PredSim\OCP\OCP_formulation.m
%
% Mismo modelo que COND1b (dispositivo + humano modulado por w_j), pero con la
% restriccion  W_imp_total <= 0 :  el trabajo neto del par resorte-amortiguador
% (suma de ambos tobillos, media zancada) no puede ser positivo.
%   P1: humano 3x el dispositivo (k_hum=90,  b_hum=3)   <- la condicion pedida por el profesor
%   P2: humano 5x el dispositivo (k_hum=150, b_hum=5)   <- EDITABLE: confirma el factor con el profesor
% Cada corrida usa como hot start la solucion anterior (COND1b -> P1 -> P2).
clear; close all; clc;
import org.opensim.modeling.*
setenv('PATH',['C:\hsl;' getenv('PATH')]);

%% CONFIGURACION
cfg.pathRepo   = 'C:\PredSim';
cfg.zhang_path = 'C:\Users\rickh\Downloads\aal5054_zhang_sm_data_s2';
cfg.settingsBase = 'Falisse_et_al_2022';
cfg.res_root    = fullfile(cfg.pathRepo,'exo_project','PredSimResults','test_sebastian_k');
cfg.profile_dir = fullfile(cfg.pathRepo,'exo_project','PredSimResults','torque_KB');
cfg.batch_dir   = fullfile(cfg.res_root,'batch_KB');        % lazo abierto (ya corrido)
cfg.cl_dir      = fullfile(cfg.res_root,'batch_KB_CL2');
cfg.v_target = 1.25;
cfg.lin_solver = 'ma57';
cfg.function_name = 'ankleExoCustom';
Kp = 30; Bp = 1;                                            % perfil de torque

base.k_dev = 30;  base.b_dev = 1;
base.d_assist = 5;  base.beta_assist = 0.5;  base.eps_assist = 1e-4;
base.sign_cl = -1;
base.passivity = true;  base.W_max = 0;                     % pasividad: W_imp_total <= 0 J

cases = repmat(base,1,2);
cases(1).k_hum = 90;   cases(1).b_hum = 3;   cases(1).name = 'PASS_x3_dev30-1_hum90-3';
cases(2).k_hum = 150;  cases(2).b_hum = 5;   cases(2).name = 'PASS_x5_dev30-1_hum150-5';

ig_dir = fullfile(cfg.cl_dir,'COND1b_sgnm1_dev30-1_hum90-3');   % hot start inicial

nominal_dir = fullfile(cfg.res_root,'baselines','with_exo_on');
subj_exo = 'Falisse_et_al_2022_exo';
osim_exo = fullfile(cfg.pathRepo,'exo_project','Subjects',subj_exo,[subj_exo '.osim']);
ruta_ig0 = fullfile(cfg.res_root,'baselines','without_exo','Falisse_et_al_2022_v1.mot');
profile_file = fullfile(cfg.profile_dir, sprintf('Torque_K%d_B%d.mat',Kp,Bp));

%% VERIFICACIONES
assert(isfile(osim_exo),     'No existe el modelo: %s',osim_exo);
assert(isfile(ruta_ig0),     'No existe el HOT START base: %s',ruta_ig0);
assert(isfile(profile_file), 'No existe el perfil: %s',profile_file);
txt_ocp = fileread(fullfile(cfg.pathRepo,'OCP','OCP_formulation.m'));
assert(contains(txt_ocp,'coll_Wimp') && contains(txt_ocp,'tau_assk'), ...
    'OCP_formulation.m no tiene el parche v3. Corre apply_exo_cl_patch.py (v3).');
assert(isfile(fullfile(cfg.pathRepo,'OCP','exo_assist_profile_mesh.m')), ...
    'Falta exo_assist_profile_mesh.m junto a OCP_formulation.m.');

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
cot_baseline = get_cot(load_R(fullfile(cfg.res_root,'baselines','without_exo')));
cot_ol = NaN;
try, cot_ol = get_cot(load_R(fullfile(cfg.batch_dir,sprintf('K%d_B%d',Kp,Bp))));
catch, warning('No se encontro el lazo abierto K%d_B%d.',Kp,Bp); end
fprintf('COT baseline = %.5f | COT lazo abierto = %.5f\n', cot_baseline, cot_ol);

summary = struct('name',{},'COT',{},'vs_OL',{},'vs_base',{},'iter',{},'status',{},'W_imp_total',{},'W_dev',{},'W_hum',{});

%% CORRIDAS
for r = 1:numel(cases)
    c = cases(r);
    out_dir = fullfile(cfg.cl_dir, c.name);
    if ~exist(out_dir,'dir'), mkdir(out_dir); end
    fprintf('\n==== %s ====\n', c.name);
    try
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

        S.exo_cl = rmfield(c,'name');
        S.exo_cl.nominal_mat = nominal_mat;

        % hot start: solucion de la corrida anterior si existe
        ruta_ig = ruta_ig0;
        mots = dir(fullfile(ig_dir,'*.mot'));
        if ~isempty(mots)
            [~,ix] = max([mots.datenum]);
            ruta_ig = fullfile(ig_dir, mots(ix).name);
        end
        fprintf('Hot start: %s\n', ruta_ig);
        S.subject.IGset.guess_from_other_model = 1;
        S.solver.IG_selection = ruta_ig;
        S.solver.IG_selection_gaitCyclePercent = 100;

        runPredSim(S, osim_exo);

        Rr = load_R(out_dir);
        st = load_stats(out_dir);
        cot_cl = get_cot(Rr);
        E = Rr.exo_cl;
        summary(end+1) = struct('name',c.name,'COT',cot_cl, ...
            'vs_OL',100*(cot_cl-cot_ol)/cot_ol,'vs_base',100*(cot_cl-cot_baseline)/cot_baseline, ...
            'iter',st.iter_count,'status',st.return_status, ...
            'W_imp_total',E.W_imp_total,'W_dev',sum(E.W_dev),'W_hum',sum(E.W_hum)); %#ok<SAGROW>
        fprintf('COT = %.5f | vs abierto: %+.3f %% | vs baseline: %+.3f %%\n', cot_cl, ...
            summary(end).vs_OL, summary(end).vs_base);
        fprintf('IPOPT: %s | iter = %d\n', st.return_status, st.iter_count);
        fprintf('max|tau_presc|=%.1f | max|tau_dev|=%.2f | max|tau_hum|=%.2f Nm | w in [%.3f %.3f]\n', ...
            max(abs(E.tau_presc(:))), max(abs(E.tau_dev(:))), max(abs(E.tau_hum(:))), min(E.w(:)), max(E.w(:)));
        fprintf('max|dTheta|=%.3f rad | W_imp_total (media zancada) = %.3f J\n', max(abs(E.dtheta(:))), E.W_imp_total);

        % ahorro metabolico vs trabajo inyectado (por zancada completa)
        md = load(fullfile(out_dir, dir_latest_mat(out_dir)), 'model_info');
        dE_met = (cot_ol - cot_cl)*md.model_info.mass*Rr.spatiotemp.dist_trav;
        fprintf('Ahorro metabolico vs abierto = %.2f J/zancada | trabajo inyectado por el par = %.2f J/zancada\n', ...
            dE_met, 2*E.W_imp_total);

        ig_dir = out_dir;   % siguiente corrida parte de esta solucion
    catch ME
        warning('Fallo %s: %s', c.name, ME.message);
    end
    if ~isempty(summary)
        T = struct2table(summary);
        writetable(T, fullfile(cfg.cl_dir,'resumen_pasividad.csv'));
    end
end
fprintf('\n===== RESUMEN =====\n'); if ~isempty(summary), disp(struct2table(summary)); end

%% FUNCIONES LOCALES
function f = dir_latest_mat(folder)
    files = dir(fullfile(folder,'*.mat'));
    [~,ix] = max([files.datenum]);  f = files(ix).name;
end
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
function st = load_stats(folder)
    files = dir(fullfile(folder,'*.mat'));
    [~,order] = sort([files.datenum],'descend');
    st = struct('return_status','?','iter_count',NaN);
    for i = order
        d_ = load(fullfile(folder,files(i).name),'stats');
        if isfield(d_,'stats')
            st.return_status = d_.stats.return_status;
            if isfield(d_.stats,'iter_count'), st.iter_count = d_.stats.iter_count; end
            return;
        end
    end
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
    error('Ninguna corrida en %s contiene %s.', folder, varname);
end

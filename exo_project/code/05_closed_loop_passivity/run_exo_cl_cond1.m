%% run_exo_cl_cond1.m - One condition with two spring-dampers (device + human).
% Requisito: haber corrido apply_exo_cl_patch.py sobre C:\PredSim\OCP\OCP_formulation.m
%
%   tau_dev = sgn*( k_dev*dTh + b_dev*dOm )
%   tau_hum = sgn*w*( k_hum*dTh + b_hum*dOm ),   w = 0.5 + 0.5*tanh(beta*(sqrt(tau_presc^2+eps) - d))
%   sgn = -1 -> resorte-amortiguador restaurador (estable);  +1 -> tu convencion anterior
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
cfg.cl_dir      = fullfile(cfg.res_root,'batch_KB_CL2');    % salida de esta condicion
cfg.v_target = 1.25;
cfg.lin_solver = 'ma57';
cfg.function_name = 'ankleExoCustom';

Kp = 30; Bp = 1;           % perfil de torque (el mismo del lazo abierto)

% ---- Condicion 1 ----
c1.k_dev = 30;   c1.b_dev = 1;                       % dispositivo
c1.k_hum = 3*c1.k_dev;  c1.b_hum = 3*c1.b_dev;       % humano ~3x: 90 y 3
c1.d_assist = 5;  c1.beta_assist = 0.5;  c1.eps_assist = 1e-4;
c1.sign_cl = -1;           % -1 restaurador (recomendado). Cambia a +1 para tu convencion previa.
c1.name = 'COND1b_sgnm1_dev30-1_hum90-3';   % 'b' = version con s_j tomado del perfil real

% Hot start: usa la solucion de la corrida anterior (misma ortesis, w constante) si existe
use_prev_solution_as_IG = true;
prev_dir = fullfile(cfg.cl_dir,'COND1_sgnm1_dev30-1_hum90-3');

nominal_dir = fullfile(cfg.res_root,'baselines','with_exo_on');
subj_exo = 'Falisse_et_al_2022_exo';
osim_exo = fullfile(cfg.pathRepo,'exo_project','Subjects',subj_exo,[subj_exo '.osim']);
ruta_ig  = fullfile(cfg.res_root,'baselines','without_exo','Falisse_et_al_2022_v1.mot');
profile_file = fullfile(cfg.profile_dir, sprintf('Torque_K%d_B%d.mat',Kp,Bp));

%% VERIFICACIONES
assert(isfile(osim_exo),     'No existe el modelo: %s',osim_exo);
assert(isfile(ruta_ig),      'No existe el HOT START: %s',ruta_ig);
assert(isfile(profile_file), 'No existe el perfil: %s',profile_file);

% el parche debe estar aplicado
txt_ocp = fileread(fullfile(cfg.pathRepo,'OCP','OCP_formulation.m'));
assert(contains(txt_ocp,'tau_assk') && contains(txt_ocp,'exo_assist_profile_mesh'), ...
    'OCP_formulation.m no tiene el parche v2. Corre apply_exo_cl_patch.py (v2).');
assert(isfile(fullfile(cfg.pathRepo,'OCP','exo_assist_profile_mesh.m')), ...
    'Falta exo_assist_profile_mesh.m junto a OCP_formulation.m (lo escribe apply_exo_cl_patch.py).');

addpath(cfg.pathRepo);
addpath(fullfile(cfg.pathRepo,'DefaultSettings'));
addpath(genpath(fullfile(cfg.pathRepo,'exo_project')));
addpath(cfg.zhang_path);
rehash;
addpath('C:\PredSim\exo_project\code\04_spring_damper_interface','-begin');
clear(cfg.function_name); rehash
assert(~isempty(which(cfg.function_name)),'No se encuentra %s.',cfg.function_name);
if ~exist(cfg.cl_dir,'dir'), mkdir(cfg.cl_dir); end
out_dir = fullfile(cfg.cl_dir, c1.name);
if ~exist(out_dir,'dir'), mkdir(out_dir); end

nominal_mat = find_mat_with(nominal_dir, 'q_col_opt_unsc');   % si falla: re-correr with_exo_on con el parche
fprintf('\nNominal: %s\n', nominal_mat);

cot_baseline = get_cot(load_R(fullfile(cfg.res_root,'baselines','without_exo')));
cot_ol = NaN;
try, cot_ol = get_cot(load_R(fullfile(cfg.batch_dir,sprintf('K%d_B%d',Kp,Bp))));
catch, warning('No se encontro el lazo abierto K%d_B%d.',Kp,Bp); end
fprintf('COT baseline = %.5f | COT lazo abierto = %.5f\n', cot_baseline, cot_ol);

%% SIMULACION
fprintf('\n==== %s ====\n', c1.name);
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

S.exo_cl = rmfield(c1,'name');          % el parche aplica sign_cl directamente
S.exo_cl.nominal_mat = nominal_mat;

S.subject.IGset.guess_from_other_model = 1;
ruta_ig_use = ruta_ig;
if use_prev_solution_as_IG && isfolder(prev_dir)
    mots = dir(fullfile(prev_dir,'*.mot'));
    if ~isempty(mots)
        [~,ix] = max([mots.datenum]);
        ruta_ig_use = fullfile(prev_dir, mots(ix).name);
    end
end
fprintf('Hot start: %s\n', ruta_ig_use);
S.solver.IG_selection = ruta_ig_use;
S.solver.IG_selection_gaitCyclePercent = 100;

runPredSim(S, osim_exo);

%% RESULTADOS
Rr = load_R(out_dir);
cot_cl = get_cot(Rr);
st = load_stats(out_dir);
fprintf('\nCOT = %.5f | vs abierto: %+.3f %% | vs baseline: %+.3f %%\n', cot_cl, ...
    100*(cot_cl-cot_ol)/cot_ol, 100*(cot_cl-cot_baseline)/cot_baseline);
fprintf('IPOPT: %s | iter = %d\n', st.return_status, st.iter_count);
if isfield(Rr,'exo_cl')
    E = Rr.exo_cl;
    fprintf('max|tau_presc|=%.1f Nm | max|tau_dev|=%.2f Nm | max|tau_hum|=%.2f Nm | w in [%.3f %.3f]\n', ...
        max(abs(E.tau_presc(:))), max(abs(E.tau_dev(:))), max(abs(E.tau_hum(:))), min(E.w(:)), max(E.w(:)));
    fprintf('max|dTheta|=%.3f rad | max|dOmega|=%.3f rad/s\n', max(abs(E.dtheta(:))), max(abs(E.domega(:))));

    t = E.t_col; ti = 1;   % 1 = tobillo derecho, 2 = izquierdo
    figure('Name','Condicion 1'); tiledlayout(4,1);
    nexttile; plot(t,E.tau_presc(ti,:)); ylabel('\tau_{presc} [Nm]');
    nexttile; plot(t,E.w(ti,:)); ylabel('w_j'); ylim([0 1]);
    nexttile; plot(t,E.tau_dev(ti,:),t,E.tau_hum(ti,:),t,E.tau_dev(ti,:)+E.tau_hum(ti,:),'--');
    legend('\tau_{dev}','\tau_{hum}','suma'); ylabel('Nm');
    nexttile; plot(t,E.dtheta(ti,:)); ylabel('\Delta\theta [rad]'); xlabel('t [s]');
    savefig(fullfile(out_dir,'cond1_diagnostico.fig'));
end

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

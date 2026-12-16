%% run_rot_spring_sweep.m - Sensitivity to the torsional stiffness K, with plots.
% Sensibilidad de la rigidez torsional de la interfaz exo-pierna (tejido blando).
%   tau_i = K*(theta_e - theta_h),  C = 0
% Modelo: Subjects\Falisse_et_al_2022_exo, v = 1.25 m/s.
%
% Flujo:
%   1) caso sin exo (se reutiliza o se resuelve)  -> theta_h de referencia y T de zancada
%   2) un caso con exo por cada K (blando / anatomico / rigido)
%   3) post-procesamiento: panel PNG + PDF (coste metabolico y torques)
%
% Resultados en: <res_root>\no_exo, k1, k2, k3, sweep_index.mat, sweep_results.mat,
%                sensitivity_panel.png, sweep_metabolico_torques.pdf

clear; close all; clc;
import org.opensim.modeling.*
setenv('PATH', ['C:\hsl;' getenv('PATH')]);

%% ===================== 1. CONFIGURACION (editar solo aqui) =====================
cfg.test_mode = false;          % true: solo K=150, 5 iteraciones, sin post-proceso
cfg.reuse_base = false;         % false = resuelve el caso sin exo con los MISMOS ajustes
                                % que los demas (comparacion justa; ~37 min).
                                % true = reutiliza el de SoftTissue_Rotational (revisar que
                                % se corrio con el mismo solver, guess e iteraciones).

% --- rutas ---
cfg.pathRepo   = 'C:\PredSim';
cfg.zhang_path = 'C:\Users\rickh\Downloads\aal5054_zhang_sm_data_s2';
cfg.subject    = 'Falisse_et_al_2022_exo';
cfg.settingsBase = 'Falisse_et_al_2022';
cfg.res_root   = fullfile(cfg.pathRepo,'exo_project','PredSimResults','test_sebastian_k');
cfg.old_base_dir = fullfile(cfg.pathRepo,'exo_project','PredSimResults','SoftTissue_Rotational','no_exo');

% --- simulacion ---
cfg.v_target    = 1.25;         % [m/s]
cfg.lin_solver  = 'ma57';       % mismo solver en TODOS los casos
cfg.ankle_coord = 'ankle_angle_r';  % dorsiflexion + en OpenSim -> theta_pf = -ankle_angle
cfg.n_pass      = 1;            % 1 = theta_h del caso sin exo; 2 = una iteracion de punto fijo
cfg.use_base_as_ig = false;     % true = guess de los casos con exo = solucion sin exo

% --- exo (perfil de Zhang 2017, tiempos en % de la zancada) ---
cfg.exo.Mp        = 0.34;       % [Nm/kg] torque pico normalizado
cfg.exo.peak_time = 54.8;       % VERIFICAR contra Zhang 2017 (antes estaba 22.0, que cae en la
                                % respuesta a la carga y no en el empuje del tobillo)
cfg.exo.rise_time = 21.0;
cfg.exo.fall_time = 9.6;
cfg.exo.I_exo     = 0.01;       % [kg m^2] inercia efectiva del modulo (CALIBRAR)
cfg.exo.plot_profile = false;   % true para ver el perfil de asistencia y comprobar el pico

% --- casos de rigidez [N*m/rad] ---
%   K = 150 es el valor "anatomico" de partida: reemplazar por un valor con cita.
%   Referencia para juzgar K: deformacion en el pico = tau_pico / K (se imprime abajo).
cfg.cases = struct( ...
    'folder', {'k1','k2','k3'}, ...
    'K',      {30, 150, 2000}, ...
    'label',  {'Muy blando','Anatomico','Muy rigido'});

if cfg.test_mode
    cfg.cases    = struct('folder',{'k2_test'},'K',{150},'label',{'Anatomico (test)'});
    cfg.max_iter = 5;
    fprintf('*** TEST_MODE: K=150, max_iter=5, solver=%s ***\n', cfg.lin_solver);
else
    cfg.max_iter = [];          % vacio = default de PredSim
end

%% ===================== 2. PREPARACION =====================
addpath(cfg.pathRepo);
addpath(fullfile(cfg.pathRepo,'DefaultSettings'));
addpath(genpath(fullfile(cfg.pathRepo,'exo_project')));
addpath(cfg.zhang_path);
rehash;
which ankleExoRotSpring -all    % debe aparecer dentro de exo_project

osim_p = fullfile(cfg.pathRepo,'exo_project','Subjects',cfg.subject,[cfg.subject '.osim']);
if ~exist(cfg.res_root,'dir'), mkdir(cfg.res_root); end

mass_human = model_mass(osim_p);
fprintf('Masa del modelo: %.2f kg\n', mass_human);

peak_tau = cfg.exo.Mp * mass_human;
fprintf('\nDeformacion angular esperada en el pico (tau = %.1f Nm):\n', peak_tau);
for i = 1:numel(cfg.cases)
    fprintf('   %-12s K = %-5g -> %.1f deg\n', cfg.cases(i).label, cfg.cases(i).K, ...
            rad2deg(peak_tau / cfg.cases(i).K));
end

%% ===================== 3. CASO BASE (sin exo) =====================
[sv_base, src_dir] = get_base_case(cfg, osim_p);
Rb = load(sv_base,'R').R;
fprintf('Estado solver (base): %s\n', solver_status(Rb));

ig_base = '';
if cfg.use_base_as_ig
    mots = dir(fullfile(src_dir,'*.mot'));
    if ~isempty(mots), [~,im] = max([mots.datenum]); ig_base = fullfile(src_dir, mots(im).name); end
end
[th_ref, T_stride] = get_theta_h_and_T(Rb, cfg.ankle_coord);   % [rad, pf+], [s]

%% ===================== 4. CASOS CON EXO =====================
nK = numel(cfg.cases);
savenames = cell(nK,1);  diagfiles = cell(nK,1);
for i = 1:nK
    [savenames{i}, diagfiles{i}] = run_exo_case(cfg, osim_p, cfg.cases(i), ...
                                                 mass_human, th_ref, T_stride, ig_base);
    if ~isempty(savenames{i})
        Ri = load(savenames{i},'R').R;
        fprintf('Estado solver (%s): %s\n', cfg.cases(i).folder, solver_status(Ri));
    end
end

if cfg.test_mode
    fprintf('\n*** TEST_MODE terminado: revisa que la cabecera de IPOPT diga "linear solver ma57". ***\n');
    return
end

K_list = [cfg.cases.K];  K_name = {cfg.cases.folder};  labels = {cfg.cases.label};
save(fullfile(cfg.res_root,'sweep_index.mat'), ...
     'K_list','K_name','labels','savenames','diagfiles','sv_base','mass_human');

%% ===================== 5. POST-PROCESAMIENTO =====================
postprocess_rot_sweep(K_list, labels, K_name, savenames, diagfiles, sv_base, cfg.res_root);

%% ============================================================================
%%                           FUNCIONES LOCALES
%% ============================================================================

% ---------- modelo ----------
function m = model_mass(osim_p)
    model = org.opensim.modeling.Model(osim_p);  model.initSystem();
    m = 0;
    for b = 0:model.getBodySet().getSize()-1
        m = m + model.getBodySet().get(b).get_mass();
    end
end

% ---------- caso base ----------
function [sv_base, src_dir] = get_base_case(cfg, osim_p)
    base_dir = fullfile(cfg.res_root,'no_exo');
    mats = list_results(base_dir);  src_dir = base_dir;
    if cfg.reuse_base && isempty(mats) && exist(cfg.old_base_dir,'dir')
        mats = list_results(cfg.old_base_dir);  src_dir = cfg.old_base_dir;
    end
    if cfg.reuse_base && ~isempty(mats)
        [~,ib] = max([mats.datenum]);
        sv_base = fullfile(src_dir, mats(ib).name);
        fprintf('Reutilizo caso base ya resuelto: %s\n', sv_base);
    else
        fprintf('Resolviendo caso base (sin exo)...\n');
        S = base_settings(cfg, base_dir, '');
        sv_base = resolve_sv(runPredSim(S, osim_p), base_dir);
        src_dir = base_dir;
    end
end

% ---------- un caso con exo ----------
function [sv, diagfile] = run_exo_case(cfg, osim_p, c, mass_human, th_ref, T_stride, ig_base)
    sv = '';  th_i = th_ref;  T_i = T_stride;
    case_dir = fullfile(cfg.res_root, c.folder);
    diagfile = fullfile(case_dir, 'exo_diag.mat');
    for pass = 1:cfg.n_pass
        fprintf('\n=== %s (%s): K = %g N·m/rad (pasada %d/%d) ===\n', ...
                c.folder, c.label, c.K, pass, cfg.n_pass);
        S = base_settings(cfg, case_dir, ig_base);

        exo = struct();
        exo.function_name         = 'ankleExoRotSpring';
        exo.dependencies_path     = cfg.zhang_path;
        exo.peak_torque           = cfg.exo.Mp * mass_human;
        exo.peak_time             = cfg.exo.peak_time;
        exo.rise_time             = cfg.exo.rise_time;
        exo.fall_time             = cfg.exo.fall_time;
        exo.plotAssistanceProfile = cfg.exo.plot_profile;
        exo.K_rot                 = c.K;
        exo.C_rot                 = 0;                 % resorte puro
        exo.I_exo                 = cfg.exo.I_exo;
        exo.theta_h_ref           = th_i;
        exo.T_stride              = T_i;
        exo.diag_file             = diagfile;
        exo.left_right = 'r';  S.orthosis.settings{1} = exo;
        exo.left_right = 'l';  S.orthosis.settings{2} = exo;

        try
            sv = resolve_sv(runPredSim(S, osim_p), case_dir);
            if pass < cfg.n_pass
                [th_i, T_i] = get_theta_h_and_T(load(sv,'R').R, cfg.ankle_coord);
            end
        catch ME
            fprintf(2,'ERROR en %s: %s\n', c.folder, ME.message);
            sv = '';  break
        end
    end
end

% ---------- settings comunes a TODOS los casos ----------
function S = base_settings(cfg, save_folder, ig_override)
    S = initializeSettings(cfg.settingsBase);
    S.subject.name     = cfg.subject;
    S.misc.save_folder = save_folder;
    if ~exist(save_folder,'dir'), mkdir(save_folder); end
    if ~isempty(ig_override)
        ig_file = ig_override;                                   % solucion del caso sin exo
    else
        ig_file = fullfile(S.misc.main_path,'OCP','IK_Guess_Full_GC.mot');
    end
    assert(isfile(ig_file), 'No existe el guess: %s', ig_file);
    S.solver.IG_selection = ig_file;
    S.solver.IG_selection_gaitCyclePercent  = 100;
    S.subject.IG_selection_gaitCyclePercent = 100;
    S.solver.linear_solver = cfg.lin_solver;
    if ~isempty(cfg.max_iter), S.solver.max_iter = cfg.max_iter; end
    S.misc.v_pelvis_x_trgt = cfg.v_target;
end

% ---------- utilidades de archivos ----------
function m = list_results(folder)
    m = dir(fullfile(folder,'*.mat'));
    if ~isempty(m), m = m(~strcmp({m.name},'exo_diag.mat')); end
end

function p = resolve_sv(p, folder)
% runPredSim puede devolver solo el nombre; lo convierto en ruta completa.
    if ~isfile(p)
        [d,n,e] = fileparts(p);
        if isempty(e), e = '.mat'; end
        if isempty(d), d = folder; end
        p = fullfile(d, [n e]);
    end
    assert(isfile(p), 'No encuentro el resultado: %s', p);
end

function s = solver_status(R)
    s = get_field(R, {'solution.stats.return_status','solver.stats.return_status', ...
                      'stats.return_status'}, 'desconocido');
    if ~ischar(s) && ~isstring(s), s = 'desconocido'; end
end

% ---------- theta_h y duracion de zancada ----------
function [th_pf, T] = get_theta_h_and_T(R, coord)
    nQ = size(R.kinematics.Qs,2);  idx = [];
    fn = fieldnames(R.colheaders);
    for f = 1:numel(fn)
        h = R.colheaders.(fn{f});
        if iscellstr(h) && numel(h) == nQ && any(strcmp(h, coord))
            idx = find(strcmp(h, coord), 1);  break
        end
    end
    if isempty(idx)
        disp(fieldnames(R.colheaders));
        error('No encontre %s en R.colheaders (Qs tiene %d columnas).', coord, nQ);
    end
    q = R.kinematics.Qs(:,idx);                    % PredSim guarda rotaciones en grados
    fprintf('theta_h: %d muestras, rango %.1f a %.1f deg (%s)\n', numel(q), min(q), max(q), coord);
    th_pf = -deg2rad(q(:));

    T = get_field(R, {'spatiotemp.stride_time','spatiotemp.duration', ...
                      'spatiotemp.gait_cycle_duration','spatiotemp.tf', ...
                      'time.stride','misc.stride_time'}, NaN);
    if isnan(T)
        f = get_field(R, {'spatiotemp.stride_freq','spatiotemp.stride_frequency'}, NaN);
        if ~isnan(f), T = 1/f(1); end
    end
    if isnan(T)
        disp(fieldnames(R.spatiotemp));
        error('No encontre el tiempo de zancada (ver campos de R.spatiotemp arriba).');
    end
    fprintf('Tiempo de zancada: %.3f s\n', T);
end

% ---------- metabolico ----------
function m = get_metabolic(R)
    m = get_field(R, {'metabolics.Bhargava2004.cost_of_transport', ...
                      'metabolics.Bhargava2004.cost_per_distance', ...
                      'metabolics.cost_of_transport'}, NaN);
    if ~isnan(m), m = m(1); return; end
    % Fallback: escalar tipo "cost"/"cot" dentro de R.metabolics
    if ~isfield(R,'metabolics'), error('R no tiene el campo metabolics.'); end
    found = scan_struct(R.metabolics, 'metabolics');
    if isempty(found), disp(R.metabolics); error('Sin escalares de coste en R.metabolics.'); end
    names = found(:,1);  vals = found(:,2);
    iscost = contains(lower(names),'cost') | contains(lower(names),'cot');
    pick = find(iscost & contains(lower(names),'bhargava'), 1);
    if isempty(pick), pick = find(iscost, 1); end
    if isempty(pick), pick = 1; end
    persistent shown
    if isempty(shown)
        fprintf('Campos metabolicos encontrados:\n');
        for k = 1:numel(names), fprintf('   %s = %g\n', names{k}, vals{k}); end
        fprintf('--> uso: %s\n', names{pick});  shown = true;
    end
    m = vals{pick};
end

function out = scan_struct(s, prefix)
    out = cell(0,2);  fn = fieldnames(s);
    for k = 1:numel(fn)
        v = s.(fn{k});  nm = [prefix '.' fn{k}];
        if isstruct(v),                      out = [out; scan_struct(v, nm)]; %#ok<AGROW>
        elseif isnumeric(v) && isscalar(v),  out(end+1,:) = {nm, double(v)}; %#ok<AGROW>
        end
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

function a = muscle_act(R, names, t)
    a = nan(numel(t),1);
    try
        hdr = R.colheaders.muscles;
        for k = 1:numel(names)
            idx = find(strcmp(hdr, names{k}), 1);
            if ~isempty(idx)
                x = R.muscles.a(:,idx);
                a = interp1(linspace(0,100,numel(x)), x, t, 'linear')';  return
            end
        end
    catch
    end
end

% ---------- post-procesamiento ----------
function postprocess_rot_sweep(K_list, labels, K_name, savenames, diagfiles, sv_base, res_root)
    nK = numel(K_list);  colors = lines(nK);  t = linspace(0,100,101);
    Rb = load(sv_base,'R').R;
    sol_b = muscle_act(Rb,{'soleus_r'},t);
    mg_b  = muscle_act(Rb,{'gasmed_r','med_gas_r','gastroc_r'},t);
    met_b = get_metabolic(Rb);

    D = cell(nK,1);
    for i = 1:nK
        if isempty(savenames{i}), continue; end
        X = load(diagfiles{i});  R = load(savenames{i},'R').R;
        d = struct();
        d.gc = X.gc(:);  d.tau_e = X.tau_e(:);  d.tau_i = X.tau_i(:);
        d.delta_deg = rad2deg(X.delta(:));
        d.sol = muscle_act(R,{'soleus_r'},t);
        d.mg  = muscle_act(R,{'gasmed_r','med_gas_r','gastroc_r'},t);
        d.met = get_metabolic(R);
        ts = X.gc(:)/100*X.T;
        d.work_pos = trapz(ts, max(X.tau_i(:) .* gradient(X.theta_h(:), ts), 0));   % [J]
        D{i} = d;
    end
    i0 = find(~cellfun(@isempty, D), 1);
    if isempty(i0), warning('Ningun caso con exo se resolvio; nada que graficar.'); return; end
    ok = ~cellfun(@isempty, D);

    [~,ipk] = max(D{i0}.tau_e);
    fprintf('\nPico de tau_e: %.1f Nm en %.0f%% del ciclo (el empuje del tobillo es ~50-60%%).\n', ...
            D{i0}.tau_e(ipk), D{i0}.gc(ipk));
    for i = find(ok)'
        fprintf('  %-12s K=%-5g coste = %.4f (sin exo %.4f) -> reduccion %+.2f%%\n', ...
                labels{i}, K_list(i), D{i}.met, met_b, 100*(met_b - D{i}.met)/met_b);
    end

    pdf_out = fullfile(res_root,'sweep_metabolico_torques.pdf');
    if isfile(pdf_out), delete(pdf_out); end

    % ---- Pagina 1: coste metabolico ----
    f1 = figure('Color','w','Units','centimeters','Position',[2 2 18 12]);
    vals = [met_b; cellfun(@(d) d.met, D(ok))];
    bar_labels = [{'Sin exo'}, arrayfun(@(i) sprintf('%s\nK=%g',labels{i},K_list(i)), find(ok)', 'UniformOutput', false)];
    b = bar(1:numel(vals), vals, 0.6, 'FaceColor','flat');
    b.CData(1,:) = [0.5 0.5 0.5];
    idx_ok = find(ok)';
    for j = 1:numel(idx_ok), b.CData(j+1,:) = colors(idx_ok(j),:); end
    hold on; grid on; box on;
    for j = 1:numel(idx_ok)
        red = 100*(met_b - vals(j+1))/met_b;      % positivo = el exo reduce el coste
        text(j+1, vals(j+1), sprintf('%+.1f%%', red), 'HorizontalAlignment','center', ...
             'VerticalAlignment','bottom','FontSize',10);
    end
    set(gca,'XTick',1:numel(vals),'XTickLabel',bar_labels,'FontSize',10);
    ylabel('Coste metabolico (Bhargava 2004)');
    title('Coste metabolico vs rigidez de la interfaz (% = reduccion vs sin exo)');
    ymax = max(vals,[],'omitnan');
    if ~isnan(ymax) && ymax > 0, ylim([0 ymax*1.15]); end
    exportgraphics(f1, pdf_out, 'ContentType','vector');

    % ---- Pagina 2: torque exo vs torques en el hueso ----
    f2 = figure('Color','w','Units','centimeters','Position',[2 2 18 12]);
    hold on; grid on; box on;
    plot(D{i0}.gc, D{i0}.tau_e, 'k--', 'LineWidth', 2.5, 'DisplayName', ...
         sprintf('\\tau_e exo (baseline, pico %.1f Nm)', max(D{i0}.tau_e)));
    for i = idx_ok
        [~,ie] = max(D{i}.tau_e);  [pk,ii] = max(D{i}.tau_i);
        plot(D{i}.gc, D{i}.tau_i, 'Color', colors(i,:), 'LineWidth', 2, 'DisplayName', ...
             sprintf('\\tau_i hueso, %s K=%g (pico %.1f Nm, lag %+.1f%%)', ...
                     labels{i}, K_list(i), pk, D{i}.gc(ii)-D{i}.gc(ie)));
    end
    xlabel('Ciclo de marcha [%]'); ylabel('Torque [N·m]');
    title('Torque del actuador vs torque transmitido al hueso');
    legend('Location','best'); set(gca,'FontSize',10);
    exportgraphics(f2, pdf_out, 'ContentType','vector', 'Append', true);

    % ---- Panel de 4 graficas (PNG) ----
    figure('Color','w','Position',[50 50 1300 850]);

    subplot(2,2,1); hold on; grid on;
    plot(D{i0}.gc, D{i0}.tau_e, 'k--', 'LineWidth', 2, 'DisplayName', '\tau_e (actuador)');
    for i = idx_ok
        plot(D{i}.gc, D{i}.tau_i, 'Color', colors(i,:), 'LineWidth', 2, 'DisplayName', ...
             sprintf('\\tau_i K=%g', K_list(i)));
    end
    xlabel('Ciclo de marcha [%]'); ylabel('Torque [N·m]');
    title('Torque actuador \tau_e vs transmitido \tau_i'); legend('Location','best');

    subplot(2,2,2); hold on; grid on;
    for i = idx_ok
        plot(D{i}.gc, D{i}.delta_deg, 'Color', colors(i,:), 'LineWidth', 2, 'DisplayName', sprintf('K=%g',K_list(i)));
    end
    xlabel('Ciclo de marcha [%]'); ylabel('\delta = \theta_e - \theta_h [deg]');
    title('Deformacion angular de la interfaz'); legend('Location','best');

    subplot(2,2,3); hold on; grid on;
    for i = idx_ok
        plot(t, 100*(D{i}.sol - sol_b), 'Color', colors(i,:), 'LineWidth', 2, 'DisplayName', sprintf('SOL K=%g',K_list(i)));
        plot(t, 100*(D{i}.mg  - mg_b), '--', 'Color', colors(i,:), 'LineWidth', 1.5, 'DisplayName', sprintf('MG K=%g',K_list(i)));
    end
    yline(0,'-','Color',[.5 .5 .5],'HandleVisibility','off');
    xlabel('Ciclo de marcha [%]'); ylabel('\Delta activacion vs sin exo [% pts]');
    title('Cambio de activacion (negativo = reduccion)'); legend('Location','best','NumColumns',2);

    subplot(2,2,4);
    work   = cellfun(@(d) d.work_pos, D(ok));
    metred = cellfun(@(d) 100*(met_b - d.met)/met_b, D(ok));
    yyaxis left;  bar(idx_ok, work); ylabel('Trabajo positivo transmitido [J]');
    yyaxis right; plot(idx_ok, metred, 'ko-', 'LineWidth', 2); ylabel('Reduccion metabolica vs sin exo [%]');
    set(gca,'XTick',1:nK,'XTickLabel',K_name);
    title('Trabajo transmitido y coste metabolico'); grid on;

    sgtitle('Sensibilidad de la rigidez torsional de interfaz (v = 1.25 m/s)');
    saveas(gcf, fullfile(res_root,'sensitivity_panel.png'));
    save(fullfile(res_root,'sweep_results.mat'),'D','K_list','K_name','labels','met_b');
    fprintf('\nPDF: %s\nPNG: %s\n', pdf_out, fullfile(res_root,'sensitivity_panel.png'));
end

function out = preparar_perfil_Mef(res_mat, mot_file, zhang_path, dx, dz, out_dir)
% PREPARAR_PERFIL_MEF  Calcula M_ef(t) con interfaz_exo_2d a partir de la cinematica y el
% torque de un resultado de PredSim con ankleExoZhang2017, en la MISMA indexacion de malla
% que usa ankleExoZhang2017 (j = 1..2N, "indice combinado"), y prepara el guess .mot
% alineado con la malla 1 del resultado de referencia.
%
% Parametros de interfaz: Lc = 0.30, kn = 20e3, kt = 10e3, kphi = 5, b = 0.
% Salidas en out_dir: perfil_Mef.mat (M_ef_c, tau_c, theta_c, F_n_c, F_t_c, ...) y guess_alineado.mot

addpath(fileparts(fileparts(mfilename('fullpath'))));   % 07_interface_2D
L = load(res_mat, 'R');  R = L.R;
ia = find(strcmp(R.colheaders.coordinates, 'ankle_angle_r'));
idx = R.ground_reaction.idx_GC(:);           % fila GC k  <->  indice combinado idx(k)
Ns  = numel(idx);                            % 2N = 100
st  = R.S.orthosis.settings{1};
assert(strcmp(st.function_name,'ankleExoZhang2017'), 'El resultado de referencia no es ankleExoZhang2017');
p = [st.peak_torque st.peak_time st.rise_time st.fall_time];

% torque exacto del perfil en indice combinado (igual que ankleExoZhang2017)
tmp = pwd; cd(zhang_path); fun = str2func('desired_torque_generator'); cd(tmp);
tau_c = arrayfun(@(j) fun(j/Ns, 1, p), 1:Ns);
% chequeo contra lo guardado por PredSim
tau_gc = -R.orthosis.combined.T_coord(:, ia);
tau_c_chk = zeros(1,Ns); tau_c_chk(idx) = tau_gc;
fprintf('[perfil] corr(tau perfil, -T_coord) = %.4f, max|dif| = %.2f N*m\n', corr(tau_c(:), tau_c_chk(:)), max(abs(tau_c - tau_c_chk)));

theta_c = zeros(1,Ns); theta_c(idx) = deg2rad(R.kinematics.Qs(:, ia));   % dorsiflexion +
T  = R.time.mesh_GC(end) - R.time.mesh_GC(1);
t  = (0:Ns)'*T/Ns;                                   % ciclo cerrado
th = [theta_c(:); theta_c(1)];  ta = [tau_c(:); tau_c(1)];

P = params_interfaz();
P.d = [dx; dz]; P.c = [0; 0.30];
P.kn = 20e3; P.kt = 10e3; P.kphi = 5; P.bn = 0; P.bt = 0; P.bphi = 0; P.modo = 'torque';
S = interfaz_exo_2d(t, th, ta, P);

out.M_ef_c  = S.M_ef(1:Ns)';
out.tau_c   = tau_c;
out.theta_c = theta_c;
out.F_n_c   = S.F_normal(1:Ns)';
out.F_t_c   = S.F_shear(1:Ns)';
out.idx_GC  = idx;
out.P = P; out.S = S; out.T = T;
out.fuente = res_mat;
fprintf('[perfil] dx=%.3f dz=%.3f: pico tau = %.2f, pico M_ef = %.2f N*m, |Fn|max = %.1f N, |Ft|max = %.1f N\n', ...
    dx, dz, max(tau_c), max(out.M_ef_c), max(abs(out.F_n_c)), max(abs(out.F_t_c)));

if ~exist(out_dir,'dir'), mkdir(out_dir); end
save(fullfile(out_dir,'perfil_Mef.mat'), '-struct', 'out');

% ---- guess: 1 ciclo del .mot (2 ciclos, empieza en HS derecho) desde la fase de la malla 1
if ~isempty(mot_file)
    r0 = find(idx == 1);                        % fila GC donde cae la malla 1 del OCP
    txt = fileread(mot_file);
    k = strfind(txt, 'endheader');
    hdr_end = k(1) + numel('endheader');
    lines = regexp(txt(hdr_end:end), '\r?\n', 'split');
    lines = lines(~cellfun(@isempty, strtrim(lines)));
    colh  = lines{1};
    D = cell2mat(cellfun(@(s) sscanf(s, '%f')', lines(2:end), 'UniformOutput', false)');
    nrows = size(D,1);
    assert(nrows >= r0 + Ns - 1, 'El .mot no tiene suficientes filas');
    G = D(r0:r0+Ns-1, :);
    G(:,1) = G(:,1) - G(1,1);
    heads = strtrim(regexp(colh, '\t', 'split'));  heads = heads(~cellfun(@isempty,heads));
    jtx = find(strcmp(heads, 'pelvis_tx'));
    if ~isempty(jtx), G(:,jtx) = G(:,jtx) - G(1,jtx); end
    gfile = fullfile(out_dir, 'guess_alineado.mot');
    fid = fopen(gfile, 'w');
    fprintf(fid, 'guess_alineado\nversion=1\nnRows=%d\nnColumns=%d\ninDegrees=yes\nendheader\n', size(G,1), size(G,2));
    fprintf(fid, '%s\n', strjoin(heads, '\t'));
    fprintf(fid, [repmat('%.8f\t', 1, size(G,2)-1) '%.8f\n'], G');
    fclose(fid);
    fprintf('[perfil] guess alineado (filas %d-%d de %s) -> %s\n', r0, r0+Ns-1, mot_file, gfile);
end
end

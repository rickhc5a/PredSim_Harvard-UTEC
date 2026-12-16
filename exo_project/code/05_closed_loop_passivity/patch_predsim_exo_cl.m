function patch_predsim_exo_cl(ocp_path, action)
% PATCH_PREDSIM_EXO_CL  Inserta automaticamente en OCP_formulation.m la
% correccion de lazo cerrado del exo en ambos tobillos:
%
%     dTau = -k*(theta - theta_nom) - b*(omega - omega_nom)
%
% El torque prescrito (T_ankle de ankleExoCustom) NO se toca: esta funcion
% solo agrega el termino correctivo, asi que con k = b = 0 (o estados =
% nominales) se recupera exactamente la corrida base con exo.
%
% Uso:
%   patch_predsim_exo_cl();                       % ruta por defecto
%   patch_predsim_exo_cl('C:\PredSim\OCP\OCP_formulation.m');
%   patch_predsim_exo_cl([], 'restore');          % vuelve al original
%
% Despues de parchear, en tu script de corrida define (antes de llamar a
% PredSim):
%   S.exo_cl.k           = 5;     % [Nm/rad]
%   S.exo_cl.b           = 0.5;   % [Nm*s/rad]
%   S.exo_cl.nominal_mat = 'ruta\a\corrida_base.mat';
% Sin S.exo_cl el codigo parcheado se comporta igual que el original.
%
% Los puntos de insercion se buscan por patron de texto (no por numero de
% linea). Si un patron no se encuentra o es ambiguo, la funcion se detiene
% sin modificar nada. Se crea un respaldo: <archivo>.bak_exo_cl

    if nargin < 1 || isempty(ocp_path)
        ocp_path = fullfile('C:\PredSim', 'OCP', 'OCP_formulation.m');
    end
    if nargin < 2 || isempty(action)
        action = 'patch';
    end
    assert(isfile(ocp_path), 'No existe el archivo: %s', ocp_path);
    bak = [ocp_path '.bak_exo_cl'];

    switch lower(action)
        case 'restore'
            assert(isfile(bak), 'No hay respaldo: %s', bak);
            copyfile(bak, ocp_path, 'f');
            fprintf('Restaurado desde %s\n', bak);
            return
        case 'patch'
            % sigue abajo
        otherwise
            error('action debe ser ''patch'' o ''restore''.');
    end

    %% Leer archivo
    txt = fileread(ocp_path);
    txt = strrep(txt, sprintf('\r\n'), newline);
    L   = splitlines(string(txt));      % string array, una linea por fila

    if any(contains(L, 'EXO_CL_PATCH'))
        fprintf('El archivo ya esta parcheado. Nada que hacer.\n');
        return
    end

    %% Bloques a insertar
    blkA = [ ...
        "% >>> EXO_CL_PATCH (declaraciones)"
        "th_nomk = MX.sym('th_nomk', 2, d);   % theta nominal tobillos [r;l], por intervalo"
        "om_nomk = MX.sym('om_nomk', 2, d);   % omega nominal tobillos [r;l], por intervalo"
        "idx_ank = [model_info.ExtFunIO.coordi.ankle_angle_r, ..."
        "           model_info.ExtFunIO.coordi.ankle_angle_l];"
        "if isfield(S,'exo_cl') && ~isempty(S.exo_cl)"
        "    k_exo = S.exo_cl.k;  b_exo = S.exo_cl.b;"
        "else"
        "    k_exo = 0;  b_exo = 0;"
        "end"
        "% <<< EXO_CL_PATCH"];

    blkB = [ ...
        "    % >>> EXO_CL_PATCH (ley de control)"
        "    th_j = Qskj_nsc(idx_ank, j+1);      % rad"
        "    om_j = Qdotskj_nsc(idx_ank, j+1);   % rad/s"
        "    M_exo_cl = MX(nq.all,1);"
        "    M_exo_cl(idx_ank) = -k_exo*(th_j - th_nomk(:,j)) - b_exo*(om_j - om_nomk(:,j));"
        "    M_ort_coord_totj = M_ort_coord_totj + M_exo_cl;   % entra a Ti"
        "    % <<< EXO_CL_PATCH"];

    blkC = [ ...
        "% >>> EXO_CL_PATCH (entradas de f_coll)"
        "coll_input_vars_def = [coll_input_vars_def, {th_nomk, om_nomk}];"
        "% <<< EXO_CL_PATCH"];

    blkD = [ ...
        "% >>> EXO_CL_PATCH (valores nominales)"
        "if isfield(S,'exo_cl') && ~isempty(S.exo_cl) && isfield(S.exo_cl,'nominal_mat')"
        "    Sn_cl = load(S.exo_cl.nominal_mat, 'q_col_opt_unsc', 'qdot_col_opt_unsc');"
        "    assert(isfield(Sn_cl,'q_col_opt_unsc') && isfield(Sn_cl,'qdot_col_opt_unsc'), ..."
        "        'El .mat nominal no tiene q_col_opt_unsc/qdot_col_opt_unsc. Re-corre la base con el parche.');"
        "    th_nom = Sn_cl.q_col_opt_unsc.rad(:, idx_ank)';     % 2 x (d*N), rad"
        "    om_nom = Sn_cl.qdot_col_opt_unsc.rad(:, idx_ank)';  % 2 x (d*N), rad/s"
        "    assert(isequal(size(th_nom), [2, d*N]), ..."
        "        'La nominal tiene otra malla (N o d distintos) que esta corrida.');"
        "else"
        "    th_nom = zeros(2, d*N);  om_nom = zeros(2, d*N);"
        "end"
        "coll_input_vars_eval = [coll_input_vars_eval, {th_nom, om_nom}];"
        "% <<< EXO_CL_PATCH"];

    blkE = [ ...
        "% >>> EXO_CL_PATCH (guardar estados des-escalados para usarlos como nominal)"
        "if exist('q_col_opt_unsc','var') && exist('qdot_col_opt_unsc','var')"
        "    save(Outname, 'q_col_opt_unsc', 'qdot_col_opt_unsc', '-append');"
        "end"
        "% <<< EXO_CL_PATCH"];

    %% Localizar puntos de insercion (cada patron debe ser unico)
    iA = find_one(L, '^\s*h\s*=\s*tfk\s*/\s*N\s*;',                            'h = tfk/N;');
    iB = find_one(L, '^\s*M_ort_coord_totj\s*=\s*M_ort_coordk\s*\+\s*M_ort_coordj', 'M_ort_coord_totj = ...');
    iC = find_one(L, '^\s*f_coll\s*=\s*Function\(',                            'f_coll = Function(...');
    iD = find_one(L, '^\s*coll_ineq_constr_distance\s*=\s*cell\(',             'coll_ineq_constr_distance = cell(...');
    iE = find_one(L, '^\s*save\(Outname,\s*''w_opt'',\s*''stats'',\s*''setup'',\s*''R''', 'save(Outname,''w_opt'',...,''R'',...)');

    % Orden esperado en el archivo (sanidad)
    assert(iA < iB && iB < iC && iC < iD && iD < iE, ...
        'Los puntos de insercion no estan en el orden esperado. No se modifico nada.');

    %% Insertar de abajo hacia arriba para no desplazar indices
    L = [L(1:iE); blkE; L(iE+1:end)];          % despues del save final
    L = [L(1:iD-1); blkD; L(iD:end)];          % antes de coll_ineq_constr_distance
    L = [L(1:iC-1); blkC; L(iC:end)];          % antes de f_coll = Function
    L = [L(1:iB); blkB; L(iB+1:end)];          % despues de M_ort_coord_totj
    L = [L(1:iA); blkA; L(iA+1:end)];          % despues de h = tfk/N

    %% Respaldo y escritura
    copyfile(ocp_path, bak, 'f');
    fid = fopen(ocp_path, 'w');
    assert(fid > 0, 'No se pudo abrir %s para escribir.', ocp_path);
    cleaner = onCleanup(@() fclose(fid));
    fwrite(fid, char(strjoin(L, newline)), 'char');
    clear cleaner;

    fprintf('Parche aplicado a %s\n', ocp_path);
    fprintf('  Respaldo: %s\n', bak);
    fprintf('  Insertado en lineas (originales): %d, %d, %d, %d, %d\n', iA, iB, iC, iD, iE);
    fprintf('Siguiente paso: re-corre la base (k=b=0) para que su .mat guarde q_col_opt_unsc y qdot_col_opt_unsc.\n');
end

function i = find_one(L, pat, name)
    hits = find(~cellfun(@isempty, regexp(cellstr(L), pat, 'once')));
    assert(numel(hits) == 1, ...
        ['Patron "%s" encontrado %d veces (se esperaba 1). ' ...
         'No se modifico nada; pegame esa zona de tu archivo.'], name, numel(hits));
    i = hits;
end

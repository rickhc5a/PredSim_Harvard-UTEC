function tau = exo_assist_profile_mesh(S, N)
% exo_assist_profile_mesh
%   Reconstruye el torque de asistencia prescrito [Nm] en cada intervalo de malla,
%   para el tobillo derecho (fila 1) e izquierdo (fila 2), replicando EXACTAMENTE
%   la logica de ankleExoCustom (opcion de perfil cargado desde .mat).
%   OUTPUT: tau (2 x N), con signo del perfil.
tau = zeros(2,N);
sides = {'r','l'};
phase_shift = 22/100;
for is = 1:2
    so = [];
    for io = 1:numel(S.orthosis.settings)
        c = S.orthosis.settings{io};
        if isfield(c,'left_right') && strcmp(c.left_right, sides{is})
            so = c; break;
        end
    end
    if isempty(so), continue; end
    assert(isfield(so,'torque_profile_file') && ~isempty(so.torque_profile_file), ...
        'exo_assist_profile_mesh: solo se soporta el perfil cargado desde .mat (torque_profile_file).');
    if isfield(so,'isFullGaitCycle'), isFull = so.isFullGaitCycle; else, isFull = false; end
    if isFull, N_stride = N; else, N_stride = 2*N; end
    mesh_control = 1:N;
    if strcmp(sides{is},'l')
        mesh_control = mesh_control + N_stride/2;
        mesh_control = mod(mesh_control - 1, N_stride) + 1;
    end
    P = load(so.torque_profile_file, 'phaseGrid', 'Torque_out_cycle');
    xq = mod(mesh_control/N_stride + phase_shift, 1);
    tau(is,:) = interp1(P.phaseGrid(:), P.Torque_out_cycle(:), xq, 'linear');
end
assert(all(isfinite(tau(:))), 'exo_assist_profile_mesh: valores no finitos (xq fuera del rango del perfil).');
end

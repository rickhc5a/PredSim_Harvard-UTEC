
function [exo] = ankleExoCustom(init, settings_orthosis)
% BORRADOR_ANKLEEXOCUSTOM - Unfinished draft of ankleExoCustom (do not run).
% (Pega aquí todo el contenido de tu función modificada)
...
% -------------------------------------------------------------------------
% Ankle exoskeleton with two assistance-profile options:
%   1. Load a filtered torque profile from a MAT file.
%   2. Generate the original Zhang 2017 torque profile.
%
% MAT file requirements:
%   - phaseGrid
%   - Torque_out_cycle
%
% Original author: Lars D'Hondt
% Modified: MAT-file support for filtered torque profiles
% -------------------------------------------------------------------------

%% Create Orthosis object

exo = Orthosis('exo', init, true);

%% Read settings

if isfield(settings_orthosis, 'isFullGaitCycle')
    isFullGaitCycle = settings_orthosis.isFullGaitCycle;
else
    isFullGaitCycle = false;
end

side = settings_orthosis.left_right;

%% Number of control intervals

N_control = exo.getNmesh();

if isFullGaitCycle
    N_stride = N_control;
else
    N_stride = N_control * 2;
end

%% Mesh points for control

mesh_control = 1:N_control;

% Shift mesh by half a stride for the left side
if strcmp(side, 'l')
    mesh_control = mesh_control + N_stride/2;
    mesh_control = mod(mesh_control - 1, N_stride) + 1;
end

%% Initialize torque

T_ankle = zeros(3, N_control);

phase_shift = 22/100;

%% Load filtered profile or generate original Zhang profile

if isfield(settings_orthosis, 'torque_profile_file') && ...
        ~isempty(settings_orthosis.torque_profile_file)

    % -------------------------------------------------------------
    % OPTION 1: Load filtered torque profile from MAT file
    % -------------------------------------------------------------

    profile_file = settings_orthosis.torque_profile_file;

    assert(isfile(profile_file), ...
        'Torque profile file not found: %s', profile_file);

    P = load(profile_file, 'phaseGrid', 'Torque_out_cycle');

    assert(isfield(P, 'phaseGrid') && ...
           isfield(P, 'Torque_out_cycle'), ...
        'MAT file must contain phaseGrid and Torque_out_cycle.');

    phase_profile = P.phaseGrid(:);
    torque_profile = P.Torque_out_cycle(:);

    assert(numel(phase_profile) == numel(torque_profile), ...
        'phaseGrid and Torque_out_cycle must have the same length.');

    assert(all(diff(phase_profile) > 0), ...
        'phaseGrid must be strictly increasing.');

    % Interpolate the filtered profile at PredSim control points
    for i = 1:N_control

        xq = mod(mesh_control(i)/N_stride + phase_shift, 1);

        T_ankle(3,i) = interp1( ...
            phase_profile, ...
            torque_profile, ...
            xq, ...
            'linear');

    end

else

    % -------------------------------------------------------------
    % OPTION 2: Original Zhang 2017 torque profile
    % -------------------------------------------------------------

    exo_params = [ ...
        settings_orthosis.peak_torque, ...
        settings_orthosis.peak_time, ...
        settings_orthosis.rise_time, ...
        settings_orthosis.fall_time];

    tmp = pwd;

    try
        cd(settings_orthosis.dependencies_path);

        fun = str2func('desired_torque_generator');

        for i = 1:N_control

            xq = mod(mesh_control(i)/N_stride + phase_shift, 1);

            T_ankle(3,i) = fun(xq, 1, exo_params);

        end

        cd(tmp);

    catch ME
        cd(tmp);
        rethrow(ME);
    end

end

%% Apply exoskeleton torque

exo.addBodyMoment( ...
    T_ankle, ...
    ['T_exo_shank_', side], ...
    ['tibia_', side]);

exo.addBodyMoment( ...
    -T_ankle, ...
    ['T_exo_foot_', side], ...
    ['calcn_', side], ...
    ['tibia_', side]);

%% Plot assistance profile if requested

if isfield(settings_orthosis, 'plotAssistanceProfile')

    if isa(settings_orthosis.plotAssistanceProfile, 'matlab.ui.Figure')

        figure(settings_orthosis.plotAssistanceProfile);
        plotAssistanceProfile = true;

    elseif settings_orthosis.plotAssistanceProfile

        figure();
        plotAssistanceProfile = true;

    else

        plotAssistanceProfile = false;

    end

    if plotAssistanceProfile

        if strcmp(side, 'l')
            legName = 'left';
        else
            legName = 'right';
        end

        hold on;

        plot( ...
            (1:N_control)/N_stride*100, ...
            T_ankle(3,:), ...
            'DisplayName', legName);

        xlabel('Stride [%]');
        ylabel('Assistance [Nm]');
        title('Ankle exoskeleton assistance profile');
        legend('Location', 'best');

    end

end

end

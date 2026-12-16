%% run_exo_cuff_test_v1.m - Version 1 of run_exo_cuff_test (exo welded to the leg).
% --------------------------------------------------------------------------
% run_exo_cuff_test
%   Test script for exoCuffSpringDamper on a model with the exo already
%   added to the .osim. NOT RUN by the author (no MATLAB available).
%
%   Steps:
%     1) Edit the "USER SETTINGS" block.
%     2) Run with dry_run = true: checks body names, computes exo points,
%        builds the Orthosis object and its CasADi function (seconds).
%     3) If that works, set dry_run = false to run the full simulation.
%
%   Before the full run: fix Orthosis.m line 188 so that
%   getPointVelocities returns self.PointVelocities (not PointPositions).
% --------------------------------------------------------------------------
clear; close all; clc

%% USER SETTINGS ---------------------------------------------------------
% Root folder of the PredSim copy that contains Subjects\Falisse_et_al_2022_exo
pathRepo = 'C:\PredSim';

subject_name = 'Falisse_et_al_2022_exo';

dry_run = true;          % true: only check setup. false: run full simulation.

% Folder where your exo model currently lives (copied to PredSim\Subjects
% automatically if it is not there yet)
source_subject_folder = 'C:\PredSim\exo_project\Subjects\Falisse_et_al_2022_exo';

human_body = 'tibia_r';      % human body the cuff presses on (shank)
exo_body   = 'exo_shank_r';  % exo shank body in your .osim

% Points on the HUMAN body, in the human body frame [m] (one row per point).
% Placeholders: two points along the tibia (origin at the knee, y downward).
% Edit to where the real cuff is.
human_points = [0 -0.10 0;
                0 -0.25 0];

K = 2e4;   % stiffness [N/m]; start high, then sweep downwards
D = 10;    % damping [Ns/m]
%% -----------------------------------------------------------------------

addpath(fullfile(pathRepo,'DefaultSettings'))
addpath(pathRepo)
addpath(fullfile(pathRepo,'WearableDevices'))

% copy the subject folder to PredSim\Subjects if needed
subject_target = fullfile(pathRepo,'Subjects',subject_name);
if ~isfolder(subject_target)
    if ~isfolder(source_subject_folder)
        error('Source subject folder not found: %s', source_subject_folder);
    end
    copyfile(source_subject_folder, subject_target);
    disp(['Copied subject folder to ' subject_target])
end
if ~isfile(fullfile(subject_target,['settings_' subject_name '.m']))
    warning(['settings_%s.m not found in %s. Copy settings_Falisse_et_al_2022.m ' ...
        'from Subjects\Falisse_et_al_2022 and rename it.'], subject_name, subject_target);
end
if ~isfile(fullfile(pathRepo,'WearableDevices','exoCuffSpringDamper.m'))
    error('exoCuffSpringDamper.m not found in %s', fullfile(pathRepo,'WearableDevices'));
end

osim_path = fullfile(subject_target,[subject_name '.osim']);
if ~isfile(osim_path)
    error('Model not found: %s', osim_path);
end

%% Check bodies and compute exo points (coincident with human points in the
%% default pose, so the zero-rest-length springs start with zero force)
import org.opensim.modeling.*;
model = Model(osim_path);
state = model.initSystem();
model.realizePosition(state);

n_bodies = model.getBodySet().getSize();
body_names = cell(1,n_bodies);
for i = 1:n_bodies
    body_names{i} = char(model.getBodySet().get(i-1).getName());
end
if ~ismember(human_body, body_names)
    error('human_body "%s" not in model. Bodies: %s', human_body, strjoin(body_names,', '));
end
if ~ismember(exo_body, body_names)
    error('exo_body "%s" not in model. Bodies: %s', exo_body, strjoin(body_names,', '));
end

bH = model.getBodySet().get(human_body);
bE = model.getBodySet().get(exo_body);
nP = size(human_points,1);
exo_points = zeros(nP,3);
for i = 1:nP
    pG = bH.findStationLocationInGround(state, ...
        Vec3(human_points(i,1), human_points(i,2), human_points(i,3)));
    pE = model.getGround().findStationLocationInAnotherFrame(state, pG, bE);
    exo_points(i,:) = [pE.get(0), pE.get(1), pE.get(2)];
end
disp('Exo points in exo body frame (coincide with human points in default pose):')
disp(exo_points)
% NOTE: this assumes the default coordinate values of the .osim are the
% reference pose where human and exo are aligned.

%% Orthosis settings
c = struct();
c.function_name = 'exoCuffSpringDamper';
c.tag           = 'cuff1';
c.human_body    = human_body;
c.exo_body      = exo_body;
c.human_points  = human_points;
c.exo_points    = exo_points;
c.K             = K;
c.D             = D;

%% Dry run: build the Orthosis and its CasADi function only
if dry_run
    init.Nmesh = 1;
    init.osimPath = osim_path;
    cuff = exoCuffSpringDamper(init, c);
    cuff.createCasadiFunction();
    disp('Dry run OK: Orthosis object and CasADi function were created.')
    return
end

%% Full simulation
S = initializeSettings(subject_name);
S.subject.name = subject_name;
S.misc.save_folder = fullfile(pathRepo,'exo_project','PredSimResults','cuff_test');
S.orthosis.settings{1} = c;

[savename] = runPredSim(S, osim_path);
disp(savename)

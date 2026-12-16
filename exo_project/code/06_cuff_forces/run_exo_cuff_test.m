%% run_exo_cuff_test.m - Simulation with the cuff force (exoCuffSpringDamper). Final version.
% --------------------------------------------------------------------------
% run_exo_cuff_test   (v2)
%   Test script for exoCuffSpringDamper on a model whose exo shank is
%   connected to the human ONLY through the cuff (i.e. after running
%   add_exo_ankle_hinge). NOT RUN by the author (no MATLAB available).
%
%   Steps:
%     1) Edit the "USER SETTINGS" block.
%     2) Run with dry_run = true: checks body names and that the exo shank
%        is not rigidly welded, computes exo points, builds the Orthosis and
%        its CasADi function (seconds).
%     3) If that works, set dry_run = false to run the full simulation.
%
%   Needs Orthosis.m line 188 fixed: getPointVelocities must return
%   self.PointVelocities (not PointPositions).
% --------------------------------------------------------------------------
clear; close all; clc

%% USER SETTINGS ---------------------------------------------------------
% Root folder of the PredSim copy that contains Subjects\<subject_name>
pathRepo = 'C:\PredSim';

subject_name = 'Falisse_et_al_2022_exo_hinge';

dry_run = false;          % true: only check setup. false: run full simulation.

% Optional: folder to copy the subject from IF it is missing in PredSim\Subjects.
% Leave '' for the hinge subject (it is created by add_exo_ankle_hinge.m).
source_subject_folder = '';

human_body = 'tibia_r';      % human body the cuff presses on (shank)
exo_body   = 'exo_shank_r';  % exo shank body in your .osim

% Points on the HUMAN body, in the human body frame [m] (one row per point).
% Placeholders: two points along the tibia (origin at the knee, y downward).
% Edit to where the real cuff is.
human_points = [0 -0.10 0;
                0 -0.25 0];

K = 2e4;   % stiffness [N/m]; start high, then sweep downwards
D = 10;    % damping [Ns/m]

% Initial guess: file created by make_IG_with_exo.m (default gait guess + exo
% hinge column). Set use_quasi_random = true to skip it.
use_quasi_random = false;
ig_file = 'IK_Guess_Full_GC_exo.mot';   % in the subject folder

% Smoke test: few IPOPT iterations, just to see that everything builds and runs.
% Set smoke_test = false for the real run.
smoke_test = true;
max_iter_smoke = 30;
%% -----------------------------------------------------------------------

addpath(fullfile(pathRepo,'DefaultSettings'))
addpath(pathRepo)
addpath(fullfile(pathRepo,'WearableDevices'))

subject_target  = fullfile(pathRepo,'Subjects',subject_name);
osim_path       = fullfile(subject_target,[subject_name '.osim']);
settings_target = fullfile(subject_target,['settings_' subject_name '.m']);

% optional copy of a subject that is not yet in PredSim\Subjects
if (~isfile(osim_path) || ~isfile(settings_target)) && ~isempty(source_subject_folder)
    if ~isfolder(source_subject_folder)
        error('Source subject folder not found: %s', source_subject_folder);
    end
    if ~isfolder(subject_target), mkdir(subject_target); end
    copyfile(fullfile(source_subject_folder,'*'), subject_target);
    disp(['Copied model files to ' subject_target])
end
if ~isfile(osim_path)
    error(['Model not found: %s\nRun add_exo_ankle_hinge.m first (or set ' ...
        'source_subject_folder).'], osim_path);
end
if ~isfile(settings_target)
    warning('settings file not found: %s', settings_target);
end
if ~isfile(fullfile(pathRepo,'WearableDevices','exoCuffSpringDamper.m'))
    error('exoCuffSpringDamper.m not found in %s', fullfile(pathRepo,'WearableDevices'));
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

% Guard: the exo body must be moved by a joint with at least one coordinate.
% If it is rigidly welded to the human, both ends of every spring move
% together, the cuff force is always zero and nothing would flag it.
n_coord_exo = 0;
for i = 1:model.getJointSet().getSize()
    j = model.getJointSet().get(i-1);
    if strcmp(char(j.getChildFrame().findBaseFrame().getName()), exo_body)
        n_coord_exo = n_coord_exo + j.numCoordinates();
    end
end
if n_coord_exo == 0
    error(['"%s" is rigidly attached (no coordinates in its joint). The cuff ' ...
        'would always give zero force. Run add_exo_ankle_hinge.m and use the ' ...
        'new subject.'], exo_body);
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
    disp('Dry run OK: exo shank has a free coordinate, Orthosis and CasADi function created.')
    return
end

%% Full simulation
S = initializeSettings(subject_name);
S.subject.name = subject_name;
S.misc.save_folder = fullfile(pathRepo,'exo_project','PredSimResults','cuff_test');
S.orthosis.settings{1} = c;

% initial guess (required by PredSim)
if use_quasi_random
    S.solver.IG_selection = 'quasi-random';
else
    ig_path = fullfile(subject_target, ig_file);
    if ~isfile(ig_path)
        error('Initial guess file not found: %s\nRun make_IG_with_exo.m first.', ig_path);
    end
    S.solver.IG_selection = ig_path;
    S.solver.IG_selection_gaitCyclePercent = 100;
end
if smoke_test
    S.solver.max_iter = max_iter_smoke;
end

[savename] = runPredSim(S, osim_path);
disp(savename)

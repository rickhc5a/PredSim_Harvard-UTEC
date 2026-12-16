%% add_exo_ankle_hinge.m - Builds the hinge model: the exo is attached to the leg only through the cuff.
% --------------------------------------------------------------------------
% add_exo_ankle_hinge   (v2)
%   Creates a NEW PredSim subject from a model whose exo is welded to the
%   human, and replaces weld_exo_shank_<side> by a 1-DOF hinge:
%
%       exo_foot_<side>  --[hinge: ankle_exo_angle_<side>]-->  exo_shank_<side>
%
%   - exo_foot stays welded to the calcaneus (unchanged).
%   - exo_shank is no longer attached to the tibia. The only thing that
%     links it to the human is whatever you add later (exoCuffSpringDamper).
%   - The hinge is placed at the human ankle centre, with its axis along
%     ground z (mediolateral) in the default pose.
%   - At coordinate = 0 the exo is exactly where it was before (checked).
%
%   Safe by design: the model is edited in memory and checked first. Only
%   if every check passes is the new subject folder created. The original
%   subject folder is never modified. The new folder gets the .osim, the
%   settings file (subject name replaced) and Geometry, but NOT the generated
%   F_*.dll/.casadi/.cpp files, so PredSim regenerates the external function.
%
%   The geometry logic was tested with the OpenSim Python API on a test model
%   (pose preserved to 1e-16, rotation about the hinge verified). This MATLAB
%   version was NOT run (no MATLAB available when written). Always save the
%   model with the OpenSim version you use in MATLAB (i.e. by running this
%   script), not with a model written by another OpenSim version.
% --------------------------------------------------------------------------
clear; close all; clc
import org.opensim.modeling.*;

%% USER SETTINGS ---------------------------------------------------------
pathSubjects = 'C:\PredSim\Subjects';
subject_in   = 'Falisse_et_al_2022_exo';        % model with welded exo
subject_out  = 'Falisse_et_al_2022_exo_hinge';  % new subject to create

sides   = {'r'};        % start with right only; use {'r','l'} for both
axis_G  = [0 0 1];      % hinge axis in ground, default pose (mediolateral)
q_range = [-0.6 0.6];   % hinge range [rad]
%% -----------------------------------------------------------------------

dir_in   = fullfile(pathSubjects, subject_in);
dir_out  = fullfile(pathSubjects, subject_out);
osim_in  = fullfile(dir_in,  [subject_in  '.osim']);
osim_out = fullfile(dir_out, [subject_out '.osim']);

if ~isfile(osim_in)
    error('Input model not found: %s', osim_in);
end
if isfolder(dir_out)
    error(['Output folder already exists: %s\nDelete it or change subject_out ' ...
        '(this script never overwrites).'], dir_out);
end

%% Edit the model in memory
model = Model(osim_in);

for k = 1:numel(sides)
    side       = sides{k};
    shank_name = ['exo_shank_' side];
    foot_name  = ['exo_foot_' side];
    weld_name  = ['weld_exo_shank_' side];
    hinge_name = ['hinge_exo_ankle_' side];
    coord_name = ['ankle_exo_angle_' side];

    % state of the current (welded) model
    state = model.initSystem();
    model.realizePosition(state);

    shankB = model.getBodySet().get(shank_name);
    footB  = model.getBodySet().get(foot_name);

    % the weld must exist (otherwise this model was already modified)
    names_joints = cell(1, model.getJointSet().getSize());
    for i = 1:numel(names_joints)
        names_joints{i} = char(model.getJointSet().get(i-1).getName());
    end
    if ~ismember(weld_name, names_joints)
        error('Joint "%s" not found in %s. Joints: %s', weld_name, osim_in, strjoin(names_joints, ', '));
    end

    % reference poses (default pose) before the change
    [R_sh0, p_sh0] = bodyPose(shankB, state);
    [R_ft0, p_ft0] = bodyPose(footB, state);

    % hinge centre = human ankle centre, in ground
    ank = model.getJointSet().get(['ankle_' side]);
    centre_G = vec2col(ank.getParentFrame().getPositionInGround(state));

    % frame whose z axis is the hinge axis (ground coordinates)
    zax = axis_G(:) / norm(axis_G);
    tmp = [1; 0; 0];
    if abs(zax(1)) > 0.9, tmp = [0; 1; 0]; end
    xax = tmp - zax*dot(tmp, zax);  xax = xax / norm(xax);
    yax = cross(zax, xax);
    R_Gh = [xax, yax, zax];

    % the same frame expressed in each body (location and XYZ body-fixed angles)
    [locP, oriP] = frameInBody(footB,  state, centre_G, R_Gh);
    [locC, oriC] = frameInBody(shankB, state, centre_G, R_Gh);

    % remove the weld, add the hinge
    wj = model.updJointSet().get(weld_name);
    model.updJointSet().remove(wj);

    hinge = PinJoint(hinge_name, footB, Vec3(locP(1),locP(2),locP(3)), ...
        Vec3(oriP(1),oriP(2),oriP(3)), shankB, Vec3(locC(1),locC(2),locC(3)), ...
        Vec3(oriC(1),oriC(2),oriC(3)));
    hinge.updCoordinate().setName(coord_name);
    hinge.updCoordinate().setRangeMin(q_range(1));
    hinge.updCoordinate().setRangeMax(q_range(2));
    model.addJoint(hinge);
    model.finalizeConnections();

    % ---- checks ----
    state = model.initSystem();
    model.realizePosition(state);
    shankB = model.getBodySet().get(shank_name);
    footB  = model.getBodySet().get(foot_name);
    [R_sh1, p_sh1] = bodyPose(shankB, state);
    [R_ft1, p_ft1] = bodyPose(footB, state);
    err_sh = max([abs(p_sh1-p_sh0); abs(R_sh1(:)-R_sh0(:))]);
    err_ft = max([abs(p_ft1-p_ft0); abs(R_ft1(:)-R_ft0(:))]);
    fprintf('[%s] default-pose error: shank %.2e, foot %.2e\n', side, err_sh, err_ft);
    if err_sh > 1e-8 || err_ft > 1e-8
        error('Default pose changed after adding the hinge. Nothing was saved.');
    end

    % rotate the hinge by q and compare with a rotation about the axis through the centre
    q = 0.3;
    coord = model.getCoordinateSet().get(coord_name);
    coord.setValue(state, q);
    model.realizePosition(state);
    [R_sh2, p_sh2] = bodyPose(model.getBodySet().get(shank_name), state);
    K = [0 -zax(3) zax(2); zax(3) 0 -zax(1); -zax(2) zax(1) 0];
    Rrot = eye(3) + sin(q)*K + (1-cos(q))*(K*K);
    exp_R = Rrot * R_sh0;
    exp_p = centre_G + Rrot*(p_sh0 - centre_G);
    ok_pos = max([abs(p_sh2-exp_p); abs(R_sh2(:)-exp_R(:))]) < 1e-9;
    fprintf('[%s] +q rotates the shank about the ankle centre / hinge axis: %d\n', side, ok_pos);
    if ~ok_pos
        error(['Rotation does not match the expected axis through the ankle centre. ' ...
            'Nothing was saved. Check axis_G and the model.']);
    end
    coord.setValue(state, 0);
end

model.finalizeConnections();

%% Everything passed: create the new subject folder
mkdir(dir_out);
if isfolder(fullfile(dir_in,'Geometry'))
    copyfile(fullfile(dir_in,'Geometry'), fullfile(dir_out,'Geometry'));
end
f_set_in = fullfile(dir_in,['settings_' subject_in '.m']);
if isfile(f_set_in)
    % byte-safe copy: replace the subject name without touching other bytes
    fid = fopen(f_set_in,'r');  b = fread(fid, inf, '*uint8')';  fclose(fid);
    txt = strrep(char(b), subject_in, subject_out);
    fid = fopen(fullfile(dir_out,['settings_' subject_out '.m']),'w');
    fwrite(fid, uint8(txt));  fclose(fid);
else
    warning('No settings file found in %s. Create settings_%s.m by hand.', dir_in, subject_out);
end
model.print(osim_out);

fprintf('\nSaved: %s\n', osim_out);
fprintf('New coordinate(s):');
fprintf(' ankle_exo_angle_%s', sides{:});
fprintf('\nNext: set subject_name = ''%s'' and source_subject_folder = '''' in run_exo_cuff_test.m\n', subject_out);

%% ------------------------------ helpers ---------------------------------
function [R, p] = bodyPose(body, state)
    T = body.getTransformInGround(state);
    R = zeros(3);
    for i = 1:3
        for j = 1:3
            R(i,j) = T.R().get(i-1, j-1);
        end
    end
    p = vec2col(T.p());
end

function v = vec2col(V)
    v = [V.get(0); V.get(1); V.get(2)];
end

function [loc, ori] = frameInBody(body, state, centre_G, R_Gh)
    % location and body-fixed XYZ angles of the hinge frame, in `body`
    [R_GB, p_GB] = bodyPose(body, state);
    loc = R_GB' * (centre_G - p_GB);
    R_Bh = R_GB' * R_Gh;
    % body-fixed XYZ: R = Rx(a)*Ry(b)*Rz(c)
    b = asin(max(-1, min(1, R_Bh(1,3))));
    a = atan2(-R_Bh(2,3), R_Bh(3,3));
    c = atan2(-R_Bh(1,2), R_Bh(1,1));
    ori = [a; b; c];
end

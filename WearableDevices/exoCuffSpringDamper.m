    function [cuff] = exoCuffSpringDamper(init, settings_orthosis)
% --------------------------------------------------------------------------
% exoCuffSpringDamper
%   PROTOTYPE (not run, no MATLAB available when written).
%   Compliant interface between a human body and an exoskeleton body,
%   modelled as N point-to-point spring-dampers with zero rest length.
%   Each pair of points (one on the human body, one on the exo body)
%   gets a force
%       F_on_exo = K*(p_human - p_exo) + D*(v_human - v_exo)
%   and the opposite force acts on the human body. Two or three pairs
%   per cuff give effective normal/tangential and rotational stiffness
%   without needing relative orientations.
%
%   Requirements
%   - The exo body (with its own coordinates) must exist in the .osim.
%     Not yet checked whether PredSim preprocessing accepts such bodies.
%   - Choose the point pairs so that p_human == p_exo in the reference
%     pose (zero rest length). Otherwise there is a constant offset force.
%   - Velocity points depend on Orthosis/getPointVelocities, which
%     returns PointPositions in the checked version (line 188). Fix that
%     first or damping will not work.
%
% INPUT:
%   - init - struct passed by PredSim (Nmesh, osimPath)
%   - settings_orthosis - struct with fields:
%       - function_name = 'exoCuffSpringDamper'
%       - tag           unique char, valid MATLAB name (e.g. 'thighR')
%       - human_body    name of the human body (e.g. 'femur_r')
%       - exo_body      name of the exo body in the .osim
%       - human_points  Nx3, point locations in the human body frame [m]
%       - exo_points    Nx3, point locations in the exo body frame [m]
%       - K             stiffness [N/m], scalar or Nx1
%       - D             damping [Ns/m], scalar or Nx1
%
% EXAMPLE (in main.m / example script):
%   c.function_name = 'exoCuffSpringDamper';
%   c.tag = 'thighR';
%   c.human_body = 'femur_r';
%   c.exo_body = 'thigh_exo_r';
%   c.human_points = [0 -0.15 0.05; 0 -0.25 0.05];
%   c.exo_points   = [0 -0.05 0.05; 0 -0.15 0.05];   % same place in reference pose
%   c.K = 2e4; c.D = 10;
%   S.orthosis.settings{end+1} = c;
%
% Suggested checks:
%   1) Very high K: results should approach the rigidly attached exo.
%   2) Sweep K over several orders of magnitude and compare metabolic cost.
% --------------------------------------------------------------------------

tag = settings_orthosis.tag;
bodyH = settings_orthosis.human_body;
bodyE = settings_orthosis.exo_body;
locH = settings_orthosis.human_points;
locE = settings_orthosis.exo_points;

nP = size(locH,1);
if size(locE,1) ~= nP || size(locH,2) ~= 3 || size(locE,2) ~= 3
    error('human_points and exo_points must both be Nx3.');
end

K = settings_orthosis.K(:);
D = settings_orthosis.D(:);
if isscalar(K), K = repmat(K,nP,1); end
if isscalar(D), D = repmat(D,nP,1); end

% time-independent orthosis (Nmesh is forced to 1)
cuff = Orthosis(['cuff_' tag], init);

for i = 1:nP
    id = sprintf('%s_%d', tag, i);

    % positions and velocities (w.r.t. ground) of the two points
    pH = cuff.var_point(['pH_' id], bodyH, locH(i,:), 'pos');
    pE = cuff.var_point(['pE_' id], bodyE, locE(i,:), 'pos');
    vH = cuff.var_point(['vH_' id], bodyH, locH(i,:), 'vel');
    vE = cuff.var_point(['vE_' id], bodyE, locE(i,:), 'vel');

    % force on the exo body (ground frame): pulls exo towards human point
    F_exo = K(i)*(pH - pE) + D(i)*(vH - vE);

    % equal and opposite forces, applied at the point locations
    cuff.addBodyForce( F_exo, ['F_exo_' id], bodyE, locE(i,:), 'ground');
    cuff.addBodyForce(-F_exo, ['F_hum_' id], bodyH, locH(i,:), 'ground');

    % interaction force magnitude per pair for post-processing
    cuff.addVarToPostProcessing(F_exo, ['F_interaction_' id]);
end

end

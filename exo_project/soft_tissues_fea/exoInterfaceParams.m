function p = exoInterfaceParams(varargin)
% exoInterfaceParams
%   Parameters of the human-exo soft-tissue interface (viscoelastic
%   Timoshenko beam, corotational, sagittal plane). Everything is in SI
%   units and expressed in the FOOT frame (calcn x-y plane), origin at the
%   anatomical ankle centre O_h.
%
%   p = exoInterfaceParams()                     -> defaults (guide values)
%   p = exoInterfaceParams('dx',0.02,'dy',0.01)  -> name/value overrides
%   p = exoInterfaceParams(S)                    -> struct with overrides
%
% Geometry (see the free-body diagram):
%   O_h = [0;0]         anatomical ankle
%   O_e = [dx;dy]       exo joint (misalignment)
%   A   = R(th_h)*rh    cuff point on the human shank (beam node A)
%   B   = O_e + R(th_e)*re   cuff point on the exo shank (beam node B)
%   P                   exo footplate -> foot attachment (rigid/weld)
%
% If re is left empty, the exo cuff is placed on the skin at donning:
%   B0 = A0 + L0*[1;0]  (tissue thickness L0, normal to the shank)
% so changing dx, dy changes the lever geometry, not the tissue thickness.

% ---------- defaults ----------
p.E      = 100e3;   % effective Young's modulus [Pa]   (illustrative)
p.G      = 35e3;    % effective shear modulus [Pa]     (illustrative)
p.H      = 0.060;   % cuff contact height [m]
p.W      = 0.080;   % cuff width (out of plane) [m]
p.L0     = 0.030;   % tissue thickness [m]
p.kappa  = 5/6;     % shear correction factor
p.beta   = 0.05;    % Kelvin-Voigt retardation time [s]  (C = beta*K)

p.rh     = [0; 0.20];      % human cuff point in shank frame [m]
p.re     = [];             % exo cuff point in exo-shank frame [m] (auto)
p.dx     = 0;              % exo joint offset, anterior [m]
p.dy     = 0;              % exo joint offset, superior [m]
p.P      = [0.04; -0.05];  % footplate attachment point in foot frame [m]

p.th_h0  = 0;      % human shank angle in the stress-free posture [rad]
p.th_e0  = 0;      % exo shank angle in the stress-free posture [rad]
p.ref_aligned = false; % true: stress-free geometry taken with dx=dy=0 (fitting preload)

% solver (unrolled, CasADi friendly)
p.n_ramp   = 3;     % torque continuation substeps
p.n_newton = 3;     % Newton steps per substep
p.max_step = 0.1;   % max Newton step [rad]

% ---------- overrides ----------
if nargin == 1 && isstruct(varargin{1})
    s = varargin{1}; fn = fieldnames(s);
    for i = 1:numel(fn), p.(fn{i}) = s.(fn{i}); end
else
    for i = 1:2:numel(varargin), p.(varargin{i}) = varargin{i+1}; end
end
p.rh = p.rh(:); p.P = p.P(:);

% ---------- section and Timoshenko coefficients ----------
A   = p.W*p.H;
I   = p.W*p.H^3/12;
psi = 12*p.E*I/(p.kappa*p.G*A*p.L0^2);
p.k1  = p.E*A/p.L0;
p.k2  = 12*p.E*I/((1+psi)*p.L0^3);
p.k4  = (4+psi)*p.E*I/((1+psi)*p.L0);
p.k5  = (2-psi)*p.E*I/((1+psi)*p.L0);
p.psi = psi;
p.Kb  = [p.k1 0 0; 0 p.k4 p.k5; 0 p.k5 p.k4];
p.Cb  = p.beta*p.Kb;

% ---------- exo cuff point (auto: on the skin at donning) ----------
Oe = [p.dx; p.dy];
if isempty(p.re)
    A0 = rot2(p.th_h0)*p.rh;
    B0 = A0 + rot2(p.th_h0)*[p.L0; 0];
    p.re = rot2(-p.th_e0)*(B0 - Oe);
end
p.re = p.re(:);

% ---------- stress-free reference ----------
if p.ref_aligned, Oref = [0; 0]; else, Oref = Oe; end
l0 = Oref + rot2(p.th_e0)*p.re - rot2(p.th_h0)*p.rh;
p.Lref   = norm(l0);
p.alpha0 = atan2(l0(2), l0(1));
end

function R = rot2(th)
R = [cos(th) -sin(th); sin(th) cos(th)];
end

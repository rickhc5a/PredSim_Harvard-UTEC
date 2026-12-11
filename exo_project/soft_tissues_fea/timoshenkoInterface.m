function o = timoshenkoInterface(th_h, th_e, thd_h, thd_e, p)
% timoshenkoInterface
%   Corotational viscoelastic Timoshenko beam between the human shank
%   (node A) and the exo shank (node B). Foot frame, sagittal plane,
%   angles CCW (+z) from vertical, origin at the anatomical ankle.
%   Works with doubles and with CasADi SX/MX.
%
% INPUT
%   th_h, th_e   human / exo shank angles [rad]
%   thd_h, thd_e angular velocities [rad/s] (0 -> purely elastic)
%   p            struct from exoInterfaceParams
%
% OUTPUT (struct o)
%   z, zdot, g=[N;mA;mB], Jz          beam deformation and resultants
%   FA, MA   load of the tissue ON the human shank (at A)
%   FB, MB   load of the tissue ON the exo shank  (at B)
%   tau_h    moment on the human shank about O_h   (= A x FA + MA)
%   tau_e    moment on the exo shank about O_e     (= b x FB + MB)
%   F_foot, M_foot  load of the exo footplate ON the foot at P (weld)
%   Fn, Fs   cuff normal / shear force on the exo (cuff coordinates)
%   U, Pdiss stored energy and dissipated power in the tissue
%
% Static equilibrium of the (massless) exo shank: tau_m + tau_e = 0

S  = [0 -1; 1 0];
Oe = [p.dx; p.dy];

% attachment points
a = rot2(th_h)*p.rh;
b = rot2(th_e)*p.re;
A = a;
B = Oe + b;

% beam chord
l     = B - A;
L     = sqrt(l(1)^2 + l(2)^2);
alpha = atan2(l(2), l(1));
n = l/L;
t = S*n;

% basic deformations (rigid-body motion removed)
z = [L - p.Lref;
     (th_h - p.th_h0) - (alpha - p.alpha0);
     (th_e - p.th_e0) - (alpha - p.alpha0)];

% analytical Jacobian dz/dq, q = [th_h; th_e]
D  = [-S*a, S*b];
jL = n.'*D;
ja = t.'*D/L;
Jz = [jL; [1 0] - ja; [0 1] - ja];

zdot = Jz*[thd_h; thd_e];

% Kelvin-Voigt resultants
g  = p.Kb*z + p.Cb*zdot;
N  = g(1); mA = g(2); mB = g(3);

% forces and moments on the rigid bodies
FB = -N*n + (mA + mB)/L*t;
FA = -FB;
MA = -mA;
MB = -mB;

% moments about the joint centres
tau_h = cross2(A, FA) + MA;
tau_e = cross2(b, FB) + MB;

% exo footplate welded to the foot at P: whole-exo equilibrium
F_foot = FB;
M_foot = cross2(B - p.P, FB) + MB;

% cuff coordinates (exo shank)
ne = rot2(th_e)*[1; 0];
te = rot2(th_e)*[0; 1];
Fn = ne.'*FB;
Fs = te.'*FB;

o.A = A; o.B = B; o.Oe = Oe; o.L = L; o.alpha = alpha; o.n = n; o.t = t;
o.z = z; o.zdot = zdot; o.Jz = Jz; o.g = g;
o.FA = FA; o.MA = MA; o.FB = FB; o.MB = MB;
o.tau_h = tau_h; o.tau_e = tau_e;
o.F_foot = F_foot; o.M_foot = M_foot;
o.Fn = Fn; o.Fs = Fs;
o.U = 0.5*z.'*p.Kb*z;
o.Pdiss = zdot.'*p.Cb*zdot;
end

function R = rot2(th)
R = [cos(th) -sin(th); sin(th) cos(th)];
end

function c = cross2(r, F)
c = r(1)*F(2) - r(2)*F(1);
end

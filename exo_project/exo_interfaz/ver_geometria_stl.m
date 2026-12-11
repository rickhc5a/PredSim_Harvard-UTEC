%% VER_GEOMETRIA_STL  (solo MATLAB) Ubica la bisagra y el cuff del exo en el frame de la tibia.
% Carga exo_tobillo.stl (exo_shank_r) y exo_ankle.stl (exo_foot_r), los lleva al frame de tibia_r
% con las transformaciones de los WeldJoint del .osim, y te deja hacer clic en:
%   1) el centro de la bisagra del exo  -> P.d
%   2) el punto medio del cuff/strap    -> P.c
% Vista sagital (x anterior, y proximal). Copia los valores impresos a params_interfaz.m.

carpeta = '.';   % <- carpeta donde estan las STL (Geometry del modelo)
A = [0 -0.41569 0];                                  % centro del tobillo en tibia_r
Rf = diag([-1 1 -1]);                                % orientation (-pi, 0, -pi) xyz del offset

TR1 = stlread(fullfile(carpeta, 'exo_tobillo.stl'));  % exo_shank_r
TR2 = stlread(fullfile(carpeta, 'exo_ankle.stl'));    % exo_foot_r
p1 = (Rf * (0.001*TR1.Points)')' + [0.045 -0.375 0.117];
% exo_foot_r esta soldado al calcn; en postura neutra su origen cae en tibia_r = [0.0454 -0.3740 0.1172]
p2 = (Rf * (0.001*TR2.Points)')' + [0.0454 -0.3740 0.1172];

figure; hold on; axis equal; grid on;
trisurf(TR1.ConnectivityList, p1(:,1)-A(1), p1(:,2)-A(2), p1(:,3)-A(3), 'FaceColor', [1 .5 0], 'EdgeColor', 'none', 'FaceAlpha', .5);
trisurf(TR2.ConnectivityList, p2(:,1)-A(1), p2(:,2)-A(2), p2(:,3)-A(3), 'FaceColor', [.3 .3 1], 'EdgeColor', 'none', 'FaceAlpha', .5);
plot3(0, 0, 0, 'ks', 'MarkerSize', 12, 'MarkerFaceColor', 'k');
plot3([0 0], [0 0.45], [0 0], 'k-', 'LineWidth', 2);   % eje del shank
view(0, 90); camlight; lighting gouraud;
xlabel('x anterior [m]'); ylabel('y proximal [m]'); zlabel('z lateral [m]');
title('Haz clic: (1) bisagra del exo, (2) centro del cuff');

[x, y] = ginput(2);
fprintf('P.d = [%.4f; %.4f];   %% bisagra respecto al tobillo (dx, dz)\n', x(1), y(1));
fprintf('P.c = [%.4f; %.4f];   %% cuff respecto al tobillo (cx, Lc)\n', x(2), y(2));
fprintf('Rango lateral (z) del exo_shank: [%.3f, %.3f] m respecto al tobillo\n', min(p1(:,3)), max(p1(:,3)));

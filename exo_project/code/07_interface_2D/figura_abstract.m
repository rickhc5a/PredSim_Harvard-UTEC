%% figura_abstract.m - Abstract figure 1 (sketch + shear force with zero torque).
% (A) esquema de la interfaz en el frame de la tibia; (B) fuerza shear parasita con torque = 0.
% Usa las mismas variables que main_casos: fuente / opciones_carga.
if ~exist('fuente', 'var'), fuente = 'demo'; end
if ~exist('opciones_carga', 'var'), opciones_carga = {}; end
if ~exist('fig_dir', 'var'), fig_dir = 'C:\PredSim\exo_project\results_by_week\week_10_interface_2D\figuras_modelo_2D'; end
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end
P0 = params_interfaz();
D  = cargar_trayectorias(fuente, opciones_carga{:});
s  = linspace(0, 100, numel(D.t))';

fig = figure('Position', [50 50 1200 400], 'Color', 'w');

% ---- (A) esquema
axes('Position', [0.0 0.02 0.40 0.90]); hold on; axis equal; axis off;
PA = P0; PA.d = [0.03; 0.03];                         % offset exagerado solo para ilustrar
SA = interfaz_exo_2d(D.t, D.theta, D.tau, PA);
[~, i] = max(D.tau);
th = SA.theta(i); R = @(a) [cos(a) -sin(a); sin(a) cos(a)];
c = PA.c(:); O = SA.O(i,:)'; Ce = SA.Ce(i,:)';
plot([0 0], [-0.01 0.36], 'Color', [0.65 0.65 0.65], 'LineWidth', 10);          % tibia
pie = R(th) * [-0.05 0.16; -0.05 -0.05];
patch([0 pie(1,1) pie(1,2)], [0 pie(2,1) pie(2,2)], [0.85 0.85 0.85], 'EdgeColor', [0.5 0.5 0.5]);
plot([O(1) Ce(1)], [O(2) Ce(2)], 'Color', [0.95 0.45 0], 'LineWidth', 5);          % exo shank
plot(0, 0, 'ks', 'MarkerSize', 9, 'MarkerFaceColor', 'k');
plot(O(1), O(2), 'o', 'MarkerSize', 10, 'MarkerFaceColor', [0.95 0.45 0], 'MarkerEdgeColor', 'k');
plot([0 O(1)], [0 0], 'k:'); plot([O(1) O(1)], [0 O(2)], 'k:');
plot([-0.012 0.012], [c(2) c(2)], 'k-', 'LineWidth', 6);                          % cuff
plot([c(1) c(1)-0.09], [c(2) c(2)], 'b-', 'LineWidth', 2.5); plot(c(1)-0.09, c(2), 'b<', 'MarkerFaceColor', 'b');
plot([c(1) c(1)], [c(2) c(2)+0.07], 'r-', 'LineWidth', 2.5); plot(c(1), c(2)+0.07, 'r^', 'MarkerFaceColor', 'r');
text(-0.04, 0.0, 'A', 'FontSize', 12, 'FontWeight', 'bold');
text(O(1)+0.012, O(2)+0.005, 'O (exo hinge)', 'FontSize', 12);
text(O(1)/2-0.008, 0.014, 'd_x', 'FontSize', 12);  text(O(1)+0.005, O(2)/2, 'd_z', 'FontSize', 12);
text(-0.105, c(2)+0.018, 'F_n', 'FontSize', 13, 'Color', 'b');
text(0.008, c(2)+0.07, 'F_t', 'FontSize', 13, 'Color', 'r');
text(0.02, c(2)-0.005, 'cuff: k, b', 'FontSize', 12);
text(0.015, 0.20, '\tau', 'FontSize', 14, 'Color', [0.95 0.45 0]);
xlim([-0.13 0.2]); ylim([-0.07 0.4]);
text(-0.12, 0.39, 'A   Interface model (shank frame)', 'FontSize', 13, 'FontWeight', 'bold');

% ---- (B) shear parasita con torque cero
axes('Position', [0.47 0.16 0.51 0.74]); hold on; grid on;
casos = {[0;0], [0.01;0], [0.02;0], [0;0.02]};
etq   = {'aligned', 'd_x = 1 cm', 'd_x = 2 cm', 'd_z = 2 cm'};
col = [0 0 0; 0.2 0.45 0.85; 0.1 0.2 0.55; 0.85 0.35 0.1];
estilo = {'-', '-', '-', '--'};
for k = 1:numel(casos)
    PB = P0; PB.d = casos{k};
    SB = interfaz_exo_2d(D.t, D.theta, zeros(size(D.tau)), PB);
    plot(s, SB.F_shear, estilo{k}, 'Color', col(k,:), 'LineWidth', 2);
end
xlabel('Gait cycle (%)', 'FontSize', 12); ylabel('Shear force on shank (N)', 'FontSize', 12);
legend(etq, 'Location', 'southwest', 'FontSize', 11);
title('B   Parasitic shear with zero motor torque', 'FontSize', 13);
set(gca, 'FontSize', 11);

print(fig, fullfile(fig_dir, 'Fig1_abstract.png'), '-dpng', '-r300');

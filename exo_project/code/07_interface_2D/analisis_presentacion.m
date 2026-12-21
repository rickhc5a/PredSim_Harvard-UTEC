%% analisis_presentacion.m - Stiffness x misalignment maps and smoothness check.
% Genera en fig_dir: G_mapas_k_desalineacion.png, H_suavidad.png
if ~exist('fuente', 'var'), fuente = 'demo'; end
if ~exist('opciones_carga', 'var'), opciones_carga = {}; end
if ~exist('fig_dir', 'var'), fig_dir = 'C:\PredSim\exo_project\results_by_week\week_10_interface_2D\figuras_modelo_2D'; end
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end
P0 = params_interfaz();
D  = cargar_trayectorias(fuente, opciones_carga{:});
s  = linspace(0, 100, numel(D.t))';
z0 = zeros(size(D.tau));

%% 1) Mapas: rigidez x desalineacion
if exist(fullfile(fig_dir,'mapas.mat'),'file') && exist('reusar_mapas','var') && reusar_mapas
    load(fullfile(fig_dir,'mapas.mat'));
else
ks  = 2.^(-2:0.5:2);                 % escala de k (0.25x ... 4x)
ds  = (-3:0.75:3) / 100;             % desalineacion [m]
Ft_dx = zeros(numel(ds), numel(ks)); Ft_dz = Ft_dx; Err_dx = Ft_dx; Fn_dx = Ft_dx;
for a = 1:numel(ks)
    for b = 1:numel(ds)
        P = P0; P.kn = ks(a)*P0.kn; P.kt = ks(a)*P0.kt; P.kphi = ks(a)*P0.kphi;
        P.d = [ds(b); 0];
        S0 = interfaz_exo_2d(D.t, D.theta, z0, P);     Ft_dx(b,a) = max(abs(S0.F_shear));
        S1 = interfaz_exo_2d(D.t, D.theta, D.tau, P);  Err_dx(b,a) = max(abs(D.tau - S1.M_ef));
        Fn_dx(b,a) = max(abs(S1.F_normal));
        P.d = [0; ds(b)];
        S0 = interfaz_exo_2d(D.t, D.theta, z0, P);     Ft_dz(b,a) = max(abs(S0.F_shear));
    end
end
save(fullfile(fig_dir, 'mapas.mat'), 'ks', 'ds', 'Ft_dx', 'Ft_dz', 'Err_dx', 'Fn_dx');
end

figure('Position', [50 50 1500 430], 'Color', 'w');
lk = log2(ks); dcm = 100*ds;
M = {Ft_dx, Ft_dz, Err_dx};
tt = {'Shear pico con \tau = 0  (desalineacion d_x)', 'Shear pico con \tau = 0  (desalineacion d_z)', 'Error max |\tau - M_{ef}| con asistencia (d_x)'};
cb = {'N', 'N', 'N*m'};
cmax = [max([Ft_dx(:); Ft_dz(:)]) max([Ft_dx(:); Ft_dz(:)]) max(Err_dx(:))];
for j = 1:3
    subplot(1, 3, j);
    imagesc(lk, dcm, M{j}); set(gca, 'YDir', 'normal'); caxis([0 cmax(j)]);
    colormap(gca, flipud(hot(64))); h = colorbar; ylabel(h, cb{j});
    set(gca, 'XTick', -2:2, 'XTickLabel', {'0.25x', '0.5x', '1x', '2x', '4x'}, 'FontSize', 11);
    xlabel('Rigidez de la interfaz (k / k_{nominal})', 'FontSize', 11);
    if j < 3 && j == 2, ylabel('d_z [cm]', 'FontSize', 11); else, ylabel('d_x [cm]', 'FontSize', 11); end
    title(tt{j}, 'FontSize', 12);
end
print(gcf, fullfile(fig_dir, 'G_mapas_k_desalineacion.png'), '-dpng', '-r150');

%% 2) Suavidad
% (a) torque prescrito: inicio/fin del torque, M_ef y su derivada (alineado y d_x = 2 cm)
figure('Position', [50 50 1500 430], 'Color', 'w');
PA = P0; PA.d = [0; 0];      SA = interfaz_exo_2d(D.t, D.theta, D.tau, PA);
PB = P0; PB.d = [0.02; 0];   SB = interfaz_exo_2d(D.t, D.theta, D.tau, PB);
dt = D.t(2) - D.t(1);
subplot(1, 3, 1); hold on; grid on;
plot(s, D.tau, 'k--', 'LineWidth', 1.5); plot(s, SA.M_ef, 'LineWidth', 2); plot(s, SB.M_ef, 'LineWidth', 2);
xlabel('% ciclo'); ylabel('N*m'); title('Encendido/apagado del torque', 'FontSize', 12);
legend('\tau motor', 'M_{ef} alineado', 'M_{ef} d_x = 2 cm', 'Location', 'northwest');
subplot(1, 3, 2); hold on; grid on;
plot(s, gradient(SA.M_ef, dt), 'LineWidth', 2); plot(s, gradient(SB.M_ef, dt), 'LineWidth', 2);
xlabel('% ciclo'); ylabel('dM_{ef}/dt [N*m/s]'); title('Derivada continua (sin saltos)', 'FontSize', 12);
legend('alineado', 'd_x = 2 cm', 'Location', 'southwest');
% (b) exo pasivo: enganche con max(.,0) vs softplus
subplot(1, 3, 3); hold on; grid on;
x = linspace(-0.08, 0.08, 400); kx = P0.k_exo; e = deg2rad(1);
t_max = kx * max(x, 0);  t_sp = kx * (max(x, 0) + e*log1p(exp(-abs(x)/e)));
plot(rad2deg(x), t_max, 'k--', 'LineWidth', 1.5); plot(rad2deg(x), t_sp, 'LineWidth', 2);
sl_max = kx * (x > 0);  sl_sp = kx ./ (1 + exp(-x/e));      % pendientes d(tau)/d(theta)
plot(rad2deg(x), 0.05*sl_max, 'k:', 'LineWidth', 1.5); plot(rad2deg(x), 0.05*sl_sp, 'LineWidth', 1.5);
ylabel('\tau [N*m]  /  pendiente x 0.05 rad'); xlabel('angulo del exo respecto al enganche [deg]');
title('Exo pasivo: enganche suave (softplus)', 'FontSize', 12);
legend('\tau con max(\cdot,0)', '\tau softplus (\epsilon = 1 deg)', 'pendiente max: salto', 'pendiente softplus: continua', 'Location', 'northwest');
print(gcf, fullfile(fig_dir, 'H_suavidad.png'), '-dpng', '-r150');

fprintf('Mapas: shear pico tau=0 con dx=1.5cm, k nominal = %.1f N | con dz=1.5cm = %.1f N\n', ...
        interp2(lk, dcm, Ft_dx, 0, 1.5), interp2(lk, dcm, Ft_dz, 0, 1.5));
fprintf('Rango error |tau-Mef|: %.1f - %.1f N*m\n', min(Err_dx(:)), max(Err_dx(:)));

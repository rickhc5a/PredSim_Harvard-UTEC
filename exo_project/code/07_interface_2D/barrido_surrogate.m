%% barrido_surrogate.m - Sweeps the model and fits a degree-4 polynomial surrogate.
% Entradas barridas: theta (angulo tobillo), tau (torque motor), escala de k, dx, dz
% Salidas:          M_ef, F_n, F_t
% Ajuste:           polinomio de grado 4 en variables normalizadas (minimos cuadrados)
% Validacion:       puntos aleatorios que NO estan en la grilla
% (Version cuasiestatica, sin amortiguamiento. Con b > 0 habria que agregar theta_dot como entrada.)

clc; close all;
if ~exist('fig_dir', 'var'), fig_dir = 'C:\PredSim\exo_project\results_by_week\week_10_interface_2D\figuras_modelo_2D'; end
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end
P0 = params_interfaz();

rng_ = struct('theta', deg2rad([-25 20]), 'tau', [0 40], 'lk', log2([0.25 4]), ...
              'dx', [-0.03 0.05], 'dz', [-0.03 0.05]);
nombres = fieldnames(rng_);
grid_n  = [13 7 5 5 5];

% ---- grilla
ejes = cell(1, 5);
for j = 1:5, ejes{j} = linspace(rng_.(nombres{j})(1), rng_.(nombres{j})(2), grid_n(j)); end
[G1, G2, G3, G4, G5] = ndgrid(ejes{:});
X = [G1(:) G2(:) G3(:) G4(:) G5(:)];
Y = evaluar_grilla(X, P0);
fprintf('Grilla: %d puntos evaluados\n', size(X,1));

% ---- ajuste polinomial grado 3
[Z, mu, sg] = normalizar(X);
E = exponentes(5, 4);
A = monomios(Z, E);
coef = A \ Y;
fprintf('Polinomio: %d terminos por salida\n', size(E,1));

% ---- validacion en puntos aleatorios
Nv = 1500;
lo = cellfun(@(f) rng_.(f)(1), nombres)'; hi = cellfun(@(f) rng_.(f)(2), nombres)';
Xv = lo + rand(Nv, 5) .* (hi - lo);
Yv = evaluar_grilla(Xv, P0);
Yp = monomios((Xv - mu) ./ sg, E) * coef;
salidas = {'M_ef [N*m]', 'F_n [N]', 'F_t [N]'};
fprintf('\n%-12s %10s %12s %12s\n', 'salida', 'R2', 'RMSE', 'err max');
for j = 1:3
    r2 = 1 - sum((Yv(:,j) - Yp(:,j)).^2) / sum((Yv(:,j) - mean(Yv(:,j))).^2);
    fprintf('%-12s %10.4f %12.3f %12.3f\n', salidas{j}, r2, sqrt(mean((Yv(:,j) - Yp(:,j)).^2)), max(abs(Yv(:,j) - Yp(:,j))));
end

figure('Position', [50 50 1200 380]);
for j = 1:3
    subplot(1,3,j); plot(Yv(:,j), Yp(:,j), '.', 'MarkerSize', 6); hold on;
    lim = [min(Yv(:,j)) max(Yv(:,j))]; plot(lim, lim, 'k--'); grid on; axis equal; axis tight;
    xlabel(['modelo completo: ' salidas{j}]); ylabel('surrogate');
    title(['Validacion surrogate: ' salidas{j}]);
end
print(gcf, fullfile(fig_dir, 'F_surrogate_validacion.png'), '-dpng', '-r150');

surrogate = struct('coef', coef, 'exponentes', E, 'mu', mu, 'sg', sg, ...
                   'entradas', {nombres}, 'salidas', {salidas}, 'rangos', rng_);
save(fullfile(fig_dir, 'surrogate_interfaz.mat'), 'surrogate');
fprintf('\nGuardado en fig_dir/surrogate_interfaz.mat (usar con evaluar_surrogate.m)\n');


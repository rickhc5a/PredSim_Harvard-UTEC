%% main_casos.m - Runs cases A-E and saves figures and a summary.
% Uso:
%   fuente = 'demo';                                 % o 'resultado_predsim.mat' / 'mis_datos.csv'
%   main_casos
% Genera figuras y resumen.csv en fig_dir (por defecto results_by_week\week_10_interface_2D\figuras_modelo_2D)

if ~exist('fuente', 'var'), fuente = 'demo'; end
if ~exist('opciones_carga', 'var'), opciones_carga = {}; end
close all; clc;
if ~exist('fig_dir', 'var'), fig_dir = 'C:\PredSim\exo_project\results_by_week\week_10_interface_2D\figuras_modelo_2D'; end
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end

P0 = params_interfaz();
D  = cargar_trayectorias(fuente, opciones_carga{:});
s  = linspace(0, 100, numel(D.t))';              % % del ciclo
fprintf('Datos: %s\n', D.origen);
fprintf('Bisagra estimada d = [%.1f, %.1f] cm, cuff Lc = %.1f cm\n', 100*P0.d, 100*P0.c(2));

col = lines(6);
res = {};   % filas del resumen

%% Caso A — Validacion: alineado (d = 0) y rigido -> debe recuperar el torque ideal
PA = P0; PA.d = [0;0]; PA.kn = 100*P0.kn; PA.kt = 100*P0.kt;
SA = interfaz_exo_2d(D.t, D.theta, D.tau, PA);
PA2 = P0; PA2.d = [0;0];                             % alineado con rigidez nominal
SA2 = interfaz_exo_2d(D.t, D.theta, D.tau, PA2);
err = max(abs(SA.M_ef - D.tau));
fprintf('\n[A] Validacion alineado+rigido: error max |M_ef - tau| = %.2e N*m\n', err);
fprintf('[A] Alineado+rigidez nominal:   error max |M_ef - tau| = %.2e N*m\n', max(abs(SA2.M_ef - D.tau)));
res(end+1,:) = fila('A alineado rigido', SA);
res(end+1,:) = fila('A alineado k nominal', SA2);

%% Caso B — Torque cero con desalineacion: fuerzas parasitas
desal = {[0;0], [0.01;0], [0;0.01], [0.02;0.02], P0.d};
etiq  = {'d = 0', 'dx = 1 cm', 'dz = 1 cm', 'dx = dz = 2 cm', 'd estimado (CAD)'};
SB = cell(size(desal));
for k = 1:numel(desal)
    PB = P0; PB.d = desal{k};
    SB{k} = interfaz_exo_2d(D.t, D.theta, zeros(size(D.tau)), PB);
    res(end+1,:) = fila(['B tau=0 ' etiq{k}], SB{k});
end

figure('Position', [50 50 1100 420]);
subplot(1,2,1); hold on;
for k = 1:numel(desal), plot(s, SB{k}.F_normal, 'Color', col(k,:), 'LineWidth', 1.5); end
xlabel('% ciclo de marcha'); ylabel('F normal sobre la tibia [N]'); grid on;
title('Torque del exo = 0: fuerza NORMAL parasita'); legend(etiq, 'Location', 'best');
subplot(1,2,2); hold on;
for k = 1:numel(desal), plot(s, SB{k}.F_shear, 'Color', col(k,:), 'LineWidth', 1.5); end
xlabel('% ciclo de marcha'); ylabel('F shear sobre la tibia [N]'); grid on;
title('Torque del exo = 0: fuerza SHEAR parasita (migracion)');
print(gcf, fullfile(fig_dir, 'B_torque_cero_parasitas.png'), '-dpng', '-r150');

%% Caso C — Torque ideal prescrito, alineado vs desalineado: torque efectivo y fuerzas
PC = P0;  SC = interfaz_exo_2d(D.t, D.theta, D.tau, PC);
res(end+1,:) = fila('C torque d estimado', SC);

figure('Position', [50 50 1100 700]);
subplot(2,2,1); hold on;
plot(s, SA2.M_ef, 'Color', col(1,:), 'LineWidth', 3);
plot(s, SC.M_ef, 'Color', col(2,:), 'LineWidth', 1.5);
plot(s, D.tau, 'k--', 'LineWidth', 1.5);
ylabel('Momento de plantarflexion [N*m]'); grid on;
title('Torque del motor vs momento efectivo en el tobillo humano');
legend('M_{ef} alineado', 'M_{ef} d estimado', '\tau motor (ideal)', 'Location', 'northwest');
subplot(2,2,2); hold on;
plot(s, D.tau - SC.M_ef, 'Color', col(2,:), 'LineWidth', 1.5);
ylabel('\tau - M_{ef} [N*m]'); grid on; title('Error de transmision por desalineacion');
subplot(2,2,3); hold on;
plot(s, SA2.F_normal, 'Color', col(1,:), 'LineWidth', 1.5);
plot(s, SC.F_normal, 'Color', col(2,:), 'LineWidth', 1.5);
xlabel('% ciclo de marcha'); ylabel('F normal [N]'); grid on; title('Fuerza normal en el cuff');
subplot(2,2,4); hold on;
plot(s, SA2.F_shear, 'Color', col(1,:), 'LineWidth', 1.5);
plot(s, SC.F_shear, 'Color', col(2,:), 'LineWidth', 1.5);
xlabel('% ciclo de marcha'); ylabel('F shear [N]'); grid on; title('Fuerza shear en el cuff');
print(gcf, fullfile(fig_dir, 'C_torque_efectivo_y_fuerzas.png'), '-dpng', '-r150');

%% Caso D — Exo pasivo (resorte): la compliance de la interfaz reduce el torque entregado
escalas = [100, 2, 1, 0.5, 0.25];
SD = cell(size(escalas)); ley = cell(size(escalas));
for k = 1:numel(escalas)
    PD = P0; PD.d = [0;0]; PD.modo = 'resorte';
    PD.kn = escalas(k)*P0.kn; PD.kt = escalas(k)*P0.kt; PD.kphi = escalas(k)*P0.kphi;
    SD{k} = interfaz_exo_2d(D.t, D.theta, D.tau, PD);
    ley{k} = sprintf('k x%g', escalas(k));
    res(end+1,:) = fila(['D resorte ' ley{k}], SD{k});
end
figure('Position', [50 50 1100 420]);
subplot(1,2,1); hold on;
for k = 1:numel(escalas), plot(s, SD{k}.M_ef, 'Color', col(k,:), 'LineWidth', 1.5); end
xlabel('% ciclo de marcha'); ylabel('M_{ef} [N*m]'); grid on;
title(sprintf('Exo pasivo (k_{exo} = %g N*m/rad), alineado', P0.k_exo)); legend(ley, 'Location', 'northwest');
subplot(1,2,2);
pk = cellfun(@(x) max(x.M_ef), SD);  Wp = cellfun(@(x) x.W_humano_pos, SD);
bar([pk/pk(1); Wp/max(Wp(1), eps)]'); set(gca, 'XTickLabel', ley); grid on;
ylabel('relativo al caso rigido'); legend('Pico M_{ef}', 'Trabajo + entregado', 'Location', 'southoutside', 'Orientation', 'horizontal');
title('Perdida por compliance');
print(gcf, fullfile(fig_dir, 'D_resorte_compliance.png'), '-dpng', '-r150');

%% Caso E — Amortiguamiento: energia del motor que se disipa en el tejido
bs = [0, 100, 300, 1000];
SE = cell(size(bs));
for k = 1:numel(bs)
    PE = P0; PE.d = [0;0]; PE.bn = bs(k); PE.bt = bs(k); PE.bphi = bs(k)/1e3;
    SE{k} = interfaz_exo_2d(D.t, D.theta, D.tau, PE);
    res(end+1,:) = fila(sprintf('E torque b=%g', bs(k)), SE{k});
end
figure('Position', [50 50 700 420]);
W = [cellfun(@(x) x.W_motor_net, SE); cellfun(@(x) x.W_humano_net, SE); cellfun(@(x) x.W_tejido_disip, SE)]';
bar(W); grid on; set(gca, 'XTickLabel', arrayfun(@(b) sprintf('b = %g N*s/m', b), bs, 'UniformOutput', false));
ylabel('Trabajo por ciclo [J]'); legend('Motor (neto)', 'Entregado al tobillo (neto)', 'Disipado en el tejido', 'Location', 'southoutside', 'Orientation', 'horizontal');
title('Energia por ciclo y pierna: motor = tobillo + disipado (alineado, torque prescrito)');
print(gcf, fullfile(fig_dir, 'E_energia_amortiguamiento.png'), '-dpng', '-r150');

%% Esquema geometrico en el instante de torque maximo (para la slide de formulacion)
[~, ip] = max(D.tau);
dibujar_esquema(SC, P0, ip);
print(gcf, fullfile(fig_dir, 'esquema_interfaz.png'), '-dpng', '-r150');

%% Resumen
fid = fopen(fullfile(fig_dir, 'resumen.csv'), 'w');
fprintf(fid, 'caso,pico_tau_Nm,pico_Mef_Nm,max_abs_Fnormal_N,max_abs_Fshear_N,max_abs_ut_mm,W_motor_pos_J,W_humano_pos_J,W_disipado_J,W_motor_neto_J,W_humano_neto_J\n');
for k = 1:size(res,1), fprintf(fid, '%s,%s\n', res{k,1}, res{k,2}); end
fclose(fid);
fprintf('\n%-30s %8s %8s %9s %9s %8s\n', 'caso', 'tau_pk', 'Mef_pk', '|Fn|max', '|Ft|max', 'ut[mm]');
for k = 1:size(res,1)
    v = str2num(res{k,2}); %#ok<ST2NM>
    fprintf('%-30s %8.1f %8.1f %9.1f %9.1f %8.2f\n', res{k,1}, v(1:5));
end
fprintf('\nFiguras y resumen.csv en %s\n', fig_dir);


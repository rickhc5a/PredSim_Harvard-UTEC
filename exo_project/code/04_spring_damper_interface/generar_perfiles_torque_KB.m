
%% generar_perfiles_torque_KB.m - Builds the 9 filtered torque profiles (K, B) from the Zhang profile.
% Genera 9 perfiles de torque mediante un filtro resorte-amortiguador
% equivalente de primer orden y los compara con el torque ideal de Zhang.
%
% NOTA: Esta es una aproximacion fenomenologica de señal,
% no un modelo fisico validado de tejidos blandos.

clear; close all; clc;

%% CONFIGURACION

cfg.pathRepo = 'C:\PredSim';

cfg.zhang_path = ...
    'C:\Users\rickh\Downloads\aal5054_zhang_sm_data_s2';

cfg.model_path = fullfile(cfg.pathRepo, ...
    'exo_project','Subjects','Falisse_et_al_2022_exo', ...
    'Falisse_et_al_2022_exo.osim');

cfg.output_dir = fullfile(cfg.pathRepo, ...
    'exo_project','PredSimResults','torque_KB');

cfg.Mp = 0.55;              % Nm/kg
cfg.peak_time = 49.5;       % % stride
cfg.rise_time = 29.5;       % % stride
cfg.fall_time = 9.1;        % % stride

cfg.phase_shift = 0.22;     % Desfase usado en Zhang shift
cfg.N = 2000;               % Muestras por ciclo

K_values = [30 150 2000];
B_values = [1 5 20];

if ~exist(cfg.output_dir,'dir')
    mkdir(cfg.output_dir);
end

addpath(cfg.zhang_path);
rehash;

assert(~isempty(which('desired_torque_generator')), ...
    'No se encuentra desired_torque_generator.m');

assert(isfile(cfg.model_path), ...
    'No se encuentra el modelo OpenSim.');

%% MASA Y PARAMETROS DE ZHANG

import org.opensim.modeling.*

model = Model(cfg.model_path);
model.initSystem();

mass_human = 0;

for i = 0:model.getBodySet().getSize()-1
    mass_human = mass_human + ...
        model.getBodySet().get(i).get_mass();
end

peak_torque = cfg.Mp * mass_human;

HLCParams = [ ...
    peak_torque, ...
    cfg.peak_time, ...
    cfg.rise_time, ...
    cfg.fall_time];

fprintf('Masa del modelo: %.3f kg\n',mass_human);
fprintf('Torque pico ideal: %.3f Nm\n',peak_torque);

%% GENERAR TORQUE IDEAL

% Fase normalizada del ciclo: 0 a 1.
phase = (0:cfg.N-1)'/cfg.N;

Torque_ideal = zeros(cfg.N,1);

for i = 1:cfg.N
    Torque_ideal(i) = desired_torque_generator( ...
        phase(i),1,HLCParams);
end

%% GENERAR LAS NUEVE COMBINACIONES

results = struct([]);
metrics = [];

counter = 0;

for k = 1:length(K_values)

    for b = 1:length(B_values)

        counter = counter + 1;

        K = K_values(k);
        B = B_values(b);

        % Constante de tiempo en unidades de ciclo normalizado.
        tau = B/K;

        dt = 1/cfg.N;
        alpha = 1-exp(-dt/tau);
        q = 1-alpha;

        % Filtro con condicion inicial periodica.
        % Evita introducir un transitorio artificial al inicio
        % del ciclo de marcha.

        weights = q.^(cfg.N-1:-1:0)';
        previous_output = ...
            alpha*sum(weights.*Torque_ideal)/(1-q^cfg.N);

        Torque_out = zeros(cfg.N,1);

        for i = 1:cfg.N

            Torque_out(i) = ...
                q*previous_output + alpha*Torque_ideal(i);

            previous_output = Torque_out(i);

        end

        % Cerrar el ciclo para permitir interpolacion en fase 1.
        phaseGrid = [phase; 1];

        Torque_ideal_cycle = ...
            [Torque_ideal; Torque_ideal(1)];

        Torque_out_cycle = ...
            [Torque_out; Torque_out(1)];

        %% METRICAS

        RMSE = sqrt(mean((Torque_out-Torque_ideal).^2));

        peak_ideal = max(Torque_ideal);
        peak_filtered = max(Torque_out);

        [~,idx_ideal] = max(Torque_ideal);
        [~,idx_filtered] = max(Torque_out);

        peak_delay = ...
            (idx_filtered-idx_ideal)*100/cfg.N;

        %% GUARDAR MAT

        filename = sprintf('Torque_K%d_B%d.mat',K,B);

        filepath = fullfile(cfg.output_dir,filename);

        save(filepath, ...
            'phaseGrid', ...
            'Torque_ideal_cycle', ...
            'Torque_out_cycle', ...
            'K','B','tau','alpha', ...
            'HLCParams','mass_human', ...
            'cfg');

        %% RESULTADOS

        results(counter).K = K;
        results(counter).B = B;
        results(counter).tau = tau;
        results(counter).RMSE = RMSE;
        results(counter).peak_ideal = peak_ideal;
        results(counter).peak_filtered = peak_filtered;
        results(counter).peak_delay = peak_delay;

        metrics = [metrics; ...
            K B tau RMSE peak_ideal peak_filtered peak_delay];

        %% GRAFICA INDIVIDUAL

        figure(1);

        subplot(3,3,counter);

        plot(phaseGrid*100,Torque_ideal_cycle, ...
            'k--','LineWidth',1.3);
        hold on;

        plot(phaseGrid*100,Torque_out_cycle, ...
            'LineWidth',1.5);

        xlabel('% ciclo');
        ylabel('Torque (Nm)');

        title(sprintf('K=%g, B=%g',K,B));

        legend('Ideal','Filtrado','Location','best');
        grid on;

        fprintf('Generado: %s | RMSE = %.4f Nm\n', ...
            filename,RMSE);

    end

end

%% GUARDAR RESULTADOS COMPLETOS

T = array2table(metrics, ...
    'VariableNames',{ ...
    'K','B','Tau','RMSE', ...
    'PeakIdeal','PeakFiltered','PeakDelayPercent'});

disp(T);

save(fullfile(cfg.output_dir,'all_results.mat'), ...
    'T','results','Torque_ideal','phase', ...
    'HLCParams','mass_human','cfg');

figure(1);
sgtitle('Torque ideal de Zhang vs. respuesta filtrada');

fprintf('\nTodos los perfiles fueron guardados en:\n%s\n', ...
    cfg.output_dir);

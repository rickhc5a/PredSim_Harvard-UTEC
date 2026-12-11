%% FIGURAS_CASOS_PREDSIM  Corre main_casos.m y analisis_presentacion.m (sin modificarlos) con la
% cinematica REAL de baselines\with_exo_on (_v1, Zhang ideal) y su tau_exo(t) = -T_coord(ankle_angle_r).
% Salida: exo_interfaz\figuras_predsim\casos_*.png y casos_resumen.csv
clear; close all;
raiz   = 'C:\PredSim\exo_project\exo_interfaz';
salida = fullfile(raiz, 'figuras_predsim');
addpath(raiz);
fuente = 'C:\PredSim\exo_project\PredSimResults\test_sebastian_k\baselines\with_exo_on\Falisse_et_al_2022_exo_v1.mat';
L = load(fuente, 'R');
ia = strcmp(L.R.colheaders.coordinates, 'ankle_angle_r');
tau_exo = -L.R.orthosis.combined.T_coord(:, ia);        % plantarflexion +, N*m, mismo largo que Qs
opciones_carga = {'tau', tau_exo, 'masa', 67.99};
clear L ia

tmpdir = fullfile(salida, 'tmp_casos');
if ~exist(tmpdir, 'dir'), mkdir(tmpdir); end
cd(tmpdir);                                % main_casos/analisis escriben en ./figuras
main_casos
close all
analisis_presentacion
close all
cd(salida);
f = dir(fullfile(tmpdir, 'figuras', '*.*'));
for k = 1:numel(f)
    if f(k).isdir, continue; end
    [~, n, e] = fileparts(f(k).name);
    if strcmp(n, 'resumen'), n = 'resumen'; end
    movefile(fullfile(f(k).folder, f(k).name), fullfile(salida, ['casos_' n e]));
end
rmdir(tmpdir, 's');
fprintf('Figuras en %s\n', salida);

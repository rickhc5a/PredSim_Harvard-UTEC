%% fila.m - Helper: formats one row of the summary.
% FILA  Formatea una fila del resumen (uso interno de main_casos).
function r = fila(nombre, S)
r = {nombre, sprintf('%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f', max(S.tau), max(S.M_ef), ...
     max(abs(S.F_normal)), max(abs(S.F_shear)), 1000*max(abs(S.Delta(:,2))), ...
     S.W_motor_pos, S.W_humano_pos, S.W_tejido_disip, S.W_motor_net, S.W_humano_net)};
end

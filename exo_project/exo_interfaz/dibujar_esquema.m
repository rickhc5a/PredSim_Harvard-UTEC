function dibujar_esquema(S, P, i)
% DIBUJAR_ESQUEMA  Dibuja tibia, pie, bisagra del exo, cuff y fuerzas en el instante i (frame de la tibia).
th = S.theta(i); ph = S.phi(i);
R = @(a) [cos(a) -sin(a); sin(a) cos(a)];
A = [0;0]; c = P.c(:); O = S.O(i,:)'; Ce = S.Ce(i,:)';
figure('Position', [100 100 520 640]); hold on; axis equal; grid on;
% tibia
plot([0 0], [-0.02 0.40], 'Color', [0.6 0.6 0.6], 'LineWidth', 8);
% pie (rota theta alrededor de A)
pie = R(th) * [-0.05 0.15; -0.05 -0.05];
plot([A(1) pie(1,1) pie(1,2) A(1)], [A(2) pie(2,1) pie(2,2) A(2)], 'Color', [0.6 0.6 0.6], 'LineWidth', 3);
% exo: plantilla (A->O con el pie) y barra del exo_shank (O->Ce)
plot([O(1) Ce(1)], [O(2) Ce(2)], 'Color', [1 0.5 0], 'LineWidth', 4);
plot(O(1), O(2), 'o', 'MarkerSize', 10, 'MarkerFaceColor', [1 0.5 0], 'MarkerEdgeColor', 'k');
plot(A(1), A(2), 'ks', 'MarkerSize', 10, 'MarkerFaceColor', 'k');
plot(c(1), c(2), 'k^', 'MarkerSize', 9, 'MarkerFaceColor', 'w');
% fuerza sobre la tibia en el cuff
esc = 0.15 / max(1, max(sqrt(sum(S.F_h.^2, 2))));
Fh = S.F_h(i,:)';
plot([c(1) c(1)+esc*Fh(1)], [c(2) c(2)], 'b-', 'LineWidth', 3); plot(c(1)+esc*Fh(1), c(2), 'b>', 'MarkerFaceColor', 'b');
plot([c(1) c(1)], [c(2) c(2)+esc*Fh(2)], 'r-', 'LineWidth', 3); plot(c(1), c(2)+esc*Fh(2), 'r^', 'MarkerFaceColor', 'r');
text(A(1)+0.01, A(2)-0.02, 'A (tobillo)');
text(O(1)+0.01, O(2), sprintf('O bisagra exo  d=[%.1f, %.1f] cm', 100*P.d));
text(c(1)+0.01, c(2)+0.01, sprintf('cuff (L_c = %.0f cm)', 100*c(2)));
text(-0.11, 0.40, sprintf('F_n sobre la tibia = %.0f N (azul)', Fh(1)));
text(-0.11, 0.38, sprintf('F_t sobre la tibia = %.0f N (rojo)', Fh(2)));
xlabel('x anterior [m] (normal)'); ylabel('y a lo largo del shank [m] (shear)');
title(sprintf('Instante %.0f%% del ciclo: \\tau = %.1f N*m, M_{ef} = %.1f N*m', ...
      100*(S.t(i)-S.t(1))/(S.t(end)-S.t(1)), S.tau(i), S.M_ef(i)));
xlim([-0.12 0.22]); ylim([-0.08 0.42]);
end

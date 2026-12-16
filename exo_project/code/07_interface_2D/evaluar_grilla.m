function Y = evaluar_grilla(X, P0)
% EVALUAR_GRILLA  Evalua el modelo cuasiestatico en cada fila de X = [theta tau log2(k) dx dz].
Y = zeros(size(X,1), 3);
for i = 1:size(X,1)
    P = P0; s = 2^X(i,3);
    P.kn = s*P0.kn; P.kt = s*P0.kt; P.kphi = s*P0.kphi; P.d = [X(i,4); X(i,5)];
    [Y(i,1), Y(i,2), Y(i,3)] = equilibrio_cuasiestatico(X(i,1), X(i,2), P);
end
end

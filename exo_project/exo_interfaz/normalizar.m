function [Z, mu, sg] = normalizar(X)
% NORMALIZAR  Centra y escala cada columna a [-1, 1].
mu = (max(X) + min(X)) / 2;
sg = (max(X) - min(X)) / 2;  sg(sg == 0) = 1;
Z = (X - mu) ./ sg;
end

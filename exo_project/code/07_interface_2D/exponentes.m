function E = exponentes(nvar, grado)
% EXPONENTES  Todas las combinaciones de exponentes con suma <= grado (monomios del polinomio).
E = zeros(1, nvar);
for g = 1:grado
    C = nchoosek(1:(nvar + g - 1), g) - (0:g-1);   % combinaciones con repeticion
    for r = 1:size(C,1)
        e = accumarray(C(r,:)', 1, [nvar 1])';
        E(end+1,:) = e; %#ok<AGROW>
    end
end
end

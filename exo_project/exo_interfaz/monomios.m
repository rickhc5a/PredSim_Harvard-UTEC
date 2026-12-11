function A = monomios(Z, E)
% MONOMIOS  Matriz de regresion: A(i,j) = prod(Z(i,:).^E(j,:)).
A = ones(size(Z,1), size(E,1));
for j = 1:size(E,1)
    for v = find(E(j,:))
        A(:,j) = A(:,j) .* Z(:,v).^E(j,v);
    end
end
end

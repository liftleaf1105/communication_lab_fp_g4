function perm = im_perm(IM, n_subc)
% IM_PERM: Mapping from "subblock-ordered" vector position to data-subcarrier index.
%   Subblock-ordered vector = [blk1(1..n); blk2(1..n); ...; blk_g(1..n)] (g = n_subc / n).
%   X_data(perm, :) = X_subblock_ordered.
%   Contiguous (default) : perm = 1:n_subc            -> block b uses subcarriers (b-1)n+1 .. b*n
%   Interleaved          : block b uses b, b+g, b+2g, ... -> a narrowband jammer hits at most
%                          ceil(width / g) tones of any subblock (stride g = n_subc / n = 12 for Lab 5).
g = n_subc / IM.n;
if isfield(IM, 'interleave') && IM.interleave
    perm = zeros(n_subc, 1);
    for b = 1:g
        for j = 1:IM.n
            perm((b - 1) * IM.n + j) = (j - 1) * g + b;
        end
    end
else
    perm = (1:n_subc).';
end
end

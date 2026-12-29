function [X_data, cand_idx] = im_modulate(bits, IM, n_subc, n_sym)
% IM_MODULATE: Map input bit stream into an (n_subc x n_sym) OFDM-IM frequency-domain data grid.
% Uses IM.X_cand (already scaled by sqrt(n/k)) so average power per data subcarrier equals 1.0,
% matching conventional M-QAM/PSK OFDM.
g = n_subc / IM.n;
if abs(g - round(g)) > 0
    error('im_modulate: n_subc (%d) must be divisible by subblock size n (%d).', n_subc, IM.n);
end
need_bits = g * IM.p * n_sym;
bits = logical(bits(:));
if numel(bits) ~= need_bits
    error('im_modulate: expected %d bits, got %d.', need_bits, numel(bits));
end

% Convert each p-bit group to candidate index 1..2^p
B_grp = reshape(double(bits), IM.p, g * n_sym);           % p x (g * n_sym)
weights = 2 .^ (IM.p - 1 : -1 : 0);                       % 1 x p
cand_idx = weights * B_grp + 1;                           % 1 x (g * n_sym), in 1..2^p
X_sub = IM.X_cand(:, cand_idx);                           % n x (g * n_sym)
X_flat = reshape(X_sub, n_subc, n_sym);
X_data = zeros(n_subc, n_sym);
X_data(im_perm(IM, n_subc), :) = X_flat;                   % identity when IM.interleave = false
end

function [rx_bits, est_idx, X_hat] = im_demod_ml(Y_data, H_data, IM)
% IM_DEMOD_ML: Joint Maximum-Likelihood (ML) detector for OFDM-IM (Kaplan et al., ITNAC 2020, Eq. 3).
%   Y_data : (n_subc x n_sym) received frequency-domain symbols (after FFT & optional CPE removal)
%   H_data : (n_subc x 1) or (n_subc x n_sym) channel frequency response on the data subcarriers
%   IM     : struct from im_config
% Computes X_hat_beta = argmin_{X_beta in X_cand} || y_beta - X_beta .* h_beta ||^2 per subblock.
[n_subc, n_sym] = size(Y_data);
g = n_subc / IM.n;
if size(H_data, 2) == 1
    H_data = repmat(H_data(:), 1, n_sym);
end

perm = im_perm(IM, n_subc);                               % identity unless IM.interleave
Y_data = Y_data(perm, :);
H_data = H_data(perm, :);

n_tot = g * n_sym;
Y_sub = reshape(Y_data, IM.n, n_tot);                     % n x n_tot
H_sub = reshape(H_data, IM.n, n_tot);                     % n x n_tot
Xc = IM.X_cand;                                           % n x n_cand

% Vectorized ML metric over all subblocks:
%   ||y - h .* x||^2 = ||y||^2 + sum(|h|^2 .* |x|^2) - 2 Re(sum(conj(y) .* h .* x))
% ||y||^2 is constant across candidates and omitted.
H2 = abs(H_sub) .^ 2;                                     % n x n_tot
YH = conj(Y_sub) .* H_sub;                                % n x n_tot
Xc2 = abs(Xc) .^ 2;                                       % n x n_cand

% Cost matrix: (n_cand x n_tot)
cost = (Xc2.' * H2) - 2 * real(Xc.' * YH);
[~, est_idx] = min(cost, [], 1);                          % 1 x n_tot

B_hat = IM.B_cand(:, est_idx);                            % p x n_tot
rx_bits = logical(B_hat(:));
if nargout >= 3
    X_flat = reshape(Xc(:, est_idx), n_subc, n_sym);
    X_hat = zeros(n_subc, n_sym);
    X_hat(perm, :) = X_flat;
end
end

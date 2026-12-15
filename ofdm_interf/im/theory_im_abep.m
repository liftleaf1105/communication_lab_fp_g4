function pb_upper = theory_im_abep(IM, N, N_cp, L, snr_eb_db, sjr_eb_db, r_vec, rho)
% THEORY_IM_ABEP: Closed-form ABEP upper bound for OFDM-IM under BJ / PBJ / AJ over L-tap
% frequency-selective Rayleigh fading (Kaplan et al., ITNAC 2020, Section III, Eqs. 7-12).
%   IM        : struct from im_config (uses IM.n, IM.k, IM.p, IM.X_cand, IM.B_cand)
%   N, N_cp   : FFT size and CP length (e.g., 128, 16 as in Kaplan Sec. IV)
%   L         : number of equal-power i.i.d. Rayleigh taps CN(0, 1/L)
%   snr_eb_db : vector of Eb/N0,T in dB (Eb = (N + N_cp) / m)
%   sjr_eb_db : scalar Eb/NJ,T in dB (Inf = no jamming)
%   r_vec     : g x 1 subblock jamming amplitude vector r_beta (e.g., ones(g,1) for BJ)
%   rho       : jamming bandwidth ratio d_c / N (used in Eq. 5: N_J,F = (K / (N * rho)) * N_J,T)
g = N / IM.n;
K = g * IM.k;
m = g * IM.p;
Eb = (N + N_cp) / m;

% Subblock channel correlation matrix Rn = E[h_beta h_beta^H] for L equal-power taps CN(0, 1/L)
idx = (0:IM.n-1)';
Rn = zeros(IM.n, IM.n);
for l = 0:L-1
    v = exp(-1j * 2 * pi * idx * l / N);
    Rn = Rn + (1 / L) * (v * v');
end

% Precompute A_ij = (X_i - X_j)^H (X_i - X_j) and Hamming distance e(X_i, X_j) for all pairs
% Note: in Kaplan Eq. (1), E[|x(alpha)|^2] = 1 on active tones (time normalization sqrt(N/K) puts
% K/N factor into N0,F and NJ,F). IM.X_cand is scaled by sqrt(n/k), so rescale back to unit active
% power here to match Eqs. (5)-(8) identically!
Xc = IM.X_cand / IM.pwr_scale;                            % active tones have unit power
n_cand = size(Xc, 2);
B = IM.B_cand;

% Unique (r_beta) groups for speed
u_r = unique(r_vec(:));
w_r = arrayfun(@(rv) mean(r_vec(:) == rv), u_r);

% Precompute eigenvalues of Rn * diag(|dx|^2) for every non-equal pair (i, j)
% Actually det(I + q * Rn * A) where A = diag(|dx|^2) depends on eigenvalues of Rn * A.
eig_list = zeros(IM.n, n_cand * (n_cand - 1) / 2);
err_list = zeros(1, n_cand * (n_cand - 1) / 2);
cnt = 0;
for i = 1:n_cand-1
    for j = i+1:n_cand
        cnt = cnt + 1;
        dx2 = abs(Xc(:, i) - Xc(:, j)) .^ 2;
        eig_list(:, cnt) = real(eig(Rn * diag(dx2)));
        err_list(cnt) = sum(B(:, i) ~= B(:, j));
    end
end

pb_upper = zeros(size(snr_eb_db));
for si = 1:numel(snr_eb_db)
    N0_T = Eb / 10^(snr_eb_db(si) / 10);
    N0_F = (K / N) * N0_T;
    if isinf(sjr_eb_db)
        NJ_F = 0;
    else
        NJ_T = Eb / 10^(sjr_eb_db / 10);
        NJ_F = (K / (N * rho)) * NJ_T;
    end
    pb_s = 0;
    for ri = 1:numel(u_r)
        rv = u_r(ri);
        var_tot = rv^2 * NJ_F + N0_F;
        q1 = 1 / (4 * var_tot);
        q2 = 1 / (3 * var_tot);
        % det(I + q * Rn * A) = prod(1 + q * eig)
        d1 = prod(1 + q1 * eig_list, 1);
        d2 = prod(1 + q2 * eig_list, 1);
        pep = (1/12) ./ d1 + (1/4) ./ d2;
        % Factor of 2 because we summed over unordered pairs i < j
        pb_sub = (2 / (IM.p * n_cand)) * sum(pep .* err_list);
        pb_s = pb_s + w_r(ri) * min(pb_sub, 0.5);
    end
    pb_upper(si) = pb_s;
end
end

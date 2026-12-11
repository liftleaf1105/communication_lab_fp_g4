function [ber, info] = theory_bj_pbj(P, scn, sir_db, snr_td_db, est_loss_db)
% THEORY_BJ_PBJ: Analytic uncoded BER of M-QAM OFDM under BJ / PBJ (reference overlay for SIM).
%   Per-tone SNR (signal sits in 52 active bins, noise in all N_fft bins):  g_N = snr * N_fft/52
%   Per-tone SJR on a jammed tone (jammer spread over Nb bins):               g_J = SIR * Nb/52
%   Jammed tone SINR: g_hit = 1/(1/g_N + 1/g_J);  rho = fraction of data tones jammed
%   BER = (1-rho) Pb(g_N) + rho Pb(g_hit),  Pb(g) = berawgn(Eb/N0 = g/log2 M, 'qam', M)
% Ideal CSI / ideal sync. est_loss_db (default 0) divides every g by 10^(loss/10) to mimic the
% LS channel-estimation loss of the Lab 5 receiver (about 1.8 dB for 4-QAM, see README).
% Pilot corruption and trigger failures are NOT modelled: measured BER above the curve means
% the receiver, not the tone SINR, is the limit.
if nargin < 5 || isempty(est_loss_db), est_loss_db = 0; end
if nargin < 4 || isempty(snr_td_db), snr_td_db = Inf; end
k = log2(P.M);
loss = 10^(-est_loss_db / 10);
gN = 10^(snr_td_db / 10) * P.N_fft / 52 * loss;
sir = 10.^(sir_db(:) / 10);
gJ = sir * scn.Nb / 52 * loss;
gHit = 1 ./ (1 ./ gN + 1 ./ gJ);
ber = (1 - scn.rho) * pb(gN, k, P.M) + scn.rho * pb(gHit, k, P.M);
info = struct('gN_db', 10 * log10(gN), 'gHit_db', 10 * log10(gHit), 'rho', scn.rho);
end

function p = pb(g, k, M)
p = zeros(size(g));
for i = 1:numel(g)
    if isinf(g(i))
        p(i) = 0;
    else
        p(i) = berawgn(10 * log10(g(i) / k), 'qam', M);
    end
end
end

function T = make_tx_frame(P, seed)
% MAKE_TX_FRAME: Reproducible frame. The seed fixes the random bits, so the same frame can be
% rebuilt later for offline evaluation (the bits are also stored with every capture).
rng(seed, 'twister');
[T.frame, T.bits] = build_frame(P.M, P.STS_time, P.LTS_time, P.data_idx, P.pilot_idx, P.pilot_seq, ...
    P.num_ofdm_sym, P.N_sym, P.N_cp);
T.bits = logical(T.bits);
T.symbols = reshape(qammod(double(T.bits), P.M, 'InputType', 'bit', 'UnitAveragePower', true), ...
    numel(P.data_idx), P.num_ofdm_sym);
T.seed = seed;
T.start = P.n_pad + 1;                                   % Index of the first STS sample in T.frame
end

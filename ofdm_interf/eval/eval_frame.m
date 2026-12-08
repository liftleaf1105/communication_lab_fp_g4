function F = eval_frame(S, D, rec, P)
% EVAL_FRAME: Metrics of one frame, from the sync result S and the demodulation result D ([] if not decoded).
% Frame error = not decoded (trigger/sync failure) or at least one bit error (uncoded frames).
% EVM is data-aided (the transmitted symbols are known): RMS error vector after pilot tracking,
% normalized by the average reference power (UnitAveragePower QAM -> 1).
n_data = numel(P.data_idx);
k_bits = log2(P.M);

F = struct();
F.trigger_ok = true;
F.rx_mode = "";
F.sync_ok = logical(S.sync_ok);
F.integrity_ok = logical(S.integrity_ok);
F.start = S.start;
F.peak_ratio = S.peak_ratio;
F.lts_sim = S.lts_sim;
F.quiet = S.quiet;
F.cp_min = S.cp_min;
F.snr_td_db = 10 * log10(max(S.snr_lin, eps));
if ~isfinite(F.snr_td_db) || S.snr_lin <= 0
    F.snr_td_db = NaN;
end
F.timing_err = NaN;
F.sync_correct = NaN;
if isfield(rec, 'true_start') && ~isnan(rec.true_start) && ~isnan(S.start)
    F.timing_err = S.start - rec.true_start;
    if isfield(rec, 'copy_spacing') && rec.copy_spacing > 0
        % Hardware captures hold 3 identical copies of the frame: locking onto another copy is correct
        F.timing_err = mod(F.timing_err + rec.copy_spacing / 2, rec.copy_spacing) - rec.copy_spacing / 2;
    end
    F.sync_correct = double(F.timing_err >= P.sync.tol(1) && F.timing_err <= P.sync.tol(2));
end

F.decoded = ~isempty(D);
F.n_bits = 0;
F.n_err = 0;
F.ber = NaN;
F.err_sub = zeros(n_data, 1);
F.bits_sub = zeros(n_data, 1);
F.evm_rms = NaN;
F.evm_sub = nan(n_data, 1);
F.mer_db = NaN;
F.cfo_hz = NaN;
if F.decoded
    err = D.rx_bits(:) ~= logical(rec.tx_bits(:));
    F.n_bits = numel(err);
    F.n_err = sum(err);
    F.ber = F.n_err / F.n_bits;
    errm = reshape(err, k_bits, n_data, P.num_ofdm_sym);           % Bits x subcarrier x OFDM symbol
    F.err_sub = reshape(sum(sum(errm, 1), 3), [], 1);
    F.bits_sub = k_bits * P.num_ofdm_sym * ones(n_data, 1);
    x_ref = rec.tx_symbols;
    e = D.rx_data_pt - x_ref;
    F.evm_rms = sqrt(mean(abs(e(:)).^2) / mean(abs(x_ref(:)).^2));
    F.evm_sub = sqrt(mean(abs(e).^2, 2) ./ mean(abs(x_ref).^2, 2));
    F.mer_db = -20 * log10(F.evm_rms);
    F.cfo_hz = D.cfo_est;
end
F.frame_err = ~F.decoded || F.n_err > 0;
end

function A = eval_aggregate(Fs, acq)
% EVAL_AGGREGATE: Summary over the frames of one condition and one receiver mode.
%   Fs  : struct array of eval_frame results
%   acq : (optional) the acquisition records of these frames, to count hardware errors
% Rates are kept separate on purpose:
%   trigger rate -> sync success rate -> BER over decoded frames, and FER over all frames.
n = numel(Fs);
A.n_frames = n;
trig = [Fs.trigger_ok];
sync = [Fs.sync_ok];
dec = [Fs.decoded];

A.n_trigger_fail = sum(~trig);
A.n_sync_ok = sum(sync);
A.sync_rate = A.n_sync_ok / max(n, 1);
[lo, hi] = eval_wilson(A.n_sync_ok, n);
A.sync_ci = [lo, hi];
A.n_integrity_fail = sum(sync & ~[Fs.integrity_ok]);

sc = [Fs.sync_correct];
if any(~isnan(sc))                                 % True start known (SIM / REC)
    is_corr = sc == 1;
    A.sync_correct_rate = sum(is_corr) / max(n, 1);   % Frames without a detected start count as incorrect
    A.false_accept = sum(sync & sc == 0);          % Accepted by the receiver but at a wrong position
    te = [Fs.timing_err];
    A.timing_err_mean = mean(te(sync), 'omitnan');
    A.timing_err_std = std(te(sync), 'omitnan');
else
    A.sync_correct_rate = NaN;
    A.false_accept = NaN;
    A.timing_err_mean = NaN;
    A.timing_err_std = NaN;
end

A.n_decoded = sum(dec);
A.n_bits = sum([Fs.n_bits]);
A.n_err = sum([Fs.n_err]);
A.ber = A.n_err / max(A.n_bits, 1);
if A.n_bits == 0
    A.ber = NaN;
end
[lo, hi] = eval_wilson(A.n_err, A.n_bits);
A.ber_ci = [lo, hi];
A.n_frame_err = sum([Fs.frame_err]);
A.fer = A.n_frame_err / max(n, 1);
[lo, hi] = eval_wilson(A.n_frame_err, n);
A.fer_ci = [lo, hi];

E = [Fs.err_sub];
B = [Fs.bits_sub];
A.ber_sub = sum(E, 2) ./ max(sum(B, 2), 1);
A.ber_sub(sum(B, 2) == 0) = NaN;
if A.n_decoded > 0
    V = [Fs(dec).evm_sub];
    A.evm_sub = sqrt(mean(V.^2, 2));
    A.evm_rms = sqrt(mean([Fs(dec).evm_rms].^2));
    A.mer_db = -20 * log10(A.evm_rms);
    c = [Fs(dec).cfo_hz];
    A.cfo_mean = mean(c);
    A.cfo_std = std(c);
else
    A.evm_sub = nan(size(E, 1), 1);
    A.evm_rms = NaN;
    A.mer_db = NaN;
    A.cfo_mean = NaN;
    A.cfo_std = NaN;
end
A.snr_td_db_median = median([Fs.snr_td_db], 'omitnan');

% Hardware acquisition errors (RF captures only): counted per attempt, never mixed into BER/FER
A.acq_attempts = NaN;
A.acq_usrp_error = NaN;
A.acq_overflow = NaN;
A.acq_no_data = NaN;
A.acq_no_trigger = NaN;
A.acq_unrecovered = NaN;
A.acq_stale_buffer = NaN;
A.acq_stale_frame = NaN;
if nargin >= 2 && ~isempty(acq)
    outc = strings(0, 1);
    for f = 1:numel(acq)
        if ~isempty(acq(f).log)
            outc = [outc; string({acq(f).log.outcome})'];   %#ok<AGROW>
        end
    end
    A.acq_attempts = numel(outc);
    A.acq_usrp_error = sum(outc == "usrp_error");
    A.acq_overflow = sum(outc == "overflow");
    A.acq_no_data = sum(outc == "no_data");
    A.acq_no_trigger = sum(outc == "no_trigger");
    A.acq_unrecovered = sum(string({acq.outcome}) == "hw_failed");
    A.acq_stale_buffer = sum(outc == "stale_buffer");
    A.acq_stale_frame = sum(string({acq.outcome}) == "stale_frame");
end
end

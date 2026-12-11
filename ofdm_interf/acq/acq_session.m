function out_file = acq_session(cfg)
% ACQ_SESSION: Supervised RF measurement session. Transmits cfg.n_frames frames (a new seeded
% frame each time, sent as 3 copies like Lab 5), records the raw IQ window around the trigger,
% and saves everything needed to re-run the receiver offline. No decoding happens here.
%   cfg.label      : short name, e.g. 'clean_1m_4qam' or 'txinj_tone_sir10'
%   cfg.condition  : struct describing the setup (distance_m, link 'antenna'/'cabled', interferer,
%                    as configured by the operator). Stored as-is with the data.
%   cfg.n_frames, cfg.seed0, cfg.M, cfg.fs, cfg.hw (see acq_default_hw), cfg.out_dir
%   cfg.txinj      : [] for a clean link, or interferer settings added at the transmitter
cfg = fill_defaults(cfg);
acq_confirm_rf(cfg);                                % Confirm injected-interference sessions
P = ofdm_config('fs', cfg.fs, 'M', cfg.M);
hw = acq_default_hw(cfg.hw);
if ~exist(cfg.out_dir, 'dir')
    mkdir(cfg.out_dir);
end

[radio_Tx, radio_Rx, hwinfo] = acq_init_radios(P, hw);
cleanupObj = onCleanup(@() cellfun(@release, {radio_Tx, radio_Rx}));   % Release radios even on error

% Gate from the current environment (nothing transmitted by radio_Tx; an external interferer,
% if any, must already be running so that the gate sits above it)
[gate, noise_pk, noise_rms] = calibrate_gate(radio_Rx, hw.gate_blocks);

recs = repmat(struct('seed', 0, 'tx_bits', false(0, 1), 'rx', single([]), 'g', [], ...
    'crop_offset', NaN, 'outcome', "", 'log', [], 't_done', NaT, 'txinj', []), cfg.n_frames, 1);
t_start = datetime('now');
for f = 1:cfg.n_frames
    seed = cfg.seed0 + f;
    T = make_tx_frame(P, seed);
    is_dual = strcmp(hw.topology, 'dual_tx_2901');
    [x, txi] = acq_txinject(T.frame, P, cfg.txinj, seed + 1e6, is_dual);
    tx_buf = repmat(x, hw.n_copies, 1);
    [cap, alog] = acq_capture_raw(radio_Tx, radio_Rx, tx_buf, gate, P, hw);

    recs(f).seed = seed;
    recs(f).tx_bits = T.bits;
    recs(f).rx = cap.rx;
    recs(f).g = cap.g;
    recs(f).crop_offset = cap.crop_offset;
    recs(f).outcome = cap.outcome;
    recs(f).log = alog;
    recs(f).t_done = datetime('now');
    recs(f).txinj = txi;
    fprintf('[%s] frame %3d/%d: %s after %d attempt(s)\n', cfg.label, f, cfg.n_frames, cap.outcome, numel(alog));
end
t_end = datetime('now');
release(radio_Tx);
release(radio_Rx);

meta = struct('category', "RF", 'label', string(cfg.label), 'condition', cfg.condition, ...
    'P', P, 'hw', hw, 'hwinfo', hwinfo, 'gate', gate, 'noise_pk', noise_pk, 'noise_rms', noise_rms, ...
    'txinj', cfg.txinj, 'n_frames', cfg.n_frames, 'seed0', cfg.seed0, ...
    't_start', t_start, 't_end', t_end, 'code_version', P.version);
stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
out_file = fullfile(cfg.out_dir, sprintf('RF_%s_%s.mat', cfg.label, stamp));
save(out_file, 'meta', 'recs', '-v7');
outc = string({recs.outcome});
fprintf('Saved %s: %d captured, %d no_trigger, %d hw_failed (%.1f s)\n', out_file, ...
    sum(outc == "captured"), sum(outc == "no_trigger"), sum(outc == "hw_failed"), seconds(t_end - t_start));
end

function cfg = fill_defaults(cfg)
d = struct('label', 'session', 'condition', struct(), 'n_frames', 100, 'seed0', 1000, 'M', 4, ...
    'fs', 1e6, 'hw', struct(), 'out_dir', fullfile(pwd, 'data'), 'txinj', []);
fn = fieldnames(d);
for i = 1:numel(fn)
    if ~isfield(cfg, fn{i})
        cfg.(fn{i}) = d.(fn{i});
    end
end
end

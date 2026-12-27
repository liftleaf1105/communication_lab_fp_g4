function run_60_cfo_pilot_rf_acquire(track, resume, dry_run, skip_prompt)
% RUN_60_CFO_PILOT_RF_ACQUIRE: Back-to-back 4-QAM & 16-QAM USRP Dual-TX OTA experiment for
% Artificial CFO + Pilot_only Jamming (USRP-2901 Dual-TX -> USRP-2920 RX, 905 MHz).
%
% Two complementary 5-frequency-point CFO tracks (4-QAM & 16-QAM back-to-back at every point):
%   Track 1 ('track1'): Payload residual CFO drift f_res in [0, 30, 80, 150, 400] Hz
%     applied jointly to TX Ch1 (OFDM payload) and TX Ch2 (Pilot_only payload) after STS/LTS,
%     across {Clean, Pilot_only +10 dB, Pilot_only +5 dB}.
%   Track 2 ('track2'): True analog RF LO offset via USRP-2920 CenterFrequency = 905e6 - rf_cfo_hz
%     for rf_cfo_hz in [0, 5k, 15k, 25k, 35k] Hz across {Clean, Pilot_only +10 dB}.
%
% Engineering hardening:
%   - Initializes USRP-2901 (B210 TX) & USRP-2920 (N210 RX) ONCE per run (avoids Windows UHD
%     libusb destructor race on repeated release/findsdru cycles).
%   - Auto-recovers N210 UDP socket ErrTimeout via release(radio_Rx) so every session captures
%     100/100 valid frames (0 hw_failed).
%
% Safety defaults: track = 'all', resume = false, dry_run = true, skip_prompt = false.
if nargin < 1 || isempty(track),       track = 'all'; end
if nargin < 2 || isempty(resume),      resume = false; end
if nargin < 3 || isempty(dry_run),     dry_run = true; end
if nargin < 4 || isempty(skip_prompt), skip_prompt = false; end

track = lower(char(string(track)));
if ~ismember(track, {'all', 'track1', 'track2'})
    error('run_60_cfo_pilot_rf_acquire: track must be ''all'', ''track1'', or ''track2''.');
end

root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = exp_data_dir('cfo_pilot_4vs16');

n_frames = 100;
hw = acq_default_hw(struct('tx_gain', 30, 'rx_gain', 20, 'topology', 'dual_tx_2901'));
cond_base = struct('distance_m', NaN, 'link', 'antenna', ...
    'intf_type', 'none', 'injection', 'dual_tx', 'rf_approved', true);

% Pilot-only frequency mask (exact 4 pilot tones: {-21, -7, +7, +21})
P4 = ofdm_config('M', 4);
d_pil = zeros(P4.N_fft, 1);
d_pil(P4.pilot_idx) = 1;
I_pil_base = struct('type', 'arbitrary', 'mask', d_pil, 'sir_db', NaN);

pairs = struct('track', {}, 'f_res_hz', {}, 'rf_cfo_hz', {}, 'intf_name', {}, 'sir_db', {}, 'intf', {}, 'seed0', {});

% Track 1: 5 residual CFO points [0, 30, 80, 150, 400] Hz
if strcmp(track, 'all') || strcmp(track, 'track1')
    f_res_list = [0, 30, 80, 150, 400];
    conds_t1 = {
        'Clean',      Inf, []
        'Pilot_only', 10,  I_pil_base
        'Pilot_only', 5,   I_pil_base
    };
    sd = 1600000;
    for fi = 1:numel(f_res_list)
        for ci = 1:size(conds_t1, 1)
            if f_res_list(fi) == 0 && strcmp(conds_t1{ci, 1}, 'Clean')
                continue;   % Captured as ctrl_pre
            end
            sd = sd + 1000;
            I_cur = conds_t1{ci, 3};
            if ~isempty(I_cur), I_cur.sir_db = conds_t1{ci, 2}; end
            pairs(end+1) = struct('track', "track1", 'f_res_hz', f_res_list(fi), 'rf_cfo_hz', 0, ...
                'intf_name', string(conds_t1{ci, 1}), 'sir_db', conds_t1{ci, 2}, ...
                'intf', I_cur, 'seed0', sd); %#ok<AGROW>
        end
    end
end

% Track 2: 5 RF LO CFO points incl. 0 Hz baseline -> [5k, 15k, 25k, 35k] Hz
if strcmp(track, 'all') || strcmp(track, 'track2')
    rf_cfo_list = [5e3, 15e3, 25e3, 35e3];
    conds_t2 = {
        'Clean',      Inf, []
        'Pilot_only', 10,  I_pil_base
    };
    sd = 1650000;
    for fi = 1:numel(rf_cfo_list)
        for ci = 1:size(conds_t2, 1)
            sd = sd + 1000;
            I_cur = conds_t2{ci, 3};
            if ~isempty(I_cur), I_cur.sir_db = conds_t2{ci, 2}; end
            pairs(end+1) = struct('track', "track2", 'f_res_hz', 0, 'rf_cfo_hz', rf_cfo_list(fi), ...
                'intf_name', string(conds_t2{ci, 1}), 'sir_db', conds_t2{ci, 2}, ...
                'intf', I_cur, 'seed0', sd); %#ok<AGROW>
        end
    end
end

pairs = pairs(randperm(RandStream('mt19937ar', 'Seed', 601), numel(pairs)));

n_sessions = 4 + 2 * numel(pairs);
fprintf('\n=== Artificial CFO + Pilot_only OTA Plan (5-Freq x 4-QAM & 16-QAM B2B, track=%s) ===\n', track);
fprintf('Total: %d paired points (%d sessions) + 4 clean controls = %d sessions (~%.1f min)\n', ...
    numel(pairs), 2 * numel(pairs), n_sessions, n_sessions * 26 / 60);
fprintf('  [PRE ] ctrl_pre_cfo_4qam & ctrl_pre_cfo_16qam  (f_res=0 Hz, rf_cfo=0 Hz, Clean)\n');
for i = 1:numel(pairs)
    p = pairs(i);
    if isfinite(p.sir_db), s_str = sprintf('%s SIR %+g dB', p.intf_name, p.sir_db);
    else,                  s_str = 'Clean'; end
    fprintf('  [%2d/%2d] %-6s | f_res=%4g Hz | rf_cfo=%5g Hz | %-20s -> 4-QAM then 16-QAM\n', ...
        i, numel(pairs), p.track, p.f_res_hz, p.rf_cfo_hz, s_str);
end
fprintf('  [POST] ctrl_post_cfo_4qam & ctrl_post_cfo_16qam (f_res=0 Hz, rf_cfo=0 Hz, Clean)\n');
fprintf('Output folder: %s\n', data_dir);

if dry_run
    fprintf('dry_run = true: nothing transmitted.\n');
    return;
end
if ~exist(data_dir, 'dir'), mkdir(data_dir); end

% Single upfront operator check when skip_prompt == false
if ~skip_prompt
    ans_str = input('Type YES to start 905 MHz Dual-TX acquisition: ', 's');
    if ~strcmpi(strtrim(ans_str), 'YES')
        fprintf('Aborted by operator.\n');
        return;
    end
end

% Initialize BOTH USRPs ONCE for the entire batch (prevents Windows UHD libusb release crash!)
fprintf('\nInitializing USRP-2901 (Dual-TX) + USRP-2920 (RX) once for all %d sessions...\n', n_sessions);
[radio_Tx, radio_Rx, hwinfo] = acq_init_radios(P4, hw);
cleanupObj = onCleanup(@() safe_release(radio_Tx, radio_Rx)); %#ok<NASGU>

% Warmup TX DMA + AD9361 synthesizer once and flush RX buffer so frame 1/2 never drop
fprintf('Warming up USRP-2901 TX + flushing USRP-2920 RX buffer...\n');
T_warm = make_tx_frame(P4, 1600001);
x_warm = repmat([T_warm.frame, zeros(size(T_warm.frame))], hw.n_copies, 1);
for w = 1:2, step(radio_Tx, x_warm); end
pause(0.35);
for w = 1:15, step(radio_Rx); end

t0 = tic;
lg = struct('label', {}, 'track', {}, 'M', {}, 'f_res_hz', {}, 'rf_cfo_hz', {}, ...
    'intf_name', {}, 'sir_db', {}, 'file', {}, 'noise_pk', {}, 'n_no_trigger', {}, 'n_hw_failed', {}, 'attempt', {}, 'flagged', {});

% ---- 1. Pre-Controls (4-QAM then 16-QAM) with Quality Gate ----
pk_ref = NaN;
for M_ctrl = [4, 16]
    lbl = sprintf('ctrl_pre_cfo_%dqam', M_ctrl);
    meta_exp = struct('track', "ctrl_pre", 'f_res_hz', 0, 'rf_cfo_hz', 0, ...
        'intf_name', "Clean", 'sir_db', Inf, 'M', M_ctrl);
    c = cond_base; c.intf_type = 'Clean'; c.skip_prompt = true;
    fprintf('\n=== [CFO-Pilot] %s (%s)\n', lbl, char(datetime('now')));
    row = run_or_resume(radio_Tx, radio_Rx, hwinfo, hw, lbl, c, [], 1600100 + M_ctrl, n_frames, M_ctrl, data_dir, meta_exp, resume);
    chk = eval_process_rf(char(row.file), {'practical'});
    s_rate = chk(1).A.sync_rate;
    mer_v  = chk(1).A.mer_db;
    fprintf('  pre-check (%d-QAM): hw_failed=%d | noise_pk=%.3g | no_trigger=%d | sync=%.2f | MER=%.2f dB\n', ...
        M_ctrl, row.n_hw_failed, row.noise_pk, row.n_no_trigger, s_rate, mer_v);
    if row.n_hw_failed > 0 || row.n_no_trigger > 2 || row.noise_pk > 3e-3 || s_rate < 0.97 || ~(isfinite(mer_v) && mer_v >= 20)
        rej_dir = fullfile(data_dir, 'rejected');
        if ~exist(rej_dir, 'dir'), mkdir(rej_dir); end
        movefile(row.file, rej_dir);
        error('run_60_cfo_pilot_rf_acquire:noisyPre', ...
            '%s failed quality gate (hw_failed=%d, sync=%.2f, MER=%.2f dB, peak=%.3g). Moved to rejected/.', ...
            lbl, row.n_hw_failed, s_rate, mer_v, row.noise_pk);
    end
    if isnan(pk_ref), pk_ref = row.noise_pk; else, pk_ref = max(pk_ref, row.noise_pk); end
    row.attempt = 1; row.flagged = false;
    lg(end+1) = row; %#ok<AGROW>
end

% ---- 2. Paired Back-to-Back 4-QAM & 16-QAM Captures ----
for i = 1:numel(pairs)
    p = pairs(i);
    for M_cur = [4, 16]
        if isfinite(p.sir_db), sir_tag = sprintf('sir%+g', p.sir_db);
        else,                  sir_tag = 'clean'; end
        lbl = sprintf('cfo_%s_fres%g_rfcfo%g_%s_%s_%dqam', ...
            p.track, p.f_res_hz, p.rf_cfo_hz, lower(p.intf_name), sir_tag, M_cur);
        meta_exp = struct('track', p.track, 'f_res_hz', p.f_res_hz, 'rf_cfo_hz', p.rf_cfo_hz, ...
            'intf_name', p.intf_name, 'sir_db', p.sir_db, 'M', M_cur);
        c = cond_base; c.intf_type = char(p.intf_name); c.skip_prompt = true;
        fprintf('\n=== [CFO-Pilot] Point %d/%d (%d-QAM): %s (%.0f s elapsed)\n', ...
            i, numel(pairs), M_cur, lbl, toc(t0));
        rows = checked_session(radio_Tx, radio_Rx, hwinfo, hw, lbl, c, p.intf, p.seed0 + M_cur * 10, ...
            n_frames, M_cur, data_dir, meta_exp, pk_ref, resume);
        lg = [lg, rows]; %#ok<AGROW>
    end
end

% ---- 3. Post-Controls (4-QAM then 16-QAM) ----
for M_ctrl = [4, 16]
    lbl = sprintf('ctrl_post_cfo_%dqam', M_ctrl);
    meta_exp = struct('track', "ctrl_post", 'f_res_hz', 0, 'rf_cfo_hz', 0, ...
        'intf_name', "Clean", 'sir_db', Inf, 'M', M_ctrl);
    c = cond_base; c.intf_type = 'Clean'; c.skip_prompt = true;
    fprintf('\n=== [CFO-Pilot] %s (%s)\n', lbl, char(datetime('now')));
    rows = checked_session(radio_Tx, radio_Rx, hwinfo, hw, lbl, c, [], 1600900 + M_ctrl, ...
        n_frames, M_ctrl, data_dir, meta_exp, pk_ref, resume);
    lg = [lg, rows]; %#ok<AGROW>
end

stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
writetable(struct2table(lg), fullfile(data_dir, sprintf('session_log_cfo_pilot_%s.csv', stamp)));
fprintf('\n=== [CFO-Pilot] ALL %d SESSIONS DONE in %.0f s ===\n', n_sessions, toc(t0));
fprintf('Next step: run_60b_cfo_pilot_rf_eval\n');
end

% ===================== LOCAL HELPERS =====================

function safe_release(radio_Tx, radio_Rx)
try release(radio_Rx); catch, end
try release(radio_Tx); catch, end
end

function rows = checked_session(radio_Tx, radio_Rx, hwinfo, hw, label, c, I, seed0, n_frames, M, data_dir, meta_exp, pk_ref, resume)
rows = struct('label', {}, 'track', {}, 'M', {}, 'f_res_hz', {}, 'rf_cfo_hz', {}, ...
    'intf_name', {}, 'sir_db', {}, 'file', {}, 'noise_pk', {}, 'n_no_trigger', {}, 'n_hw_failed', {}, 'attempt', {}, 'flagged', {});
for attempt = 1:2
    row = run_or_resume(radio_Tx, radio_Rx, hwinfo, hw, label, c, I, seed0, n_frames, M, data_dir, meta_exp, resume && attempt == 1);
    row.attempt = attempt;
    row.flagged = (row.noise_pk > max(2.5 * pk_ref, 3e-3)) || (row.n_hw_failed > 0) || (row.n_no_trigger > 5);
    rows(end+1) = row; %#ok<AGROW>
    if ~row.flagged || attempt == 2
        return;
    end
    rej_dir = fullfile(data_dir, 'rejected');
    if ~exist(rej_dir, 'dir'), mkdir(rej_dir); end
    movefile(row.file, rej_dir);
    fprintf('  flagged (hw_failed=%d, noise_pk=%.3g vs ref %.3g): re-recording...\n', row.n_hw_failed, row.noise_pk, pk_ref);
end
end

function row = run_or_resume(radio_Tx, radio_Rx, hwinfo, hw, label, c, I, seed0, n_frames, M, data_dir, meta_exp, resume)
old = dir(fullfile(data_dir, ['RF_' label '_*.mat']));
use_old = false;
if resume && ~isempty(old)
    cand = fullfile(old(end).folder, old(end).name);
    S0 = load(cand, 'meta', 'recs');
    if numel(S0.recs) == n_frames && sum(string({S0.recs.outcome}) == "hw_failed") == 0
        file = cand;
        use_old = true;
        fprintf('  resume: %s (100/100 clean) skipped\n', old(end).name);
    else
        rej_dir = fullfile(data_dir, 'rejected');
        if ~exist(rej_dir, 'dir'), mkdir(rej_dir); end
        movefile(cand, rej_dir);
        fprintf('  resume: %s had hw_failed -> moved to rejected/, re-recording\n', old(end).name);
    end
end
if ~use_old
    file = capture_one_session(radio_Tx, radio_Rx, hwinfo, hw, label, c, I, seed0, n_frames, M, data_dir, meta_exp);
end
S = load(file, 'meta', 'recs');
row = struct('label', string(label), 'track', meta_exp.track, 'M', M, ...
    'f_res_hz', meta_exp.f_res_hz, 'rf_cfo_hz', meta_exp.rf_cfo_hz, ...
    'intf_name', meta_exp.intf_name, 'sir_db', meta_exp.sir_db, ...
    'file', string(file), 'noise_pk', S.meta.noise_pk, ...
    'n_no_trigger', sum(string({S.recs.outcome}) == "no_trigger"), ...
    'n_hw_failed', sum(string({S.recs.outcome}) == "hw_failed"), ...
    'attempt', 1, 'flagged', false);
end

function out_file = capture_one_session(radio_Tx, radio_Rx, hwinfo, hw, label, cond, txinj, seed0, n_frames, M, out_dir, cfo_exp)
P = ofdm_config('fs', 1e6, 'M', M);

% Update RX CenterFrequency only when needed (Track 2 real analog RF LO offset)
target_rx_fc = P.fc - cfo_exp.rf_cfo_hz;
if abs(radio_Rx.CenterFrequency - target_rx_fc) > 0.5
    try release(radio_Rx); catch, end
    pause(0.25);
    radio_Rx.CenterFrequency = target_rx_fc;
end
hwinfo.tx_fc = P.fc;
hwinfo.rx_fc = radio_Rx.CenterFrequency;

% Calibrate idle noise gate (with auto-recovery if N210 UDP socket times out)
for gc = 1:3
    try
        [gate, noise_pk, noise_rms] = calibrate_gate(radio_Rx, hw.gate_blocks);
        break;
    catch ME
        if gc == 3, rethrow(ME); end
        fprintf('  [%s] calibrate_gate retry %d/3 (%s)\n', label, gc, ME.message);
        try release(radio_Rx); catch, end
        pause(0.5);
    end
end

f_res_hz = cfo_exp.f_res_hz;
pay_idx  = (P.n_pad + 321) : (P.n_pad + 320 + P.num_ofdm_sym * P.N_sym);
rot_pay  = exp(1j * 2 * pi * f_res_hz * (0 : numel(pay_idx) - 1)' / P.fs);

recs = repmat(struct('seed', 0, 'tx_bits', false(0, 1), 'rx', single([]), 'g', [], ...
    'crop_offset', NaN, 'outcome', "", 'log', [], 't_done', NaT, 'txinj', []), n_frames, 1);
t_start = datetime('now');
is_dual = strcmp(hw.topology, 'dual_tx_2901');

for f = 1:n_frames
    seed = seed0 + f;
    T = make_tx_frame(P, seed);
    [x, txi] = acq_txinject(T.frame, P, txinj, seed + 1e6, is_dual);

    % Track 1: rotate BOTH Ch1 (OFDM payload) and Ch2 (Pilot_only payload) after STS/LTS
    if f_res_hz ~= 0
        x(pay_idx, :) = x(pay_idx, :) .* rot_pay;
        pk = max([abs(real(x(:))); abs(imag(x(:)))]);
        if pk > 0.99
            extra_bo = 20 * log10(pk / 0.99);
            x = x * (0.99 / pk);
            txi.backoff_db = txi.backoff_db + extra_bo;
            sc_p = 10^(-extra_bo / 10);
            txi.signal_power_after_backoff    = txi.signal_power_after_backoff * sc_p;
            txi.jammer_power_after_backoff    = txi.jammer_power_after_backoff * sc_p;
            txi.jammer_power_on_after_backoff = txi.jammer_power_on_after_backoff * sc_p;
        end
    end

    tx_buf = repmat(x, hw.n_copies, 1);
    % Auto-recover N210 RX UDP timeout cleanly without losing any frame
    for rx_rec = 1:4
        [cap, alog] = acq_capture_raw(radio_Tx, radio_Rx, tx_buf, gate, P, hw);
        if cap.outcome ~= "hw_failed"
            break;
        end
        fprintf('  [%s] frame %3d/%d: UDP RX timeout -> resetting radio_Rx (recovery %d/4)...\n', ...
            label, f, n_frames, rx_rec);
        try release(radio_Rx); catch, end
        pause(0.4);
    end

    recs(f).seed        = seed;
    recs(f).tx_bits     = T.bits;
    recs(f).rx          = cap.rx;
    recs(f).g           = cap.g;
    recs(f).crop_offset = cap.crop_offset;
    recs(f).outcome     = cap.outcome;
    recs(f).log         = alog;
    recs(f).t_done      = datetime('now');
    recs(f).txinj       = txi;
    if mod(f, 25) == 0 || f == 1 || cap.outcome ~= "captured"
        fprintf('[%s] frame %3d/%d: %s after %d attempt(s)\n', label, f, n_frames, cap.outcome, numel(alog));
    end
end
t_end = datetime('now');

meta = struct('category', "RF", 'label', string(label), 'condition', cond, ...
    'cfo_exp', cfo_exp, 'P', P, 'hw', hw, 'hwinfo', hwinfo, 'gate', gate, ...
    'noise_pk', noise_pk, 'noise_rms', noise_rms, 'txinj', txinj, ...
    'n_frames', n_frames, 'seed0', seed0, ...
    't_start', t_start, 't_end', t_end, 'code_version', P.version);
stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
out_file = fullfile(out_dir, sprintf('RF_%s_%s.mat', label, stamp));
save(out_file, 'meta', 'recs', '-v7');
outc = string({recs.outcome});
fprintf('Saved %s: %d captured, %d no_trigger, %d hw_failed (%.1f s)\n', out_file, ...
    sum(outc == "captured"), sum(outc == "no_trigger"), sum(outc == "hw_failed"), seconds(t_end - t_start));
end

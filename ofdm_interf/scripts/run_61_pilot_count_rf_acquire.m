function run_61_pilot_count_rf_acquire(resume, dry_run, skip_prompt)
% RUN_61_PILOT_COUNT_RF_ACQUIRE: Real USRP-2901 (Dual-TX) -> USRP-2920 (RX, 905 MHz) OTA
% experiment testing K = 1, 2, 3, 4 jammed pilots at fixed residual CFO f_res = 150 Hz
% (432 deg/frame), for both 4-QAM and 16-QAM back-to-back.
%
% Two complementary power-allocation groups (total 20 sessions, ~8-9 min):
%   Controls (4 sessions): ctrl_pre & ctrl_post (Clean, K=0, f_res=150 Hz) for 4-QAM & 16-QAM
%   Group A ('eq_total', 8 sessions): Fixed TOTAL jammer power (SIR = +10.0 dB) split across K pilots
%   Group B ('eq_per_pilot', 8 sessions): Fixed PER-PILOT jammer power anchored at K=4 -> SIR = +8.0 dB
%       (K=1: +14.02 dB, K=2: +11.01 dB, K=3: +9.25 dB, K=4: +8.00 dB)
%
% Pilot subsets (from 802.11a pilots [-21, -7, +7, +21]):
%   K=1: [-7]
%   K=2: [-7, +7]
%   K=3: [-21, -7, +7]
%   K=4: [-21, -7, +7, +21]
%
% Safety defaults: resume = false, dry_run = true, skip_prompt = false.
if nargin < 1 || isempty(resume),      resume = false; end
if nargin < 2 || isempty(dry_run),     dry_run = true; end
if nargin < 3 || isempty(skip_prompt), skip_prompt = false; end

root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = exp_data_dir('pilot_count_1to4');

n_frames = 100;
f_res_hz = 150;
hw = acq_default_hw(struct('tx_gain', 30, 'rx_gain', 20, 'topology', 'dual_tx_2901'));
cond_base = struct('distance_m', NaN, 'link', 'antenna', ...
    'intf_type', 'Pilot_count', 'injection', 'dual_tx', 'rf_approved', true);

P4 = ofdm_config('M', 4);
pilot_subsets = {
    [-7]
    [-7, 7]
    [-21, -7, 7]
    [-21, -7, 7, 21]
};

pairs = struct('group', {}, 'K', {}, 'pilot_subc', {}, 'sir_db', {}, 'intf', {}, 'seed0', {});
sd = 1700000;

% Group A: Equal Total Power (SIR = +10.0 dB across K = 1..4)
for K = 1:4
    sd = sd + 1000;
    subc = pilot_subsets{K};
    d_mask = zeros(P4.N_fft, 1);
    d_mask(subc + P4.N_fft/2 + 1) = 1;
    I_cur = struct('type', 'arbitrary', 'mask', d_mask, 'sir_db', 10.0);
    pairs(end+1) = struct('group', "eq_total", 'K', K, 'pilot_subc', subc, ...
        'sir_db', 10.0, 'intf', I_cur, 'seed0', sd); %#ok<AGROW>
end

% Group B: Equal Per-Pilot Power (anchored at K=4 -> SIR = +8.0 dB)
sir_anchor_k4 = 8.0;
for K = 1:4
    sd = sd + 1000;
    subc = pilot_subsets{K};
    d_mask = zeros(P4.N_fft, 1);
    d_mask(subc + P4.N_fft/2 + 1) = 1;
    sir_k = sir_anchor_k4 + 10 * log10(4 / K);
    I_cur = struct('type', 'arbitrary', 'mask', d_mask, 'sir_db', sir_k);
    pairs(end+1) = struct('group', "eq_per_pilot", 'K', K, 'pilot_subc', subc, ...
        'sir_db', sir_k, 'intf', I_cur, 'seed0', sd); %#ok<AGROW>
end

% Deterministic randomized order across K & groups to prevent temporal drift bias
pairs = pairs(randperm(RandStream('mt19937ar', 'Seed', 611), numel(pairs)));

n_sessions = 4 + 2 * numel(pairs);
fprintf('\n=== Pilot-Count (K=1..4) OTA Experiment @ f_res = %g Hz (4-QAM & 16-QAM B2B) ===\n', f_res_hz);
fprintf('Total: %d paired points (%d sessions) + 4 clean controls = %d sessions (~%.1f min)\n', ...
    numel(pairs), 2 * numel(pairs), n_sessions, n_sessions * 24 / 60);
fprintf('  [PRE ] ctrl_pre_pc_4qam & ctrl_pre_pc_16qam  (K=0 Clean, f_res=%g Hz)\n', f_res_hz);
for i = 1:numel(pairs)
    p = pairs(i);
    fprintf('  [%2d/%2d] %-12s | K=%d | pilots=%-16s | SIR=%+6.2f dB -> 4-QAM then 16-QAM\n', ...
        i, numel(pairs), p.group, p.K, mat2str(p.pilot_subc), p.sir_db);
end
fprintf('  [POST] ctrl_post_pc_4qam & ctrl_post_pc_16qam (K=0 Clean, f_res=%g Hz)\n', f_res_hz);
fprintf('Output folder: %s\n', data_dir);

if dry_run
    fprintf('dry_run = true: nothing transmitted.\n');
    return;
end
if ~exist(data_dir, 'dir'), mkdir(data_dir); end

if ~skip_prompt
    ans_str = input('Type YES to start 905 MHz Dual-TX acquisition: ', 's');
    if ~strcmpi(strtrim(ans_str), 'YES')
        fprintf('Aborted by operator.\n');
        return;
    end
end

% Initialize BOTH USRPs ONCE + TX DMA / RX buffer warmup (prevents cold-start frame 1/2 drop)
fprintf('\nInitializing USRP-2901 (Dual-TX) + USRP-2920 (RX) once for all %d sessions...\n', n_sessions);
[radio_Tx, radio_Rx, hwinfo] = acq_init_radios(P4, hw);
cleanupObj = onCleanup(@() safe_release(radio_Tx, radio_Rx)); %#ok<NASGU>

fprintf('Warming up USRP-2901 TX + flushing USRP-2920 RX buffer...\n');
T_warm = make_tx_frame(P4, 1700001);
x_warm = repmat([T_warm.frame, zeros(size(T_warm.frame))], hw.n_copies, 1);
for w = 1:2, step(radio_Tx, x_warm); end
pause(0.35);
try
    for w = 1:15, step(radio_Rx); end
catch
    try release(radio_Rx); catch, end
    pause(0.4);
end

t0 = tic;
lg = struct('label', {}, 'group', {}, 'M', {}, 'K', {}, 'f_res_hz', {}, ...
    'sir_db', {}, 'file', {}, 'noise_pk', {}, 'n_no_trigger', {}, 'n_hw_failed', {}, 'attempt', {}, 'flagged', {});

% ---- 1. Pre-Controls (Clean @ f_res = 150 Hz, 4-QAM & 16-QAM) ----
pk_ref = NaN;
for M_ctrl = [4, 16]
    lbl = sprintf('ctrl_pre_pc_%dqam', M_ctrl);
    meta_exp = struct('group', "ctrl_pre", 'K', 0, 'pilot_subc', [], ...
        'f_res_hz', f_res_hz, 'sir_db', Inf, 'M', M_ctrl);
    c = cond_base; c.intf_type = 'Clean'; c.skip_prompt = true;
    fprintf('\n=== [PilotCount] %s (%s)\n', lbl, char(datetime('now')));
    row = run_or_resume(radio_Tx, radio_Rx, hwinfo, hw, lbl, c, [], 1700100 + M_ctrl, ...
        n_frames, M_ctrl, data_dir, meta_exp, resume);
    chk = eval_process_rf(char(row.file), {'practical'});
    s_rate = chk(1).A.sync_rate;
    mer_v  = chk(1).A.mer_db;
    fprintf('  pre-check (%d-QAM): hw_failed=%d | noise_pk=%.3g | no_trigger=%d | sync=%.2f | MER=%.2f dB\n', ...
        M_ctrl, row.n_hw_failed, row.noise_pk, row.n_no_trigger, s_rate, mer_v);
    if row.n_hw_failed > 0 || row.n_no_trigger > 2 || row.noise_pk > 3e-3 || s_rate < 0.98 || ~(isfinite(mer_v) && mer_v >= 20)
        rej_dir = fullfile(data_dir, 'rejected');
        if ~exist(rej_dir, 'dir'), mkdir(rej_dir); end
        movefile(row.file, rej_dir);
        error('run_61_pilot_count_rf_acquire:noisyPre', ...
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
        lbl = sprintf('pc_%s_K%d_sir%.2f_fres%g_%dqam', ...
            p.group, p.K, p.sir_db, f_res_hz, M_cur);
        lbl = strrep(lbl, '.', 'p');
        meta_exp = struct('group', p.group, 'K', p.K, 'pilot_subc', p.pilot_subc, ...
            'f_res_hz', f_res_hz, 'sir_db', p.sir_db, 'M', M_cur);
        c = cond_base; c.intf_type = sprintf('Pilot_K%d', p.K); c.skip_prompt = true;
        fprintf('\n=== [PilotCount] Point %d/%d (%d-QAM): %s (%.0f s elapsed)\n', ...
            i, numel(pairs), M_cur, lbl, toc(t0));
        rows = checked_session(radio_Tx, radio_Rx, hwinfo, hw, lbl, c, p.intf, p.seed0 + M_cur * 10, ...
            n_frames, M_cur, data_dir, meta_exp, pk_ref, resume);
        lg = [lg, rows]; %#ok<AGROW>
    end
end

% ---- 3. Post-Controls (Clean @ f_res = 150 Hz, 4-QAM & 16-QAM) ----
for M_ctrl = [4, 16]
    lbl = sprintf('ctrl_post_pc_%dqam', M_ctrl);
    meta_exp = struct('group', "ctrl_post", 'K', 0, 'pilot_subc', [], ...
        'f_res_hz', f_res_hz, 'sir_db', Inf, 'M', M_ctrl);
    c = cond_base; c.intf_type = 'Clean'; c.skip_prompt = true;
    fprintf('\n=== [PilotCount] %s (%s)\n', lbl, char(datetime('now')));
    rows = checked_session(radio_Tx, radio_Rx, hwinfo, hw, lbl, c, [], 1700900 + M_ctrl, ...
        n_frames, M_ctrl, data_dir, meta_exp, pk_ref, resume);
    lg = [lg, rows]; %#ok<AGROW>
end

stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
writetable(struct2table(lg), fullfile(data_dir, sprintf('session_log_pilot_count_%s.csv', stamp)));
fprintf('\n=== [PilotCount] ALL %d SESSIONS DONE in %.0f s ===\n', n_sessions, toc(t0));
fprintf('Next step: run_61b_pilot_count_rf_eval\n');
end

% ===================== LOCAL HELPERS =====================

function safe_release(radio_Tx, radio_Rx)
try release(radio_Rx); catch, end
try release(radio_Tx); catch, end
end

function rows = checked_session(radio_Tx, radio_Rx, hwinfo, hw, label, c, I, seed0, n_frames, M, data_dir, meta_exp, pk_ref, resume)
rows = struct('label', {}, 'group', {}, 'M', {}, 'K', {}, 'f_res_hz', {}, ...
    'sir_db', {}, 'file', {}, 'noise_pk', {}, 'n_no_trigger', {}, 'n_hw_failed', {}, 'attempt', {}, 'flagged', {});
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
    fprintf('  flagged (hw_failed=%d, no_trig=%d, noise_pk=%.3g vs ref %.3g): re-recording...\n', ...
        row.n_hw_failed, row.n_no_trigger, row.noise_pk, pk_ref);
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
row = struct('label', string(label), 'group', meta_exp.group, 'M', M, ...
    'K', meta_exp.K, 'f_res_hz', meta_exp.f_res_hz, 'sir_db', meta_exp.sir_db, ...
    'file', string(file), 'noise_pk', S.meta.noise_pk, ...
    'n_no_trigger', sum(string({S.recs.outcome}) == "no_trigger"), ...
    'n_hw_failed', sum(string({S.recs.outcome}) == "hw_failed"), ...
    'attempt', 1, 'flagged', false);
end

function out_file = capture_one_session(radio_Tx, radio_Rx, hwinfo, hw, label, cond, txinj, seed0, n_frames, M, out_dir, pilot_exp)
P = ofdm_config('fs', 1e6, 'M', M);
hwinfo.tx_fc = P.fc;
hwinfo.rx_fc = radio_Rx.CenterFrequency;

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

f_res_hz = pilot_exp.f_res_hz;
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

    % Apply fixed payload residual CFO f_res_hz jointly to Ch1 (OFDM) & Ch2 (Pilot jammer)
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
    'pilot_exp', pilot_exp, 'P', P, 'hw', hw, 'hwinfo', hwinfo, 'gate', gate, ...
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

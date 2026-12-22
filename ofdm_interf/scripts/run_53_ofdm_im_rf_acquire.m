function run_53_ofdm_im_rf_acquire(resume, dry_run, skip_prompt)
% RUN_53_OFDM_IM_RF_ACQUIRE: Side-by-side Dual-TX OTA comparison of OFDM-IM (4,3,4-QAM) Interleaved
% vs Classical 4-QAM OFDM at identical data rate (9,600 bits/frame = 2.0 bps/subc) and equal TX power.
% Both waveforms are tested back-to-back for each jamming condition so channel/drift is matched:
%   Clean (Inf), BJ (+5, +10 dB), PBJ_narrow (+5, +10, +15 dB), Pulse 10% (0, +5 dB) -> 16 sessions (~9 min).
% Safety defaults: dry_run = true, skip_prompt = false.
if nargin < 1 || isempty(resume),      resume = false; end
if nargin < 2 || isempty(dry_run),     dry_run = true; end
if nargin < 3 || isempty(skip_prompt), skip_prompt = false; end

root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = exp_data_dir('ofdm_im_4qam');

M = 4;
n_frames = 100;
cond = struct('distance_m', NaN, 'link', 'antenna', ...
    'intf_type', 'none', 'injection', 'dual_tx', 'rf_approved', true);
hw_cfg = struct('tx_gain', 30, 'rx_gain', 20, 'topology', 'dual_tx_2901');
P = ofdm_config('M', M);
IM = im_config('im_4_3_4qam', 'Interleave', true);

S_bj = bjpbj_scenarios(P, false);
S_pu = pulse_scenarios(P);

conds = {
    'Clean',      [],           Inf,  1530000
    'BJ',         S_bj(1).intf,   0,  1531000
    'BJ',         S_bj(1).intf,   5,  1531200
    'BJ',         S_bj(1).intf,  10,  1531400
    'BJ',         S_bj(1).intf,  15,  1531600
    'BJ',         S_bj(1).intf,  20,  1531800
    'BJ',         S_bj(1).intf,  25,  1532000
    'PBJ_narrow', S_bj(2).intf,   0,  1533000
    'PBJ_narrow', S_bj(2).intf,   5,  1533200
    'PBJ_narrow', S_bj(2).intf,  10,  1533400
    'PBJ_narrow', S_bj(2).intf,  15,  1533600
    'PBJ_narrow', S_bj(2).intf,  20,  1533800
    'PBJ_narrow', S_bj(2).intf,  25,  1534000
    'Pulse',      S_pu(1).intf, -10,  1535000
    'Pulse',      S_pu(1).intf,  -5,  1535200
    'Pulse',      S_pu(1).intf,   0,  1535400
    'Pulse',      S_pu(1).intf,   5,  1535600
    'Pulse',      S_pu(1).intf,  10,  1535800
    'Pulse',      S_pu(1).intf,  15,  1536000
    'Pulse',      S_pu(1).intf,  20,  1536200
    'Pulse',      S_pu(1).intf,  25,  1536400
};

fprintf('\nOFDM-IM (4,3,4-QAM Interleaved) vs Classical 4-QAM OTA Plan: %d pairs = %d sessions (~%.1f min)\n', ...
    size(conds, 1), 2 * size(conds, 1), 2 * size(conds, 1) * 34 / 60);
for i = 1:size(conds, 1)
    fprintf('  %d  %-11s SIR=%+4g dB  (Classical 4-QAM  &  OFDM-IM Interleaved)\n', i, conds{i, 1}, conds{i, 3});
end
if dry_run
    disp('dry_run = true: nothing transmitted.');
    return;
end
if ~exist(data_dir, 'dir'), mkdir(data_dir); end

t0 = tic;
lg = struct('label', {}, 'scheme', {}, 'intf_type', {}, 'sir_db', {}, 'file', {}, 'noise_pk', {}, 'n_no_trigger', {});
for i = 1:size(conds, 1)
    nm = conds{i, 1};
    I = conds{i, 2};
    sir_v = conds{i, 3};
    sd0 = conds{i, 4};
    if ~isempty(I), I.sir_db = sir_v; end
    c = cond;
    c.intf_type = nm;
    c.skip_prompt = skip_prompt;
    if isfinite(sir_v), stag = sprintf('sir%+g', sir_v); else, stag = 'clean'; end

    % 1) Classical 4-QAM OFDM
    lbl_of = sprintf('ofdm4qam_%s_%s', nm, stag);
    fprintf('=== [OFDM-IM OTA] %d/%d Classical: %s (%s, %.0f s)\n', i, size(conds, 1), lbl_of, char(datetime('now')), toc(t0));
    f_of = run_one_waveform(lbl_of, P, [], c, I, sd0, n_frames, hw_cfg, data_dir, resume);
    lg(end+1) = make_log(lbl_of, 'OFDM_4QAM', nm, sir_v, f_of); %#ok<AGROW>

    % 2) OFDM-IM (4,3,4-QAM) Interleaved
    lbl_im = sprintf('ofdmim43i_%s_%s', nm, stag);
    fprintf('=== [OFDM-IM OTA] %d/%d OFDM-IM  : %s (%s, %.0f s)\n', i, size(conds, 1), lbl_im, char(datetime('now')), toc(t0));
    f_im = run_one_waveform(lbl_im, P, IM, c, I, sd0, n_frames, hw_cfg, data_dir, resume);
    lg(end+1) = make_log(lbl_im, 'OFDM_IM_4_3_interl', nm, sir_v, f_im); %#ok<AGROW>
end

stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
writetable(struct2table(lg), fullfile(data_dir, sprintf('session_log_ofdm_im_%s.csv', stamp)));
fprintf('=== [OFDM-IM OTA] ALL %d SESSIONS DONE in %.0f s ===\n', numel(lg), toc(t0));
end

function file = run_one_waveform(label, P, IM, c, I, seed0, n_frames, hw_cfg, data_dir, resume)
old = dir(fullfile(data_dir, ['RF_' label '_*.mat']));
if resume && ~isempty(old)
    file = fullfile(old(end).folder, old(end).name);
    fprintf('  resume: %s already captured, skipped\n', old(end).name);
    return;
end
for tries = 1:4
    try
        if isempty(IM)
            file = acq_session(struct('label', label, 'condition', c, 'n_frames', n_frames, 'seed0', seed0, ...
                'M', P.M, 'hw', hw_cfg, 'out_dir', data_dir, 'txinj', I));
        else
            file = acq_im_session(label, P, IM, c, I, seed0, n_frames, hw_cfg, data_dir);
        end
        return;
    catch ME
        if tries == 4 || ~contains(ME.message, 'not found by findsdru')
            rethrow(ME);
        end
        fprintf('  %s: B210 not found, retrying in 15 s (try %d/4)\n', label, tries);
        pause(15);
    end
end
end

function out_file = acq_im_session(label, P, IM, cond, txinj, seed0, n_frames, hw_in, out_dir)
% Same Dual-TX capture loop as acq_session.m, but transmitting im_build_frame(P, IM, seed).
hw = acq_default_hw(hw_in);
if ~isempty(txinj) && ~strcmpi(txinj.type, 'none')
    acq_confirm_rf(struct('label', label, 'condition', cond, 'txinj', txinj, 'hw', hw));
end
[radio_Tx, radio_Rx, hwinfo] = acq_init_radios(P, hw);
cleanup = onCleanup(@() safe_release(radio_Tx, radio_Rx)); %#ok<NASGU>

[gate, noise_pk, noise_rms] = calibrate_gate(radio_Rx, hw.gate_blocks);
recs = repmat(struct('seed', 0, 'tx_bits', false(0, 1), 'rx', single([]), 'g', [], ...
    'crop_offset', NaN, 'outcome', "", 'log', [], 't_done', NaT, 'txinj', []), n_frames, 1);
t_start = datetime('now');
is_dual = strcmp(hw.topology, 'dual_tx_2901');
for f = 1:n_frames
    seed = seed0 + f;
    T = im_build_frame(P, IM, seed);
    [x, txi] = acq_txinject(T.frame, P, txinj, seed + 1e6, is_dual);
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
    fprintf('[%s] frame %3d/%d: %s after %d attempt(s)\n', label, f, n_frames, cap.outcome, numel(alog));
end
t_end = datetime('now');
clear cleanup;

meta = struct('category', "RF", 'label', string(label), 'condition', cond, ...
    'P', P, 'IM', IM, 'hw', hw, 'hwinfo', hwinfo, 'gate', gate, 'noise_pk', noise_pk, 'noise_rms', noise_rms, ...
    'txinj', txinj, 'n_frames', n_frames, 'seed0', seed0, ...
    't_start', t_start, 't_end', t_end, 'code_version', P.version);
stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
out_file = fullfile(out_dir, sprintf('RF_%s_%s.mat', label, stamp));
save(out_file, 'meta', 'recs', '-v7');
outc = string({recs.outcome});
fprintf('Saved %s: %d captured, %d no_trigger, %d hw_failed (%.1f s)\n', out_file, ...
    sum(outc == "captured"), sum(outc == "no_trigger"), sum(outc == "hw_failed"), seconds(t_end - t_start));
end

function safe_release(a, b)
try release(a); catch, end
try release(b); catch, end
end

function row = make_log(lbl, sch, nm, sir_v, file)
Sx = load(file, 'meta', 'recs');
row = struct('label', string(lbl), 'scheme', string(sch), 'intf_type', string(nm), ...
    'sir_db', sir_v, 'file', string(file), 'noise_pk', Sx.meta.noise_pk, ...
    'n_no_trigger', sum(string({Sx.recs.outcome}) == "no_trigger"));
end

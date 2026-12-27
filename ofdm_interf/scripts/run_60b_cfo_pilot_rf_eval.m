function T = run_60b_cfo_pilot_rf_eval(data_dir, out_dir)
% RUN_60B_CFO_PILOT_RF_EVAL: Offline evaluation & plotting for Artificial CFO + Pilot_only
% back-to-back 4-QAM & 16-QAM USRP OTA captures (from run_60_cfo_pilot_rf_acquire).
%
% Evaluates every capture with BOTH:
%   1) Standard Lab 5 receiver (Pilot CPE tracking ON)
%   2) Ablation control on the exact same IQ (Pilot CPE tracking OFF, cpe = 0)
% Plus G4 SHA-256 bit-exact replay check, Pre/Post Clean Control drift audit, CSV summary,
% and 3 publication-ready figures:
%   01_OTA_ResidualCFO_Pilot_4vs16_BER.png      (4-QAM vs 16-QAM phase-margin cliff)
%   02_OTA_RF_LO_CFO_Sweep_0to35kHz.png         (Hardware LO CFO sweep + +-31.25 kHz wrap wall)
%   03_OTA_Anatomy_Constellation_and_CPE_150Hz.png (Constellation & CPE trajectory @ 150 Hz)
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
if nargin < 1 || isempty(data_dir), data_dir = exp_data_dir('cfo_pilot_4vs16'); end
if nargin < 2 || isempty(out_dir),  out_dir  = exp_results_dir('cfo_pilot_4vs16'); end
fig_dir = fullfile(out_dir, 'figures');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end

files = dir(fullfile(data_dir, 'RF_*.mat'));
if isempty(files)
    error('run_60b_cfo_pilot_rf_eval: no RF_*.mat files found in %s.', data_dir);
end

rows = struct('file', {}, 'track', {}, 'M', {}, 'f_res_hz', {}, 'rf_cfo_hz', {}, ...
    'intf_name', {}, 'sir_db', {}, 'n_frames', {}, 'n_kept', {}, 'sync_rate', {}, ...
    'ber_on', {}, 'ber_on_lo', {}, 'ber_on_hi', {}, 'fer_on', {}, 'mer_on_db', {}, ...
    'ber_off', {}, 'fer_off', {}, 'mer_off_db', {}, ...
    'cfo_est_mean_hz', {}, 'cfo_est_std_hz', {}, 'cpe_rmse_deg', {}, ...
    'backoff_db_max', {}, 'replay_ok', {}, 'sha256', {});

anatomy = struct();   % Save 1 representative frame for 4-QAM & 16-QAM at f_res = 150 Hz

for i = 1:numel(files)
    fpath = fullfile(files(i).folder, files(i).name);
    Sx = load(fpath, 'meta', 'recs');
    meta = Sx.meta;
    recs = Sx.recs;
    P = meta.P;
    ce = meta.cfo_exp;

    [r1, rep_fr] = eval_one_cfo_file(recs, P, ce);
    r2 = eval_one_cfo_file(recs, P, ce);   % G4 deterministic bit-exact replay check
    same = isequaln(r1.ber_on, r2.ber_on) && isequaln(r1.fer_on, r2.fer_on) && ...
           isequaln(r1.sync_rate, r2.sync_rate) && isequaln(r1.mer_on_db, r2.mer_on_db);
    oc = string({recs.outcome});
    ledger_ok = sum(oc == "captured") + sum(oc == "no_trigger") + sum(oc == "hw_failed") == numel(recs);

    bo = zeros(numel(recs), 1);
    for k = 1:numel(recs)
        if ~isempty(recs(k).txinj) && isfield(recs(k).txinj, 'backoff_db')
            bo(k) = recs(k).txinj.backoff_db;
        end
    end

    rows(i) = struct( ...
        'file', string(files(i).name), 'track', string(ce.track), 'M', double(ce.M), ...
        'f_res_hz', double(ce.f_res_hz), 'rf_cfo_hz', double(ce.rf_cfo_hz), ...
        'intf_name', string(ce.intf_name), 'sir_db', double(ce.sir_db), ...
        'n_frames', r1.n_frames, 'n_kept', r1.n_kept, 'sync_rate', r1.sync_rate, ...
        'ber_on', r1.ber_on, 'ber_on_lo', r1.ber_on_lo, 'ber_on_hi', r1.ber_on_hi, ...
        'fer_on', r1.fer_on, 'mer_on_db', r1.mer_on_db, ...
        'ber_off', r1.ber_off, 'fer_off', r1.fer_off, 'mer_off_db', r1.mer_off_db, ...
        'cfo_est_mean_hz', r1.cfo_est_mean_hz, 'cfo_est_std_hz', r1.cfo_est_std_hz, ...
        'cpe_rmse_deg', r1.cpe_rmse_deg, 'backoff_db_max', max(bo), ...
        'replay_ok', logical(same && ledger_ok), 'sha256', string(hash_file(fpath)));

    % Keep representative anatomy frame for f_res = 150 Hz (Clean & Pilot_only +10 dB)
    if ce.f_res_hz == 150 && ~isempty(rep_fr)
        if strcmpi(ce.intf_name, 'Clean')
            key = sprintf('clean_%dqam', ce.M);
            anatomy.(key) = rep_fr;
        elseif strcmpi(ce.intf_name, 'Pilot_only') && ce.sir_db == 10
            key = sprintf('pilot10_%dqam', ce.M);
            anatomy.(key) = rep_fr;
        end
    end
end

T = struct2table(rows);
T = sortrows(T, {'track', 'M', 'f_res_hz', 'rf_cfo_hz', 'intf_name', 'sir_db'});
writetable(T, fullfile(out_dir, 'cfo_pilot_summary.csv'));
Tchk = T(:, {'file', 'sha256', 'replay_ok'});
day_str = char(datetime('now', 'Format', 'yyyyMMdd'));
writetable(Tchk, fullfile(out_dir, sprintf('capture_checksums_cfo_pilot_%s.csv', day_str)));

% ---- Print Control Stability & G4 Report ----
fprintf('\n=== CFO + Pilot_only Offline Evaluation Summary (%d sessions) ===\n', height(T));
fprintf('G4 bit-exact replay PASS: %d / %d\n', sum(T.replay_ok), height(T));
for M_v = [4, 16]
    tc = T((T.track == "ctrl_pre" | T.track == "ctrl_post") & T.M == M_v, :);
    if height(tc) >= 2
        sp = max(tc.mer_on_db) - min(tc.mer_on_db);
        fprintf('Control %2d-QAM: MER = [%.2f, %.2f] dB (spread %.2f dB -> %s) | base CFO = %.1f Hz\n', ...
            M_v, min(tc.mer_on_db), max(tc.mer_on_db), sp, ternary(sp <= 1.0, 'PASS', 'CHECK'), mean(tc.cfo_est_mean_hz));
    end
end
disp(T(:, {'track', 'M', 'f_res_hz', 'rf_cfo_hz', 'intf_name', 'sir_db', 'sync_rate', 'ber_on', 'ber_off', 'fer_on', 'mer_on_db'}));

% ---- Plot 1: Residual CFO x Pilot_only (4-QAM vs 16-QAM) ----
plot_track1_ber(T, fullfile(fig_dir, '01_OTA_ResidualCFO_Pilot_4vs16_BER.png'));

% ---- Plot 2: Real RF LO CFO Sweep (0 - 35 kHz) ----
plot_track2_rfcfo(T, fullfile(fig_dir, '02_OTA_RF_LO_CFO_Sweep_0to35kHz.png'));

% ---- Plot 3: Constellation & CPE Trajectory Anatomy @ f_res = 150 Hz ----
plot_anatomy_150hz(anatomy, fullfile(fig_dir, '03_OTA_Anatomy_Constellation_and_CPE_150Hz.png'));

fprintf('Saved CSV & figures to %s\n', out_dir);
end

% ===================== OFFLINE EVALUATION KERNEL =====================

function [R, rep_fr] = eval_one_cfo_file(recs, P, ce)
n_tot = numel(recs);
oc = string({recs.outcome});
keep = (oc ~= "hw_failed");
recs_k = recs(keep);
nk = numel(recs_k);

n_sync = 0;
bits_on = 0;  err_on = 0;  fe_on = 0;
bits_off = 0; err_off = 0; fe_off = 0;
evms_on = []; evms_off = []; cfos = []; cpe_rmses = [];
sync_idx = []; sync_ber = []; sync_mer = []; sync_cpe_rmse = [];
rep_fr = [];

t_sym = (0 : P.num_ofdm_sym - 1)' * P.N_sym / P.fs;
true_phase_rad = 2 * pi * ce.f_res_hz * t_sym;   % Linear phase ramp across 100 symbols

for f = 1:nk
    rk = recs_k(f);
    if rk.outcome ~= "captured"
        fe_on = fe_on + 1;
        fe_off = fe_off + 1;
        continue;
    end
    S = rx_sync(double(rk.rx(:)), rk.g, P);
    if ~S.sync_ok
        fe_on = fe_on + 1;
        fe_off = fe_off + 1;
        continue;
    end
    n_sync = n_sync + 1;
    D = rx_demod_frame(double(rk.rx(:)), S.start, P);

    tx_bits = logical(rk.tx_bits(:));
    tx_sym = reshape(qammod(double(tx_bits), P.M, 'InputType', 'bit', 'UnitAveragePower', true), ...
        numel(P.data_idx), P.num_ofdm_sym);

    % 1) Pilot Tracking ON (standard rx_demod_frame output)
    e_on = sum(D.rx_bits(:) ~= tx_bits);
    bits_on = bits_on + numel(tx_bits);
    err_on  = err_on + e_on;
    fe_on   = fe_on + double(e_on > 0);
    evms_on(end+1) = sqrt(mean(abs(D.rx_data_pt(:) - tx_sym(:)).^2)); %#ok<AGROW>

    % 2) Pilot Tracking OFF ablation (demodulate D.rx_data_eq directly with cpe = 0)
    rx_bits_off = logical(qamdemod(D.rx_data_eq(:), P.M, 'OutputType', 'bit', 'UnitAveragePower', true));
    e_off = sum(rx_bits_off(:) ~= tx_bits);
    bits_off = bits_off + numel(tx_bits);
    err_off  = err_off + e_off;
    fe_off   = fe_off + double(e_off > 0);
    evms_off(end+1) = sqrt(mean(abs(D.rx_data_eq(:) - tx_sym(:)).^2)); %#ok<AGROW>

    cfos(end+1) = D.cfo_est; %#ok<AGROW>
    cpe_unw = unwrap(D.cpe(:)) - unwrap(D.cpe(1));
    cpe_rmses(end+1) = sqrt(mean((cpe_unw - true_phase_rad).^2)) * 180 / pi; %#ok<AGROW>

    sync_idx(end+1)      = f; %#ok<AGROW>
    sync_ber(end+1)      = e_on / numel(tx_bits); %#ok<AGROW>
    sync_mer(end+1)      = -20 * log10(evms_on(end)); %#ok<AGROW>
    sync_cpe_rmse(end+1) = cpe_rmses(end); %#ok<AGROW>
end

% Pick representative median frame for f_res = 150 Hz anatomy plot
if ~isempty(sync_idx) && ce.f_res_hz == 150
    if strcmpi(ce.intf_name, 'Clean')
        [~, pick] = min(abs(sync_cpe_rmse - median(sync_cpe_rmse)));
    else
        [~, pick] = min(abs(sync_mer - median(sync_mer)));
    end
    rk = recs_k(sync_idx(pick));
    S = rx_sync(double(rk.rx(:)), rk.g, P);
    D = rx_demod_frame(double(rk.rx(:)), S.start, P);
    tx_bits = logical(rk.tx_bits(:));
    tx_sym = reshape(qammod(double(tx_bits), P.M, 'InputType', 'bit', 'UnitAveragePower', true), ...
        numel(P.data_idx), P.num_ofdm_sym);
    cpe_unw = unwrap(D.cpe(:)) - unwrap(D.cpe(1));
    e_on = sum(D.rx_bits(:) ~= tx_bits);
    rx_bits_off = logical(qamdemod(D.rx_data_eq(:), P.M, 'OutputType', 'bit', 'UnitAveragePower', true));
    e_off = sum(rx_bits_off(:) ~= tx_bits);
    evm_r = sqrt(mean(abs(D.rx_data_pt(:) - tx_sym(:)).^2));
    rep_fr = struct('rx_pt', D.rx_data_pt, 'rx_eq', D.rx_data_eq, 'tx_sym', tx_sym, ...
        'cpe_deg', cpe_unw * 180 / pi, 'true_deg', true_phase_rad * 180 / pi, ...
        'ber_on', e_on / numel(tx_bits), 'ber_off', e_off / numel(tx_bits), ...
        'mer_on_db', -20 * log10(evm_r), 'M', P.M);
end

[ber_lo, ber_hi] = wilson_ci(err_on, bits_on);
R = struct( ...
    'n_frames', n_tot, 'n_kept', nk, ...
    'sync_rate', n_sync / max(nk, 1), ...
    'ber_on', err_on / max(bits_on, 1), 'ber_on_lo', ber_lo, 'ber_on_hi', ber_hi, ...
    'fer_on', fe_on / max(nk, 1), ...
    'mer_on_db', mean_mer(evms_on), ...
    'ber_off', err_off / max(bits_off, 1), ...
    'fer_off', fe_off / max(nk, 1), ...
    'mer_off_db', mean_mer(evms_off), ...
    'cfo_est_mean_hz', mean_or_nan(cfos), 'cfo_est_std_hz', std_or_nan(cfos), ...
    'cpe_rmse_deg', mean_or_nan(cpe_rmses));
if bits_on == 0, R.ber_on = NaN; R.ber_off = NaN; end
end

% ===================== PLOTTING =====================

function plot_track1_ber(T, out_png)
T1 = T(T.track == "track1" | T.track == "ctrl_pre", :);
if isempty(T1), return; end

fig = figure('Color', 'w', 'Position', [80 80 1120 460], 'Visible', 'off');
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
mods = [4, 16];
titles = {'4-QAM (\pm45.0^\circ phase margin)', '16-QAM (\pm11.3^\circ corner phase margin)'};
ber_floor = 1e-6;

for mi = 1:2
    nexttile(mi); hold on; grid on;
    Tm = T1(T1.M == mods(mi), :);
    t_cln = sortrows(Tm(Tm.intf_name == "Clean", :), 'f_res_hz');
    t_p10 = sortrows(Tm(Tm.intf_name == "Pilot_only" & Tm.sir_db == 10, :), 'f_res_hz');
    t_p5  = sortrows(Tm(Tm.intf_name == "Pilot_only" & Tm.sir_db == 5,  :), 'f_res_hz');

    if ~isempty(t_cln)
        y_on  = t_cln.ber_on;  y_on(isnan(y_on))   = 0.5;
        y_off = t_cln.ber_off; y_off(isnan(y_off)) = 0.5;
        plot(t_cln.f_res_hz, max(y_on,  ber_floor), '-o',  'LineWidth', 2.0, 'Color', [0.10 0.55 0.35], 'DisplayName', 'Clean (Pilot ON)');
        plot(t_cln.f_res_hz, max(y_off, ber_floor), '--s', 'LineWidth', 1.8, 'Color', [0.45 0.45 0.45], 'DisplayName', 'Clean (Pilot OFF ablation)');
    end
    if ~isempty(t_p10)
        y10 = t_p10.ber_on; y10(isnan(y10)) = 0.5;
        plot(t_p10.f_res_hz, max(y10, ber_floor), '-^', 'LineWidth', 2.0, 'Color', [0.92 0.45 0.05], 'DisplayName', 'Pilot\_only (+10 dB nom.)');
    end
    if ~isempty(t_p5)
        y5 = t_p5.ber_on; y5(isnan(y5)) = 0.5;
        plot(t_p5.f_res_hz,  max(y5,  ber_floor), '-d', 'LineWidth', 2.0, 'Color', [0.80 0.12 0.12], 'DisplayName', 'Pilot\_only (+5 dB nom.)');
    end
    set(gca, 'YScale', 'log'); ylim([ber_floor 1]);
    xlabel('Injected Payload Residual CFO f_{res} (Hz)');
    ylabel('BER (0 at 10^{-6}, sync fail = 0.5)');
    title(titles{mi});
    legend('Location', 'southeast');
    hold off;
end
sgtitle('USRP Dual-TX OTA: Payload Residual CFO \times Pilot\_only (4-QAM vs 16-QAM)', 'FontWeight', 'bold');
exportgraphics(fig, out_png, 'Resolution', 180);
close(fig);
end

function plot_track2_rfcfo(T, out_png)
T2 = T(T.track == "track2" | T.track == "ctrl_pre" | (T.track == "track1" & T.f_res_hz == 0 & T.intf_name == "Pilot_only" & T.sir_db == 10), :);
if ~any(T2.track == "track2"), return; end

fig = figure('Color', 'w', 'Position', [80 80 1050 620], 'Visible', 'off');
tiledlayout(2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
ber_floor = 1e-6;

% Base hardware LO offset from ctrl_pre
cfo0 = mean(T.cfo_est_mean_hz(T.track == "ctrl_pre"), 'omitnan');
if isnan(cfo0), cfo0 = 0; end

% Top: BER vs RF LO CFO
nexttile(1); hold on; grid on;
styles = {
    4,  "Clean",      '-o',  [0.10 0.55 0.35], '4-QAM Clean'
    16, "Clean",      '--o', [0.10 0.55 0.35], '16-QAM Clean'
    4,  "Pilot_only", '-s',  [0.85 0.20 0.10], '4-QAM Pilot\_only (+10 dB)'
    16, "Pilot_only", '--s', [0.85 0.20 0.10], '16-QAM Pilot\_only (+10 dB)'
};
for si = 1:size(styles, 1)
    Ts = sortrows(T2(T2.M == styles{si, 1} & T2.intf_name == styles{si, 2}, :), 'rf_cfo_hz');
    if ~isempty(Ts)
        y = Ts.ber_on; y(isnan(y)) = 0.5;
        plot(Ts.rf_cfo_hz / 1e3, max(y, ber_floor), styles{si, 3}, 'LineWidth', 1.9, ...
            'Color', styles{si, 4}, 'DisplayName', styles{si, 5});
    end
end
xline(31.25, ':k', 'LineWidth', 1.5, 'Label', 'STS ambiguity +-31.25 kHz', ...
    'LabelVerticalAlignment', 'bottom', 'HandleVisibility', 'off');
set(gca, 'YScale', 'log'); ylim([ber_floor 1]);
ylabel('BER (sync fail = 0.5)');
title('1. BER vs True USRP-2920 RX LO Frequency Offset');
legend('Location', 'northwest');
hold off;

% Bottom: |CFO_est - (cfo0 + rf_cfo)|
nexttile(2); hold on; grid on;
for si = 1:size(styles, 1)
    Ts = sortrows(T2(T2.M == styles{si, 1} & T2.intf_name == styles{si, 2}, :), 'rf_cfo_hz');
    if ~isempty(Ts)
        cfo_err = abs((Ts.cfo_est_mean_hz - cfo0) - Ts.rf_cfo_hz);
        plot(Ts.rf_cfo_hz / 1e3, cfo_err / 1e3, styles{si, 3}, 'LineWidth', 1.9, ...
            'Color', styles{si, 4}, 'DisplayName', styles{si, 5});
    end
end
xline(31.25, ':k', 'LineWidth', 1.5, 'Label', 'Wrap cliff (62.5 kHz jump)', 'HandleVisibility', 'off');
xlabel('Injected Hardware RF LO Offset (kHz)');
ylabel('|CFO Error| (kHz)');
title('2. Receiver CFO Estimation Error vs RF LO Offset');
hold off;

sgtitle('USRP Dual-TX OTA: True Analog RF LO Offset (0 to 35 kHz) \times Pilot\_only', 'FontWeight', 'bold');
exportgraphics(fig, out_png, 'Resolution', 180);
close(fig);
end

function plot_anatomy_150hz(A, out_png)
need = {'clean_4qam', 'pilot10_4qam', 'clean_16qam', 'pilot10_16qam'};
if ~all(isfield(A, need)), return; end

fig = figure('Color', 'w', 'Position', [60 60 1200 680], 'Visible', 'off');
tiledlayout(2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');

draw_const(nexttile(1), A.clean_4qam,   '4-QAM Clean @ f_{res}=150 Hz');
draw_const(nexttile(2), A.pilot10_4qam, '4-QAM Pilot\_only (+10 dB) @ 150 Hz');
draw_cpe(  nexttile(3), A.clean_4qam, A.pilot10_4qam, '4-QAM Pilot CPE Tracking @ 150 Hz');

draw_const(nexttile(4), A.clean_16qam,   '16-QAM Clean @ f_{res}=150 Hz');
draw_const(nexttile(5), A.pilot10_16qam, '16-QAM Pilot\_only (+10 dB) @ 150 Hz');
draw_cpe(  nexttile(6), A.clean_16qam, A.pilot10_16qam, '16-QAM Pilot CPE Tracking @ 150 Hz');

sgtitle('Real USRP OTA Anatomy @ f_{res} = 150 Hz (432^\circ drift/frame): 4-QAM vs 16-QAM', 'FontWeight', 'bold');
exportgraphics(fig, out_png, 'Resolution', 180);
close(fig);
end

function draw_const(ax, fr, ttl)
axes(ax); hold on; grid on;
rx_dec = qamdemod(fr.rx_pt(:), fr.M, 'UnitAveragePower', true);
tx_dec = qamdemod(fr.tx_sym(:), fr.M, 'UnitAveragePower', true);
hi = reshape(rx_dec ~= tx_dec, size(fr.rx_pt));
scatter(real(fr.rx_pt(~hi)), imag(fr.rx_pt(~hi)), 7, [0.15 0.45 0.85], 'filled', 'MarkerFaceAlpha', 0.4);
if any(hi(:))
    scatter(real(fr.rx_pt(hi)), imag(fr.rx_pt(hi)), 10, [0.85 0.18 0.18], 'filled', 'MarkerFaceAlpha', 0.75);
end
pts = qammod((0:fr.M-1)', fr.M, 'UnitAveragePower', true);
plot(real(pts), imag(pts), 'kx', 'MarkerSize', 7, 'LineWidth', 1.6);
axis equal; xlim([-1.8 1.8]); ylim([-1.8 1.8]);
xlabel('I'); ylabel('Q');
title(sprintf('%s\nFrame BER=%.2e | MER=%.1f dB', ttl, fr.ber_on, fr.mer_on_db));
hold off;
end

function draw_cpe(ax, fr_cln, fr_pil, ttl)
axes(ax); hold on; grid on;
sym_idx = 1:numel(fr_cln.true_deg);
plot(sym_idx, fr_cln.true_deg, 'k--', 'LineWidth', 1.6, 'DisplayName', 'Injected 150 Hz ramp (432^\circ)');
plot(sym_idx, fr_cln.cpe_deg,  '-',   'LineWidth', 1.8, 'Color', [0.10 0.55 0.35], 'DisplayName', 'Clean Pilot CPE');
plot(sym_idx, fr_pil.cpe_deg,  '-',   'LineWidth', 1.3, 'Color', [0.85 0.18 0.18], 'DisplayName', 'Pilot\_only CPE (+10 dB)');
xlabel('OFDM Symbol Index'); ylabel('Phase (deg)');
title(ttl); legend('Location', 'northwest');
hold off;
end

% ===================== STATS HELPERS =====================

function [lo, hi] = wilson_ci(k, n)
if n <= 0, lo = NaN; hi = NaN; return; end
z = 1.959964; p = k / n; d = 1 + z^2 / n;
c = (p + z^2 / (2 * n)) / d;
h = z * sqrt((p * (1 - p) + z^2 / (4 * n)) / n) / d;
lo = max(0, c - h); hi = min(1, c + h);
end

function m = mean_mer(evms)
if isempty(evms), m = NaN; else, m = -20 * log10(sqrt(mean(evms.^2))); end
end

function v = mean_or_nan(x)
if isempty(x), v = NaN; else, v = mean(x); end
end

function v = std_or_nan(x)
if numel(x) < 2, v = NaN; else, v = std(x); end
end

function s = ternary(cond, a, b)
if cond, s = a; else, s = b; end
end

function h = hash_file(f)
md = java.security.MessageDigest.getInstance('SHA-256');
fid = fopen(f, 'r'); c = onCleanup(@() fclose(fid)); %#ok<NASGU>
while true
    d = fread(fid, 4 * 2^20, '*uint8');
    if isempty(d), break; end
    md.update(d);
end
h = lower(string(reshape(dec2hex(typecast(md.digest(), 'uint8'), 2)', 1, [])));
end

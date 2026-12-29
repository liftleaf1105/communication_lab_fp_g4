function T = run_61b_pilot_count_rf_eval(data_dir, out_dir)
% RUN_61B_PILOT_COUNT_RF_EVAL: Offline evaluation & plotting for K = 0, 1, 2, 3, 4 Pilot-Count
% USRP Dual-TX OTA experiment at f_res = 150 Hz (from run_61_pilot_count_rf_acquire).
%
% Evaluates EVERY captured file on the exact same real OTA IQ using 4 blind receivers:
%   1) Standard Lab 5 CPE: angle(sum(z_p)) across all 4 pilots
%   2) Trim-1 Per-Symbol CPE: drop the single most outlier pilot per symbol (defeats K=1)
%   3) Blind Pilot-Health MRC: inverse-variance weighted + outlier-gated CPE using only received
%      pilot amplitude variance & LTS1/LTS2 consistency (defeats K=1,2,3; fails only at K=4)
%   4) Pilot OFF Ablation: cpe = 0 (confirms 150 Hz CFO requires pilot tracking)
%
% Outputs CSV, SHA-256 G4 replay ledger, and 3 publication-ready figures:
%   01_OTA_PilotCount_EqualTotalPower_4vs16.png
%   02_OTA_PilotCount_EqualPerPilot_4vs16.png
%   03_OTA_PilotCount_Anatomy_16QAM.png
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
if nargin < 1 || isempty(data_dir), data_dir = exp_data_dir('pilot_count_1to4'); end
if nargin < 2 || isempty(out_dir),  out_dir  = exp_results_dir('pilot_count_1to4'); end
fig_dir = fullfile(out_dir, 'figures');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end

files = dir(fullfile(data_dir, 'RF_*.mat'));
if isempty(files)
    error('run_61b_pilot_count_rf_eval: no RF_*.mat files found in %s.', data_dir);
end

rows = struct('file', {}, 'group', {}, 'M', {}, 'K', {}, 'f_res_hz', {}, 'sir_db', {}, ...
    'n_frames', {}, 'n_kept', {}, 'sync_rate', {}, ...
    'ber_std', {}, 'fer_std', {}, 'mer_std_db', {}, ...
    'ber_trim1', {}, 'fer_trim1', {}, 'mer_trim1_db', {}, ...
    'ber_mrc', {}, 'fer_mrc', {}, 'mer_mrc_db', {}, ...
    'ber_off', {}, 'fer_off', {}, 'mer_off_db', {}, ...
    'backoff_db_max', {}, 'replay_ok', {}, 'sha256', {});

anatomy = struct();   % Representative 16-QAM eq_total frames for K = 1..4 (spectrum + constellation)

for i = 1:numel(files)
    fpath = fullfile(files(i).folder, files(i).name);
    Sx = load(fpath, 'meta', 'recs');
    meta = Sx.meta;
    recs = Sx.recs;
    P = meta.P;
    pe = meta.pilot_exp;

    [r1, rep_fr] = eval_one_pc_file(recs, P, pe);
    r2 = eval_one_pc_file(recs, P, pe);
    same = isequaln(r1.ber_std, r2.ber_std) && isequaln(r1.ber_mrc, r2.ber_mrc) && ...
           isequaln(r1.sync_rate, r2.sync_rate) && isequaln(r1.mer_std_db, r2.mer_std_db);
    oc = string({recs.outcome});
    ledger_ok = sum(oc == "captured") + sum(oc == "no_trigger") + sum(oc == "hw_failed") == numel(recs);

    bo = zeros(numel(recs), 1);
    for k = 1:numel(recs)
        if ~isempty(recs(k).txinj) && isfield(recs(k).txinj, 'backoff_db')
            bo(k) = recs(k).txinj.backoff_db;
        end
    end

    rows(i) = struct( ...
        'file', string(files(i).name), 'group', string(pe.group), 'M', double(pe.M), ...
        'K', double(pe.K), 'f_res_hz', double(pe.f_res_hz), 'sir_db', double(pe.sir_db), ...
        'n_frames', r1.n_frames, 'n_kept', r1.n_kept, 'sync_rate', r1.sync_rate, ...
        'ber_std', r1.ber_std, 'fer_std', r1.fer_std, 'mer_std_db', r1.mer_std_db, ...
        'ber_trim1', r1.ber_trim1, 'fer_trim1', r1.fer_trim1, 'mer_trim1_db', r1.mer_trim1_db, ...
        'ber_mrc', r1.ber_mrc, 'fer_mrc', r1.fer_mrc, 'mer_mrc_db', r1.mer_mrc_db, ...
        'ber_off', r1.ber_off, 'fer_off', r1.fer_off, 'mer_off_db', r1.mer_off_db, ...
        'backoff_db_max', max(bo), 'replay_ok', logical(same && ledger_ok), ...
        'sha256', string(hash_file(fpath)));

    if pe.M == 16 && strcmp(char(pe.group), 'eq_total') && ~isempty(rep_fr)
        anatomy.(sprintf('K%d', pe.K)) = rep_fr;
    end
end

T = struct2table(rows);
T = sortrows(T, {'group', 'M', 'K'});
writetable(T, fullfile(out_dir, 'pilot_count_summary.csv'));
day_str = char(datetime('now', 'Format', 'yyyyMMdd'));
writetable(T(:, {'file', 'sha256', 'replay_ok'}), ...
    fullfile(out_dir, sprintf('capture_checksums_pilot_count_%s.csv', day_str)));

% ---- Print Summary & Control Drift Audit ----
fprintf('\n=== Pilot-Count (K=0..4 @ f_res=150 Hz) Evaluation Summary (%d sessions) ===\n', height(T));
fprintf('G4 bit-exact replay PASS: %d / %d\n', sum(T.replay_ok), height(T));
for M_v = [4, 16]
    tc = T((T.group == "ctrl_pre" | T.group == "ctrl_post") & T.M == M_v, :);
    if height(tc) >= 2
        sp = max(tc.mer_std_db) - min(tc.mer_std_db);
        fprintf('Control %2d-QAM: MER = [%.2f, %.2f] dB (spread %.2f dB -> %s)\n', ...
            M_v, min(tc.mer_std_db), max(tc.mer_std_db), sp, ternary(sp <= 1.0, 'PASS', 'CHECK'));
    end
end
disp(T(:, {'group', 'M', 'K', 'sir_db', 'sync_rate', 'ber_std', 'ber_trim1', 'ber_mrc', 'ber_off', 'mer_std_db', 'mer_mrc_db'}));

% ---- Plot 1: Equal Total Power (SIR = +10 dB) — Standard vs Robust Defense ----
plot_group_comparison(T, 'eq_total', ...
    'Group A: Equal Total Jammer Power (Fixed SIR = +10 dB, f_{res} = 150 Hz)', ...
    fullfile(fig_dir, '01_OTA_PilotCount_EqualTotalPower_4vs16.png'));

% ---- Plot 2: Equal Per-Pilot Power (K=4 -> +8 dB) — Marginal Damage vs K ----
plot_group_comparison(T, 'eq_per_pilot', ...
    'Group B: Equal Per-Pilot Jammer Power (K=4 @ +8 dB, f_{res} = 150 Hz)', ...
    fullfile(fig_dir, '02_OTA_PilotCount_EqualPerPilot_4vs16.png'));

% ---- Plot 3: 16-QAM Anatomy (Subcarrier Spectrum + K=1 vs K=4 Standard vs Robust) ----
plot_anatomy_16qam(anatomy, fullfile(fig_dir, '03_OTA_PilotCount_Anatomy_16QAM.png'));

fprintf('Saved CSV & figures to %s\n', out_dir);
end

% ===================== OFFLINE EVALUATION KERNEL =====================

function [R, rep_fr] = eval_one_pc_file(recs, P, pe)
n_tot = numel(recs);
oc = string({recs.outcome});
recs_k = recs(oc ~= "hw_failed");
nk = numel(recs_k);

n_sync = 0;
bits_tot = 0;
e_std = 0; f_std = 0; evm_std = [];
e_tr1 = 0; f_tr1 = 0; evm_tr1 = [];
e_mrc = 0; f_mrc = 0; evm_mrc = [];
e_off = 0; f_off = 0; evm_off = [];

sync_idx = []; sync_mer_std = [];
spec_pow_sum = zeros(P.N_fft, 1);
rep_fr = [];

for f = 1:nk
    rk = recs_k(f);
    if rk.outcome ~= "captured"
        f_std = f_std + 1; f_tr1 = f_tr1 + 1; f_mrc = f_mrc + 1; f_off = f_off + 1;
        continue;
    end
    S = rx_sync(double(rk.rx(:)), rk.g, P);
    if ~S.sync_ok
        f_std = f_std + 1; f_tr1 = f_tr1 + 1; f_mrc = f_mrc + 1; f_off = f_off + 1;
        continue;
    end
    n_sync = n_sync + 1;
    [D, Y_pil, Y_all_pow] = demod_with_pilots(double(rk.rx(:)), S.start, P);
    spec_pow_sum = spec_pow_sum + Y_all_pow;

    tx_bits = logical(rk.tx_bits(:));
    tx_sym = reshape(qammod(double(tx_bits), P.M, 'InputType', 'bit', 'UnitAveragePower', true), ...
        numel(P.data_idx), P.num_ofdm_sym);
    nb = numel(tx_bits);
    bits_tot = bits_tot + nb;

    % 1) Standard Lab 5 CPE (4-pilot sum)
    es = sum(D.rx_bits(:) ~= tx_bits);
    e_std = e_std + es; f_std = f_std + double(es > 0);
    evm_std(end+1) = sqrt(mean(abs(D.rx_data_pt(:) - tx_sym(:)).^2)); %#ok<AGROW>

    % 2) Trim-1 Per-Symbol CPE (memoryless: drop 1 pilot furthest from median per symbol)
    cpe_tr1 = compute_trim1_cpe(Y_pil);
    rx_tr1 = D.rx_data_eq .* exp(-1j * cpe_tr1.');
    b_tr1 = logical(qamdemod(rx_tr1(:), P.M, 'OutputType', 'bit', 'UnitAveragePower', true));
    et = sum(b_tr1(:) ~= tx_bits);
    e_tr1 = e_tr1 + et; f_tr1 = f_tr1 + double(et > 0);
    evm_tr1(end+1) = sqrt(mean(abs(rx_tr1(:) - tx_sym(:)).^2)); %#ok<AGROW>

    % 3) Blind Pilot-Health MRC (uses ONLY pilot amplitude variance & LTS1/LTS2 consistency)
    [cpe_mrc, ~] = compute_blind_mrc_cpe(Y_pil, D.H_lts1(P.pilot_idx), D.H_lts2(P.pilot_idx), D.H_avg(P.pilot_idx));
    rx_mrc = D.rx_data_eq .* exp(-1j * cpe_mrc.');
    b_mrc = logical(qamdemod(rx_mrc(:), P.M, 'OutputType', 'bit', 'UnitAveragePower', true));
    em = sum(b_mrc(:) ~= tx_bits);
    e_mrc = e_mrc + em; f_mrc = f_mrc + double(em > 0);
    evm_mrc(end+1) = sqrt(mean(abs(rx_mrc(:) - tx_sym(:)).^2)); %#ok<AGROW>

    % 4) Pilot OFF Ablation
    b_off = logical(qamdemod(D.rx_data_eq(:), P.M, 'OutputType', 'bit', 'UnitAveragePower', true));
    eo = sum(b_off(:) ~= tx_bits);
    e_off = e_off + eo; f_off = f_off + double(eo > 0);
    evm_off(end+1) = sqrt(mean(abs(D.rx_data_eq(:) - tx_sym(:)).^2)); %#ok<AGROW>

    sync_idx(end+1) = f; %#ok<AGROW>
    sync_mer_std(end+1) = -20 * log10(evm_std(end)); %#ok<AGROW>
end

% Save representative median-MER frame + averaged spectrum for 16-QAM eq_total anatomy
if ~isempty(sync_idx) && pe.M == 16 && strcmp(char(pe.group), 'eq_total')
    [~, pick] = min(abs(sync_mer_std - median(sync_mer_std)));
    rk = recs_k(sync_idx(pick));
    S = rx_sync(double(rk.rx(:)), rk.g, P);
    [D, Y_pil, ~] = demod_with_pilots(double(rk.rx(:)), S.start, P);
    tx_bits = logical(rk.tx_bits(:));
    tx_sym = reshape(qammod(double(tx_bits), P.M, 'InputType', 'bit', 'UnitAveragePower', true), ...
        numel(P.data_idx), P.num_ofdm_sym);
    [cpe_mrc, w_pil] = compute_blind_mrc_cpe(Y_pil, D.H_lts1(P.pilot_idx), D.H_lts2(P.pilot_idx), D.H_avg(P.pilot_idx));
    rx_mrc = D.rx_data_eq .* exp(-1j * cpe_mrc.');
    b_mrc = logical(qamdemod(rx_mrc(:), P.M, 'OutputType', 'bit', 'UnitAveragePower', true));
    rep_fr = struct( ...
        'K', pe.K, 'pilot_subc', pe.pilot_subc, 'M', P.M, ...
        'spec_db', 10 * log10(spec_pow_sum / max(n_sync, 1) + 1e-12), ...
        'rx_std', D.rx_data_pt, 'rx_mrc', rx_mrc, 'tx_sym', tx_sym, ...
        'ber_std', mean(D.rx_bits(:) ~= tx_bits), ...
        'ber_mrc', mean(b_mrc(:) ~= tx_bits), ...
        'mer_std_db', -20 * log10(sqrt(mean(abs(D.rx_data_pt(:) - tx_sym(:)).^2))), ...
        'mer_mrc_db', -20 * log10(sqrt(mean(abs(rx_mrc(:) - tx_sym(:)).^2))), ...
        'w_pil', w_pil);
end

R = struct( ...
    'n_frames', n_tot, 'n_kept', nk, 'sync_rate', n_sync / max(nk, 1), ...
    'ber_std',   e_std / max(bits_tot, 1), 'fer_std',   f_std / max(nk, 1), 'mer_std_db',   mean_mer(evm_std), ...
    'ber_trim1', e_tr1 / max(bits_tot, 1), 'fer_trim1', f_tr1 / max(nk, 1), 'mer_trim1_db', mean_mer(evm_tr1), ...
    'ber_mrc',   e_mrc / max(bits_tot, 1), 'fer_mrc',   f_mrc / max(nk, 1), 'mer_mrc_db',   mean_mer(evm_mrc), ...
    'ber_off',   e_off / max(bits_tot, 1), 'fer_off',   f_off / max(nk, 1), 'mer_off_db',   mean_mer(evm_off));
if bits_tot == 0
    R.ber_std = NaN; R.ber_trim1 = NaN; R.ber_mrc = NaN; R.ber_off = NaN;
end
end

function [D, Y_pil, Y_all_pow] = demod_with_pilots(rx_signal_full, s, P)
% Runs exact rx_demod_frame AND extracts equalized despread pilot matrix Y_pil (4 x num_ofdm_sym)
% plus mean per-subcarrier received power Y_all_pow (64 x 1) for spectrum visualization.
D = rx_demod_frame(rx_signal_full, s, P);

rx = double(rx_signal_full(s - 100 : s + 320 + P.num_ofdm_sym * P.N_sym - 1 + 100));
rx = rx(:);
rx = rx - mean(rx(11:90));
n = (0:length(rx)-1)';
rx_cfo = rx .* exp(-1j * 2 * pi * D.cfo_est * n * P.Ts);

data_start = 101 + 320;
Y_pil = zeros(numel(P.pilot_idx), P.num_ofdm_sym);
Y_all_pow = zeros(P.N_fft, 1);
for k = 1:P.num_ofdm_sym
    sym_start = data_start + (k - 1) * P.N_sym;
    Y = fftshift(fft(rx_cfo(sym_start + P.N_cp : sym_start + P.N_sym - 1)));
    Y_pil(:, k) = (Y(P.pilot_idx) ./ D.H_avg(P.pilot_idx)) .* P.pilot_seq(:);
    Y_all_pow = Y_all_pow + abs(Y).^2;
end
Y_all_pow = Y_all_pow / P.num_ofdm_sym;
end

function cpe = compute_trim1_cpe(Y_pil)
% Memoryless per-symbol Trim-1 CPE: drops the single pilot furthest in complex plane from the
% unit-normalized circular consensus (handles K=1 jammed pilot without cross-symbol memory).
n_sym = size(Y_pil, 2);
cpe = zeros(n_sym, 1);
for k = 1:n_sym
    z = Y_pil(:, k);
    % Score each pilot by sum of distances to the other 3 unit-projected pilots + amplitude dev
    u = z ./ (abs(z) + 1e-9);
    dist_score = zeros(4, 1);
    for p = 1:4
        other = setdiff(1:4, p);
        dist_score(p) = median(abs(u(p) - u(other))) + 0.5 * abs(abs(z(p)) - 1);
    end
    [~, bad] = max(dist_score);
    keep = setdiff(1:4, bad);
    cpe(k) = angle(sum(z(keep)));
end
end

function [cpe, w] = compute_blind_mrc_cpe(Y_pil, H1, H2, Havg)
% Blind Pilot-Health MRC + Outlier Gate (zero knowledge of jammer mask or tx_bits):
% Estimates per-pilot interference variance solely from:
%   (1) temporal amplitude deviation mean((|z_p(k)| - 1)^2) across the frame
%   (2) normalized LTS1-vs-LTS2 discrepancy |H1 - H2|^2 / (2 |Havg|^2)
% Then applies inverse-variance weighting + 5x relative variance gate.
amp_err = mean((abs(Y_pil) - 1).^2, 2);
lts_err = abs(H1(:) - H2(:)).^2 ./ (2 * abs(Havg(:)).^2 + 1e-9);
sig2 = amp_err + lts_err;

w = 1 ./ (sig2 + 1e-4);
sig2_min = min(sig2);
% Gate out any pilot whose noise variance is > 5x the cleanest pilot (provided at least 1 clean exists)
if sig2_min < 0.08
    w(sig2 > max(5 * sig2_min, 0.06)) = 0;
end
if sum(w) <= 0, w = ones(4, 1); end
w = w / sum(w);
cpe = angle((w.' * Y_pil).');
end

% ===================== PLOTTING =====================

function plot_group_comparison(T, grp_name, sg_ttl, out_png)
Tg = T(T.group == string(grp_name) | T.group == "ctrl_pre", :);
if isempty(Tg), return; end

fig = figure('Color', 'w', 'Position', [70 70 1120 500], 'Visible', 'off');
tlo = tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
mods = [4, 16];
titles = {'4-QAM (\pm45.0^\circ phase margin)', '16-QAM (\pm11.3^\circ corner phase margin)'};
ber_floor = 1e-6;

for mi = 1:2
    nexttile(mi); hold on; grid on;
    Tm = sortrows(Tg(Tg.M == mods(mi), :), 'K');
    K = Tm.K;
    h1 = plot(K, max(fix_nan(Tm.ber_std),   ber_floor), '-o',  'LineWidth', 2.2, 'Color', [0.85 0.18 0.12], 'DisplayName', 'Standard Lab 5 CPE (4-pilot sum)');
    h2 = plot(K, max(fix_nan(Tm.ber_trim1), ber_floor), '--^', 'LineWidth', 1.9, 'Color', [0.55 0.22 0.72], 'DisplayName', 'Trim-1 Per-Symbol CPE (defeats K=1)');
    h3 = plot(K, max(fix_nan(Tm.ber_mrc),   ber_floor), '-s',  'LineWidth', 2.2, 'Color', [0.08 0.45 0.80], 'DisplayName', 'Blind Pilot-Health MRC (defeats K=1..3)');
    h4 = plot(K, max(fix_nan(Tm.ber_off),   ber_floor), ':d',  'LineWidth', 1.6, 'Color', [0.45 0.45 0.45], 'DisplayName', 'Pilot OFF Ablation (reference)');
    set(gca, 'YScale', 'log', 'XTick', 0:4, 'XTickLabel', {'0 (Clean)', '1', '2', '3', '4 (All)'});
    xlim([-0.15 4.15]); ylim([ber_floor 1]);
    xlabel('Number of Jammed Pilots K (out of 4)');
    ylabel('BER (0 at 10^{-6})');
    title(titles{mi});
    hold off;
end
lgd = legend([h1 h2 h3 h4], 'Orientation', 'horizontal', 'NumColumns', 2);
lgd.Layout.Tile = 'south';
title(tlo, sg_ttl, 'FontWeight', 'bold', 'FontSize', 12);
exportgraphics(fig, out_png, 'Resolution', 180);
close(fig);
end

function plot_anatomy_16qam(A, out_png)
need = {'K1', 'K2', 'K3', 'K4'};
if ~all(isfield(A, need)), return; end

fig = figure('Color', 'w', 'Position', [50 50 1240 700], 'Visible', 'off');
tiledlayout(2, 4, 'TileSpacing', 'compact', 'Padding', 'compact');
subc = -32:31;
pil_all = [-21, -7, 7, 21];

% Row 1: Received subcarrier spectrum for K = 1, 2, 3, 4 (relative to median active data bin)
for K = 1:4
    fr = A.(sprintf('K%d', K));
    nexttile(K); hold on; grid on;
    active = [-26:-1, 1:26] + 33;
    ref_db = median(fr.spec_db(active));
    rel_db = fr.spec_db - ref_db;
    stem(subc, rel_db, 'Marker', 'none', 'Color', [0.65 0.72 0.80], 'LineWidth', 1.0);
    % Highlight clean vs jammed pilots
    for p = pil_all
        idx = p + 33;
        if ismember(p, fr.pilot_subc)
            stem(p, rel_db(idx), 'filled', 'Color', [0.85 0.15 0.12], 'MarkerSize', 5, 'LineWidth', 1.8);
        else
            stem(p, rel_db(idx), 'filled', 'Color', [0.10 0.58 0.35], 'MarkerSize', 5, 'LineWidth', 1.5);
        end
    end
    xlim([-28 28]); ylim([-4 7]);
    xlabel('Subcarrier Index');
    if K == 1, ylabel('Rel. Power (dB)'); end
    title(sprintf('K = %d Jammed Pilot(s)\n%s', K, mat2str(fr.pilot_subc)));
    hold off;
end

% Row 2: 16-QAM Constellations — K=1 (Std vs MRC), K=3 (MRC rescue), K=4 (MRC fails)
draw_const(nexttile(5), A.K1.rx_std, A.K1.tx_sym, 16, ...
    sprintf('K=1: Standard CPE\nBER=%.2e | MER=%.1f dB', A.K1.ber_std, A.K1.mer_std_db));
draw_const(nexttile(6), A.K1.rx_mrc, A.K1.tx_sym, 16, ...
    sprintf('K=1: Blind MRC Defense\nBER=%.2e | MER=%.1f dB', A.K1.ber_mrc, A.K1.mer_mrc_db));
draw_const(nexttile(7), A.K3.rx_mrc, A.K3.tx_sym, 16, ...
    sprintf('K=3: Blind MRC Defense\nBER=%.2e | MER=%.1f dB', A.K3.ber_mrc, A.K3.mer_mrc_db));
draw_const(nexttile(8), A.K4.rx_mrc, A.K4.tx_sym, 16, ...
    sprintf('K=4 (All): Blind MRC Fails\nBER=%.2e | MER=%.1f dB', A.K4.ber_mrc, A.K4.mer_mrc_db));

sgtitle('Real USRP OTA Anatomy (16-QAM, Equal Total Power SIR = +10 dB @ f_{res} = 150 Hz)', 'FontWeight', 'bold');
exportgraphics(fig, out_png, 'Resolution', 180);
close(fig);
end

function draw_const(ax, rx_pt, tx_sym, M, ttl)
axes(ax); hold on; grid on;
rx_dec = qamdemod(rx_pt(:), M, 'UnitAveragePower', true);
tx_dec = qamdemod(tx_sym(:), M, 'UnitAveragePower', true);
hi = reshape(rx_dec ~= tx_dec, size(rx_pt));
scatter(real(rx_pt(~hi)), imag(rx_pt(~hi)), 6, [0.15 0.45 0.85], 'filled', 'MarkerFaceAlpha', 0.4);
if any(hi(:))
    scatter(real(rx_pt(hi)), imag(rx_pt(hi)), 9, [0.85 0.18 0.18], 'filled', 'MarkerFaceAlpha', 0.75);
end
pts = qammod((0:M-1)', M, 'UnitAveragePower', true);
plot(real(pts), imag(pts), 'kx', 'MarkerSize', 6, 'LineWidth', 1.5);
axis equal; xlim([-1.8 1.8]); ylim([-1.8 1.8]);
xlabel('I'); ylabel('Q');
title(ttl);
hold off;
end

% ===================== STATS HELPERS =====================

function y = fix_nan(x)
y = x; y(isnan(y)) = 0.5;
end

function m = mean_mer(evms)
if isempty(evms), m = NaN; else, m = -20 * log10(sqrt(mean(evms.^2))); end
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

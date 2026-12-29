function out_files = run_60c_track1_4panel_anatomy(M, sir_db, data_dir, out_dir)
% RUN_60C_TRACK1_4PANEL_ANATOMY: Generate 5 four-panel Victim Frame Anatomy figures
% matching run_40_report_visuals.m (05_4Panel_Anatomy_Pilot_only.png) for Track 1's
% 5 residual CFO frequencies: f_res = [0, 30, 80, 150, 400] Hz.
%
% Defaults: M = 4, sir_db = 10 (matches 05_4Panel_Anatomy_Pilot_only.png: 4-QAM, Pilot_only +10 dB).
% Can also be called with M = 4, sir_db = 5 or M = 16, sir_db = 10.
if nargin < 1 || isempty(M),        M = 4; end
if nargin < 2 || isempty(sir_db),   sir_db = 10; end
if nargin < 3 || isempty(data_dir), data_dir = exp_data_dir('cfo_pilot_4vs16'); end
if nargin < 4 || isempty(out_dir)
    out_dir = fullfile(exp_results_dir('cfo_pilot_4vs16'), 'figures', ...
        sprintf('track1_4panel_%dqam_sir%+g', M, sir_db));
end

root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
if ~exist(out_dir, 'dir'), mkdir(out_dir); end

f_list = [0, 30, 80, 150, 400];
out_files = strings(numel(f_list), 1);

for fi = 1:numel(f_list)
    f_res = f_list(fi);
    pat = sprintf('RF_cfo_track1_fres%g_rfcfo0_pilot_only_sir%+g_%dqam_*.mat', f_res, sir_db, M);
    d = dir(fullfile(data_dir, pat));
    if isempty(d)
        error('run_60c_track1_4panel_anatomy: missing capture matching %s', pat);
    end
    fpath = fullfile(d(end).folder, d(end).name);
    Sx = load(fpath, 'meta', 'recs');
    P = Sx.meta.P;
    recs = Sx.recs;

    % Evaluate all synced frames and pick the representative frame closest to session mean BER
    n = numel(recs);
    bers = nan(n, 1);
    mers = nan(n, 1);
    starts = nan(n, 1);
    for k = 1:n
        r = recs(k);
        if r.outcome ~= "captured", continue; end
        S = rx_sync(double(r.rx(:)), r.g, P);
        if ~S.sync_ok, continue; end
        D_k = rx_demod_frame(double(r.rx(:)), S.start, P);
        tx_b = logical(r.tx_bits(:));
        tx_s = reshape(qammod(double(tx_b), P.M, 'InputType', 'bit', 'UnitAveragePower', true), ...
            numel(P.data_idx), P.num_ofdm_sym);
        bers(k) = mean(D_k.rx_bits(:) ~= tx_b);
        mers(k) = -20 * log10(sqrt(mean(abs(D_k.rx_data_pt(:) - tx_s(:)).^2)));
        starts(k) = S.start;
    end

    valid = find(~isnan(bers));
    sess_ber = mean(bers(valid));
    % Prefer frames with non-zero errors closest to session average BER (so anatomy reflects session)
    nz = valid(bers(valid) > 0);
    if ~isempty(nz)
        [~, j] = min(abs(bers(nz) - sess_ber));
        pick = nz(j);
    else
        [~, j] = min(abs(mers(valid) - median(mers(valid))));
        pick = valid(j);
    end

    rec_one = recs(pick);
    rec_one.true_start = starts(pick);
    rec_one.gate = Sx.meta.gate;
    rec_one.tx_bits = logical(rec_one.tx_bits(:));
    rec_one.tx_symbols = reshape(qammod(double(rec_one.tx_bits), P.M, 'InputType', 'bit', 'UnitAveragePower', true), ...
        numel(P.data_idx), P.num_ofdm_sym);
    D = rx_demod_frame(double(rec_one.rx(:)), rec_one.true_start, P);
    n_err = sum(D.rx_bits(:) ~= rec_one.tx_bits);
    n_bits = numel(rec_one.tx_bits);
    F = struct('ber', n_err / n_bits, ...
               'mer_db', -20 * log10(sqrt(mean(abs(D.rx_data_pt(:) - rec_one.tx_symbols(:)).^2))), ...
               'n_err', n_err, 'n_bits', n_bits);

    fname = sprintf('Track1_4Panel_fres%03dHz_Pilot_only_sir%+g_%dqam.png', f_res, sir_db, M);
    out_png = fullfile(out_dir, fname);
    fig = make_anatomy_card_cfo(fname, f_res, sir_db, rec_one, D, F, P);
    exportgraphics(fig, out_png, 'Resolution', 180);
    close(fig);
    out_files(fi) = string(out_png);
    fprintf('[%d/5] Saved %s (frame %d | BER=%.2e, MER=%.1f dB, Err=%d/%d | sess BER=%.2e)\n', ...
        fi, out_png, pick, F.ber, F.mer_db, F.n_err, F.n_bits, sess_ber);
end
end

function fig = make_anatomy_card_cfo(fname, f_res, sir_v, rec_one, D, F, P)
fig = figure('Name', fname, 'Position', [80 60 1240 820], 'Color', 'w', 'Visible', 'off');
tl = tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, sprintf('Victim Frame Anatomy: Pilot_only @ f_res = %g Hz (SIR %+g dB, [RF %d-QAM]) | BER = %.2e, MER = %.1f dB, Bit Errors = %d / %d', ...
    f_res, sir_v, P.M, F.ber, F.mer_db, F.n_err, F.n_bits), ...
    'FontWeight', 'bold', 'FontSize', 12, 'Interpreter', 'none');

% 1) Top-left: Time-domain IQ envelope around frame
nexttile;
s = rec_one.true_start;
seg = double(rec_one.rx(max(1, s - 100) : min(numel(rec_one.rx), s + P.frame_len + 99)));
t_ms = (0:numel(seg)-1) / P.fs * 1e3;
plot(t_ms, abs(seg), 'LineWidth', 0.8); hold on;
xline(0.1, 'k:', 'STS');
xline(0.42, 'k:', 'Payload');
hold off; grid on; xlabel('Time (ms)'); ylabel('|IQ| amplitude');
title('1. Time-Domain Received Envelope');

% 2) Top-right: Per-subcarrier BER
nexttile;
err_mat = squeeze(sum(reshape(D.rx_bits(:) ~= rec_one.tx_bits(:), log2(P.M), numel(P.data_idx), P.num_ofdm_sym), 1));
ber_sc = sum(err_mat, 2) / (P.num_ofdm_sym * log2(P.M));
bar(P.data_subc, ber_sc, 'FaceColor', [0.2 0.45 0.78]); hold on;
xline([-21 -7 7 21], 'r--', 'LineWidth', 1.0);
hold off; grid on; xlim([-28 28]);
xlabel('Data Subcarrier Index (red dashed = 4 pilots)'); ylabel('Per-Subcarrier BER');
title('2. Frequency-Domain Damage Profile');

% 3) Bottom-left: 48 x 100 2D EVM / Error Heatmap
nexttile;
evm_mat = abs(D.rx_data_pt - rec_one.tx_symbols);
imagesc(1:P.num_ofdm_sym, P.data_subc, min(evm_mat, 1.5), [0 1.5]);
axis xy; colormap(gca, 'hot'); cb = colorbar; cb.Label.String = 'Symbol Error |e|';
xlabel('OFDM Symbol Index (time ->)'); ylabel('Data Subcarrier Index');
title('3. 2D Time-Frequency Error Heatmap (48 x 100)');

% 4) Bottom-right: Color-coded Equalized Constellation
nexttile;
sym_rx = D.rx_data_pt;
thr = 0.45 / sqrt(P.M / 4);
is_hit = evm_mat > thr;
hold on;
scatter(real(sym_rx(~is_hit)), imag(sym_rx(~is_hit)), 10, [0.15 0.45 0.85], 'filled', 'MarkerFaceAlpha', 0.45, 'DisplayName', 'Clean / low-error');
if any(is_hit(:))
    scatter(real(sym_rx(is_hit)), imag(sym_rx(is_hit)), 14, [0.88 0.2 0.2], 'filled', 'MarkerFaceAlpha', 0.65, 'DisplayName', 'Jammed / high-error');
end
ideal_pts = qammod((0:P.M-1)', P.M, 'UnitAveragePower', true);
plot(real(ideal_pts), imag(ideal_pts), 'kx', 'MarkerSize', 10, 'LineWidth', 2, 'DisplayName', sprintf('Ideal %d-QAM', P.M));
hold off; grid on; axis equal; xlim([-2 2]); ylim([-2 2]);
xlabel('In-Phase (I)'); ylabel('Quadrature (Q)');
legend('Location', 'northeast', 'FontSize', 8);
title('4. Equalized Constellation (Clean vs Jammed)');
end

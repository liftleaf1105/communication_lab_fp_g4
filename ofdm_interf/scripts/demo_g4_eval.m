function out = demo_g4_eval(action, varargin)
% DEMO_G4_EVAL: Unified backend for Demo_G4_Live.mlx (5-min On-Site Demo).
% Supports SIM, REPLAY (Real 2920 IQ), and LIVE USRP (905 MHz Dual-TX) for both:
%   - Classical 4-QAM OFDM (9,600 bits/frame = 96x100 "G4 / OFDM" image)
%   - Stride-12 Interleaved OFDM-IM (4,3,4-QAM) (identical 9,600 bits/frame & equal TX power)
%
% Commands:
%   demo_g4_eval('init', mode)
%   demo_g4_eval('act1', jammer2, favg_sir_db, mode)
%   demo_g4_eval('act2', jammer, favg_sir_db, mode)
%   demo_g4_eval('act3', jammer, favg_sir_db, waveform_mode, mode)
%   demo_g4_eval('release')

persistent ST
if isempty(ST)
    ST = struct('P', [], 'IM', [], 'img_tx', [], 'tx_bits', [], ...
        'tx_frame_cls', [], 'tx_sym_cls', [], ...
        'tx_frame_im', [], 'tx_sym_im', [], ...
        'ref_clean', [], 'radio_Tx', [], 'radio_Rx', [], 'gate', NaN, ...
        'seed', 52000, 'mode', 'SIM (Software)');
end

out = [];
action = lower(char(string(action)));

if strcmp(action, 'release')
    if ~isempty(ST.radio_Tx), try release(ST.radio_Tx); catch, end; ST.radio_Tx = []; end
    if ~isempty(ST.radio_Rx), try release(ST.radio_Rx); catch, end; ST.radio_Rx = []; end
    ST.gate = NaN;
    fprintf('[Demo G4] USRP resources released cleanly.\n');
    return;
end

ensure_initialized();

switch action
    case 'init'
        mode_str = 'SIM (Software)';
        if ~isempty(varargin), mode_str = char(string(varargin{1})); end
        ST.mode = mode_str;
        if contains(upper(mode_str), 'LIVE')
            init_live_usrp();
            fprintf('[Demo G4] Mode = LIVE USRP (905 MHz Dual-TX) ready! B210 FPGA loaded, gate = %.4f.\n', ST.gate);
        elseif contains(upper(mode_str), 'REPLAY')
            if isempty(ST.ref_clean)
                fprintf('[Demo G4] Warning: rf_baseline.mat not found; REPLAY will fall back to SIM.\n');
            else
                fprintf('[Demo G4] Mode = REPLAY (Real USRP-2920 clean IQ loaded).\n');
            end
        else
            fprintf('[Demo G4] Mode = SIM (Software, SNR = 26 dB, CFO = 800 Hz).\n');
        end
        out = ST.mode;

    case 'act1'
        % Equal-average-power paradox: BJ vs PBJ_narrow (or Pulse) at identical Frame-avg SIR
        jam2 = 'PBJ_narrow';
        favg_sir = 10;
        mode_str = ST.mode;
        if numel(varargin) >= 1 && ~isempty(varargin{1}), jam2 = char(string(varargin{1})); end
        if numel(varargin) >= 2 && ~isempty(varargin{2}), favg_sir = double(varargin{2}); end
        if numel(varargin) >= 3 && ~isempty(varargin{3}), mode_str = char(string(varargin{3})); end

        ST.seed = ST.seed + 1;
        r_bj  = run_single_frame('Classical 4-QAM', 'BJ',  favg_sir, mode_str, ST.seed);
        r_cmp = run_single_frame('Classical 4-QAM', jam2,  favg_sir, mode_str, ST.seed + 17);

        plot_side_by_side(r_bj, r_cmp, ...
            sprintf('Act 1 — Equal Average Jammer Power (Frame-avg SIR = %+d dB)  [%s]', round(favg_sir), r_bj.src_str), ...
            sprintf('BJ (Broadband, In-burst %+.0f dB)', r_bj.inburst_sir), ...
            sprintf('%s (Concentrated, In-burst %+.0f dB)', jam2, r_cmp.inburst_sir));
        out = struct('bj', r_bj, 'focused', r_cmp);

    case 'act2'
        % Protocol vulnerability anatomy: Pilot_only or Spoof_STS
        jam = 'Pilot_only';
        favg_sir = 10;
        mode_str = ST.mode;
        if numel(varargin) >= 1 && ~isempty(varargin{1}), jam = char(string(varargin{1})); end
        if numel(varargin) >= 2 && ~isempty(varargin{2}), favg_sir = double(varargin{2}); end
        if numel(varargin) >= 3 && ~isempty(varargin{3}), mode_str = char(string(varargin{3})); end

        ST.seed = ST.seed + 1;
        r = run_single_frame('Classical 4-QAM', jam, favg_sir, mode_str, ST.seed);
        plot_2x2_anatomy(r, sprintf('Act 2 — Protocol Vulnerability: %s @ %+d dB  [%s]', jam, round(favg_sir), r.src_str));
        out = r;

    case 'act3'
        % Hero Defense + Interactive Playground: Classical 4-QAM vs OFDM-IM (Stride-12)
        jam = 'PBJ_narrow';
        favg_sir = 10;
        wf_choice = 'Compare Both';
        mode_str = ST.mode;
        if numel(varargin) >= 1 && ~isempty(varargin{1}), jam = char(string(varargin{1})); end
        if numel(varargin) >= 2 && ~isempty(varargin{2}), favg_sir = double(varargin{2}); end
        if numel(varargin) >= 3 && ~isempty(varargin{3}), wf_choice = char(string(varargin{3})); end
        if numel(varargin) >= 4 && ~isempty(varargin{4}), mode_str = char(string(varargin{4})); end

        ST.seed = ST.seed + 1;
        if contains(lower(wf_choice), 'compare')
            r_cls = run_single_frame('Classical 4-QAM',    jam, favg_sir, mode_str, ST.seed);
            r_im  = run_single_frame('OFDM-IM (Stride-12)', jam, favg_sir, mode_str, ST.seed);
            gain_str = '';
            if r_cls.sync_ok && r_im.sync_ok
                if r_im.n_err == 0 && r_cls.n_err > 0
                    gain_str = sprintf('  |  OFDM-IM: 0 errors (saved %d bits!)', r_cls.n_err);
                elseif r_im.ber > 0
                    gain_str = sprintf('  |  BER Reduction: %.1fx', r_cls.ber / r_im.ber);
                end
            end
            plot_side_by_side(r_cls, r_im, ...
                sprintf('Act 3 — Equal Rate (9,600 b/f) & Power under %s (Frame-avg SIR = %+d dB)%s', ...
                    jam, round(favg_sir), gain_str), ...
                'Classical 4-QAM OFDM (Baseline)', ...
                'Stride-12 Interleaved OFDM-IM (4,3,4-QAM)');
            out = struct('classical', r_cls, 'ofdm_im', r_im);
        else
            r = run_single_frame(wf_choice, jam, favg_sir, mode_str, ST.seed);
            plot_2x2_anatomy(r, sprintf('Act 3 — %s under %s @ %+d dB  [%s]', wf_choice, jam, round(favg_sir), r.src_str));
            out = r;
        end

    otherwise
        error('demo_g4_eval: unknown action "%s".', action);
end

% ===================== NESTED HELPERS =====================

    function ensure_initialized()
        if ~isempty(ST.P), return; end
        root = fileparts(fileparts(mfilename('fullpath')));
        addpath(genpath(root));

        ST.P = ofdm_config('M', 4);
        ST.IM = im_config('im_4_3_4qam', 'Interleave', true);
        ST.img_tx = make_demo_bitmap(96, 100);
        ST.tx_bits = logical(ST.img_tx(:));

        [ST.tx_frame_cls, ST.tx_sym_cls] = build_custom_ofdm_frame(ST.P, ST.tx_bits);
        [ST.tx_frame_im,  ST.tx_sym_im]  = build_custom_im_frame(ST.P, ST.IM, ST.tx_bits);

        % Preload real USRP-2920 clean capture for REPLAY fail-safe mode (portable across PCs)
        cand_file = '';
        bf = find_result('rf_baseline.mat');
        if exist(bf, 'file')
            try
                B = load(bf);
                cf = B.baseline_files(contains(B.baseline_files, '_4qam'));
                if ~isempty(cf) && exist(char(cf(1)), 'file')
                    cand_file = char(cf(1));
                end
            catch
            end
        end
        if isempty(cand_file)
            d = dir(fullfile(root, 'data', '**', '*clean*4qam*.mat'));
            if ~isempty(d)
                cand_file = fullfile(d(1).folder, d(1).name);
            end
        end
        if ~isempty(cand_file)
            try
                [refs, ~] = rec_build_refs({cand_file});
                if ~isempty(refs), ST.ref_clean = refs(1); end
            catch
                ST.ref_clean = [];
            end
        end
    end

    function init_live_usrp()
        hw = acq_default_hw(struct('tx_gain', 30, 'rx_gain', 20, 'topology', 'dual_tx_2901'));
        if isempty(ST.radio_Tx) || isempty(ST.radio_Rx)
            [ST.radio_Tx, ST.radio_Rx] = acq_init_radios(ST.P, hw);
            ST.gate = calibrate_gate(ST.radio_Rx, hw.gate_blocks);
            % Warm up 1 clean frame so B210 TX/RX pipeline is primed
            [x_warm, ~] = acq_txinject(ST.tx_frame_cls, ST.P, [], 99999, true);
            acq_capture_raw(ST.radio_Tx, ST.radio_Rx, repmat(x_warm, hw.n_copies, 1), ST.gate, ST.P, hw);
        end
    end

    function R = run_single_frame(wf_name, jam_name, favg_sir_db, mode_str, seed)
        P = ST.P;
        IM = ST.IM;
        is_im = contains(upper(wf_name), 'IM');
        I = make_scenario_intf(P, jam_name, favg_sir_db);

        if is_im
            tx_frame = ST.tx_frame_im;
            tx_sym   = ST.tx_sym_im;
        else
            tx_frame = ST.tx_frame_cls;
            tx_sym   = ST.tx_sym_cls;
        end

        R = struct('waveform', wf_name, 'jammer', jam_name, ...
            'favg_sir', favg_sir_db, 'inburst_sir', I.sir_db, ...
            'src_str', 'SIM', 'sync_ok', false, ...
            'ber', NaN, 'n_err', NaN, 'n_bits', numel(ST.tx_bits), ...
            'mer_db', NaN, 'cfo_est', NaN, ...
            'seg', [], 'rx_eq', [], 'tx_sym', tx_sym, ...
            'evm_mat', [], 'img_rx', false(96, 100), 'is_im', is_im);

        use_live   = contains(upper(mode_str), 'LIVE');
        use_replay = contains(upper(mode_str), 'REPLAY') && ~isempty(ST.ref_clean);

        if use_live
            R.src_str = 'LIVE USRP (905 MHz)';
            hw = acq_default_hw(struct('tx_gain', 30, 'rx_gain', 20, 'topology', 'dual_tx_2901'));
            if isempty(ST.radio_Tx), init_live_usrp(); end
            txi_in = I;
            if strcmpi(I.type, 'none'), txi_in = []; end
            [x_dual, ~] = acq_txinject(tx_frame, P, txi_in, seed + 1e6, true);
            cap = acq_capture_raw(ST.radio_Tx, ST.radio_Rx, repmat(x_dual, hw.n_copies, 1), ST.gate, P, hw);
            if cap.outcome ~= "captured"
                return;
            end
            S = rx_sync(double(cap.rx(:)), cap.g, P);
            if ~S.sync_ok
                return;
            end
            rx_vec = double(cap.rx(:));
            s_idx  = S.start;
            R.sync_ok = true;
            R = decode_and_pack(R, rx_vec, s_idx, P, IM, ST.tx_bits, tx_sym, is_im, false, []);

        elseif use_replay && ~is_im
            R.src_str = 'REPLAY (Real 2920 IQ)';
            C_rec = struct('intf', I, 'snr_db', Inf, ...
                'noise_end', min(ST.ref_clean.ref_start, ST.ref_clean.g) - 200);
            y_rec = rec_inject(ST.ref_clean.rx, ST.ref_clean.ref_start, P, C_rec, seed);
            s_rec = ST.ref_clean.ref_start;
            S = rx_sync_checks(double(y_rec(:)), s_rec, P);
            R.sync_ok = S.in_buffer;
            if ~R.sync_ok, return; end
            tx_sym_r = reshape(qammod(double(ST.ref_clean.tx_bits(:)), P.M, ...
                'InputType', 'bit', 'UnitAveragePower', true), numel(P.data_idx), P.num_ofdm_sym);
            R = decode_and_pack(R, double(y_rec(:)), s_rec, P, IM, ...
                ST.ref_clean.tx_bits(:), tx_sym_r, false, true, ST.tx_bits);

        else
            if use_replay && is_im
                R.src_str = 'REPLAY-matched SIM (24 dB)';
                snr_sim = 24;
            else
                R.src_str = 'SIM';
                snr_sim = 25;
            end
            [y, inf_ch] = ch_apply(tx_frame, P, struct('intf', I, 'snr_db', snr_sim, 'cfo_hz', 800), seed);
            S = rx_sync_checks(double(y(:)), inf_ch.true_start, P);
            R.sync_ok = S.in_buffer;
            if ~R.sync_ok, return; end
            R = decode_and_pack(R, double(y(:)), inf_ch.true_start, P, IM, ST.tx_bits, tx_sym, is_im, false, []);
        end
    end
end

% ===================== STANDALONE DSP & PLOTTING =====================

function R = decode_and_pack(R, rx_vec, s_idx, P, IM, ref_bits, ref_sym, is_im, xor_to_demo, demo_bits)
n_tot = numel(rx_vec);
seg = rx_vec(max(1, s_idx - 100) : min(n_tot, s_idx + P.frame_len + 99));
R.seg = seg;

if ~is_im
    D = rx_demod_frame(rx_vec, s_idx, P);
    rx_bits = logical(D.rx_bits(:));
    rx_eq   = D.rx_data_pt;
    cfo_est = D.cfo_est;
else
    % Exact front-end from im_rx_frame.m + equalized grid for heatmap/constellation
    rx = double(rx_vec(s_idx - 100 : s_idx + 320 + P.num_ofdm_sym * P.N_sym - 1 + 100));
    rx = rx(:);
    start_idx  = 101;
    lts_start  = start_idx + 160;
    data_start = lts_start + 160;
    nn = (0:length(rx)-1)';

    rx = rx - mean(rx(11:90));
    x  = rx(start_idx + 16 : start_idx + 143);
    y  = rx(start_idx + 32 : start_idx + 159);
    cfo_coarse = angle(sum(conj(x) .* y)) / (2 * pi * 16 * P.Ts);
    rx_c = rx .* exp(-1j * 2 * pi * cfo_coarse * nn * P.Ts);
    l1 = rx_c(lts_start + 32 : lts_start + 95);
    l2 = rx_c(lts_start + 96 : lts_start + 159);
    cfo_est = cfo_coarse + angle(sum(conj(l1) .* l2)) / (2 * pi * 64 * P.Ts);
    rx_cfo = rx .* exp(-1j * 2 * pi * cfo_est * nn * P.Ts);

    active_subc = [-26:-1, 1:26] + 33;
    L1_rx = fftshift(fft(rx_cfo(lts_start + 32 : lts_start + 95)));
    L2_rx = fftshift(fft(rx_cfo(lts_start + 96 : lts_start + 159)));
    H_avg = zeros(64, 1);
    H_avg(active_subc) = (L1_rx(active_subc) + L2_rx(active_subc)) ./ P.L(active_subc) / 2;

    Y_pt = zeros(numel(P.data_idx), P.num_ofdm_sym);
    for k = 1:P.num_ofdm_sym
        sym_start = data_start + (k - 1) * P.N_sym;
        Y = fftshift(fft(rx_cfo(sym_start + P.N_cp : sym_start + P.N_sym - 1)));
        cpe = angle(sum(Y(P.pilot_idx) ./ H_avg(P.pilot_idx) .* P.pilot_seq(:)));
        Y_pt(:, k) = Y(P.data_idx) .* exp(-1j * cpe);
    end
    rx_bits = im_demod_ml(Y_pt, H_avg(P.data_idx), IM);
    rx_eq   = Y_pt ./ H_avg(P.data_idx);
end

err_mask = (rx_bits(:) ~= logical(ref_bits(:)));
R.n_err   = sum(err_mask);
R.n_bits  = numel(ref_bits);
R.ber     = R.n_err / R.n_bits;
R.cfo_est = cfo_est;
R.rx_eq   = rx_eq;
R.evm_mat = abs(rx_eq - ref_sym);
err_pow   = mean(abs(rx_eq(:) - ref_sym(:)).^2);
sig_pow   = mean(abs(ref_sym(:)).^2);
R.mer_db  = 10 * log10(sig_pow / max(err_pow, 1e-12));

if xor_to_demo
    disp_bits = xor(logical(demo_bits(:)), err_mask);
else
    disp_bits = rx_bits;
end
R.img_rx = reshape(disp_bits, 96, 100);
end

function plot_side_by_side(R1, R2, suptitle_str, left_label, right_label)
figure('Color', 'w', 'Position', [80 80 1160 660]);
tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');

% Row 1: 2D Error Heatmaps
nexttile(1);
if R1.sync_ok
    imagesc(1:size(R1.evm_mat,2), [-26:-22,-20:-8,-6:-1,1:6,8:20,22:26], min(R1.evm_mat, 1.5), [0 1.5]);
    axis xy; colormap(gca, 'hot');
    xlabel('OFDM Symbol Index'); ylabel('Data Subcarrier');
    title(sprintf('%s — 2D Error Map (MER = %.1f dB)', left_label, R1.mer_db), 'Interpreter', 'none');
else
    text(0.5, 0.5, 'SYNC FAILED', 'HorizontalAlignment', 'center', 'FontSize', 14, 'Color', 'r'); axis off;
end

nexttile(2);
if R2.sync_ok
    imagesc(1:size(R2.evm_mat,2), [-26:-22,-20:-8,-6:-1,1:6,8:20,22:26], min(R2.evm_mat, 1.5), [0 1.5]);
    axis xy; colormap(gca, 'hot');
    xlabel('OFDM Symbol Index'); ylabel('Data Subcarrier');
    title(sprintf('%s — 2D Error Map (MER = %.1f dB)', right_label, R2.mer_db), 'Interpreter', 'none');
else
    text(0.5, 0.5, 'SYNC FAILED', 'HorizontalAlignment', 'center', 'FontSize', 14, 'Color', 'r'); axis off;
end

% Row 2: Decoded 96x100 "G4 / OFDM" Images
nexttile(3);
if R1.sync_ok
    imagesc(R1.img_rx); colormap(gca, 'gray'); axis image; set(gca, 'XTick', [], 'YTick', []);
    title(sprintf('%s\nBER = %.2e  (%d / %d bit errors)', left_label, R1.ber, R1.n_err, R1.n_bits), ...
        'Interpreter', 'none', 'FontWeight', 'bold');
else
    text(0.5, 0.5, 'SYNC FAILED', 'HorizontalAlignment', 'center', 'FontSize', 14, 'Color', 'r'); axis off;
end

nexttile(4);
if R2.sync_ok
    imagesc(R2.img_rx); colormap(gca, 'gray'); axis image; set(gca, 'XTick', [], 'YTick', []);
    title(sprintf('%s\nBER = %.2e  (%d / %d bit errors)', right_label, R2.ber, R2.n_err, R2.n_bits), ...
        'Interpreter', 'none', 'FontWeight', 'bold');
else
    text(0.5, 0.5, 'SYNC FAILED', 'HorizontalAlignment', 'center', 'FontSize', 14, 'Color', 'r'); axis off;
end

sgtitle(suptitle_str, 'FontSize', 12.5, 'FontWeight', 'bold', 'Interpreter', 'none');
end

function plot_2x2_anatomy(R, suptitle_str)
figure('Color', 'w', 'Position', [80 80 1160 660]);
tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');

if ~R.sync_ok
    text(0.5, 0.5, 'SYNC FAILED / NO TRIGGER', 'HorizontalAlignment', 'center', 'FontSize', 16, 'Color', 'r');
    axis off;
    sgtitle(suptitle_str, 'Interpreter', 'none');
    return;
end

% 1. Spectrogram
nexttile(1);
[S_stft, f_ax, t_ax] = stft(R.seg, 1e6, 'Window', hann(64), 'OverlapLength', 48, 'FFTLength', 128);
P_db = 20 * log10(abs(S_stft) + 1e-12); P_db = P_db - max(P_db(:));
imagesc(t_ax * 1e3, f_ax / 1e3, P_db, [-45 0]);
axis xy; colormap(gca, 'turbo'); ylim([-500 500]);
xlabel('Time (ms)'); ylabel('Freq offset (kHz)');
title(sprintf('1. RX Spectrogram (%s)', R.jammer), 'Interpreter', 'none');

% 2. Equalized Constellation
nexttile(2);
hi = R.evm_mat > 0.45;
hold on;
scatter(real(R.rx_eq(~hi)), imag(R.rx_eq(~hi)), 10, [0.15 0.45 0.85], 'filled', 'MarkerFaceAlpha', 0.45);
if any(hi(:))
    scatter(real(R.rx_eq(hi)), imag(R.rx_eq(hi)), 14, [0.88 0.2 0.2], 'filled', 'MarkerFaceAlpha', 0.65);
end
ipts = qammod((0:3)', 4, 'UnitAveragePower', true);
if R.is_im
    ipts = [0; ipts * sqrt(4/3)];
end
plot(real(ipts), imag(ipts), 'kx', 'MarkerSize', 10, 'LineWidth', 2);
hold off; grid on; axis equal; xlim([-2 2]); ylim([-2 2]);
xlabel('I'); ylabel('Q');
title(sprintf('2. Equalized Constellation (MER = %.1f dB, CFO = %.0f Hz)', R.mer_db, R.cfo_est));

% 3. 2D Error Heatmap
nexttile(3);
imagesc(1:size(R.evm_mat,2), [-26:-22,-20:-8,-6:-1,1:6,8:20,22:26], min(R.evm_mat, 1.5), [0 1.5]);
axis xy; colormap(gca, 'hot');
xlabel('OFDM Symbol Index'); ylabel('Data Subcarrier');
title('3. 2D Subcarrier x Symbol Error Map');

% 4. Decoded 96x100 Image
nexttile(4);
imagesc(R.img_rx); colormap(gca, 'gray'); axis image; set(gca, 'XTick', [], 'YTick', []);
title(sprintf('4. Decoded "G4 / OFDM" Image (BER = %.2e, %d / %d err)', R.ber, R.n_err, R.n_bits), ...
    'FontWeight', 'bold');

sgtitle(suptitle_str, 'FontSize', 12.5, 'FontWeight', 'bold', 'Interpreter', 'none');
end

function I = make_scenario_intf(P, name, favg_sir_db)
S_bj  = bjpbj_scenarios(P, false);
S_ext = bjpbj_scenarios(P, true);
S_pul = pulse_scenarios(P);
switch char(string(name))
    case 'Clean'
        I = struct('type', 'none', 'sir_db', Inf);
    case 'BJ'
        I = S_bj(1).intf; I.sir_db = favg_sir_db;
    case 'PBJ_narrow'
        I = S_bj(2).intf; I.sir_db = favg_sir_db;
    case 'PBJ_half'
        I = S_bj(3).intf; I.sir_db = favg_sir_db;
    case 'Sweep'
        I = S_ext(1).intf; I.sir_db = favg_sir_db;
    case 'AJ'
        I = S_ext(2).intf; I.sir_db = favg_sir_db;
    case 'Random'
        I = S_ext(3).intf; I.sir_db = favg_sir_db;
    case 'Pulse'
        I = S_pul(1).intf; I.sir_db = favg_sir_db - 10; % 10% duty -> +10 dB in-burst
    case 'Pilot_only'
        d = zeros(P.N_fft, 1); d(P.pilot_idx) = 1;
        I = struct('type', 'arbitrary', 'mask', d, 'sir_db', favg_sir_db);
    case 'Spoof_STS'
        I = struct('type', 'spoof_sts', 'active', 'all', 'sir_db', favg_sir_db);
    otherwise
        error('demo_g4_eval: unknown jammer "%s".', name);
end
end

function [frame, syms] = build_custom_ofdm_frame(P, bits)
syms = reshape(qammod(double(bits(:)), P.M, 'InputType', 'bit', 'UnitAveragePower', true), ...
    numel(P.data_idx), P.num_ofdm_sym);
frame = pack_ofdm_grid(P, syms);
end

function [frame, syms] = build_custom_im_frame(P, IM, bits)
syms = im_modulate(bits, IM, numel(P.data_idx), P.num_ofdm_sym);
frame = pack_ofdm_grid(P, syms);
end

function frame = pack_ofdm_grid(P, syms)
Xf = zeros(P.N_fft, P.num_ofdm_sym);
Xf(P.data_idx, :)  = syms;
Xf(P.pilot_idx, :) = repmat(P.pilot_seq(:), 1, P.num_ofdm_sym);
xt = ifft(ifftshift(Xf, 1));
xt = [xt(end - P.N_cp + 1 : end, :); xt];
payload = xt(:);
payload = payload / sqrt(mean(abs(payload).^2));
raw = [P.STS_time; P.LTS_time; payload];
raw = raw / max(abs(raw)) * P.tx_peak;
frame = [zeros(P.n_pad, 1); raw; zeros(P.n_pad, 1)];
end

function img = make_demo_bitmap(H, W)
img = false(H, W);
img([3:5, H-4:H-2], 3:W-2) = true;
img(3:H-2, [3:5, W-4:W-2]) = true;
img = draw_char(img, 'G', 14, 18, 5);
img = draw_char(img, '4', 14, 54, 5);
img = draw_char(img, 'O', 56, 12, 3);
img = draw_char(img, 'F', 56, 33, 3);
img = draw_char(img, 'D', 56, 54, 3);
img = draw_char(img, 'M', 56, 75, 3);
end

function img = draw_char(img, ch, r0, c0, sc)
switch ch
    case 'G', pat = [0 1 1 1 0; 1 0 0 0 1; 1 0 0 0 0; 1 0 1 1 1; 1 0 0 0 1; 0 1 1 1 0];
    case '4', pat = [1 0 0 1 0; 1 0 0 1 0; 1 0 0 1 0; 1 1 1 1 1; 0 0 0 1 0; 0 0 0 1 0];
    case 'O', pat = [0 1 1 1 0; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 0 1 1 1 0];
    case 'F', pat = [1 1 1 1 1; 1 0 0 0 0; 1 1 1 1 0; 1 0 0 0 0; 1 0 0 0 0; 1 0 0 0 0];
    case 'D', pat = [1 1 1 1 0; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 1 1 1 0];
    case 'M', pat = [1 0 0 0 1; 1 1 0 1 1; 1 0 1 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1];
    otherwise, pat = zeros(6, 5);
end
blk = kron(logical(pat), true(sc, sc));
[bh, bw] = size(blk);
img(r0 : r0 + bh - 1, c0 : c0 + bw - 1) = blk;
end

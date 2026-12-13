function run_41_demo_dashboard(headless_preview)
% RUN_41_DEMO_DASHBOARD: Interactive 2x2 Image-Transmission Demo Dashboard for Live / Replay / SIM.
% Transmits a crisp 96x100 binary image (9,600 bits = 1 exact Lab 5 4-QAM OFDM frame) and displays:
%   1) RX Time-Frequency Spectrogram (see the jammer shape live!)
%   2) Equalized 4-QAM Constellation + Sync/MER/CFO readout
%   3) 48x100 Subcarrier x Symbol Error Heatmap
%   4) Decoded 96x100 Image + real-time BER & Frame-avg SIR
% Modes:
%   'SIM'       : Instant software simulation (zero hardware, works anywhere)
%   'REPLAY'    : Real 2920 clean hardware IQ (from rf_baseline.mat) + digital jammer (fail-safe backup!)
%   'LIVE USRP' : Real dual-TX USRP-2901 -> USRP-2920 OTA (905 MHz, tx_gain 30, rx_gain 20)
% Usage:
%   run_41_demo_dashboard        % Opens interactive dashboard (defaults to SIM, never transmits on startup)
%   run_41_demo_dashboard(true)  % Headless smoke-test: renders Pulse @ Frame-avg SIR +10 dB and exports PNG
if nargin < 1 || isempty(headless_preview)
    headless_preview = false;
end
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));

P = ofdm_config('M', 4);
img_tx = make_demo_bitmap(96, 100);                 % 96 x 100 = 9,600 bits = 1 4-QAM OFDM frame
tx_bits = logical(img_tx(:));
[tx_frame, tx_sym] = build_custom_frame(P, tx_bits);

% Preload real 2920 clean hardware capture if available (for REPLAY backup mode)
ref_clean = [];
bf = fullfile(root, 'results', 'rf_baseline.mat');
if exist(bf, 'file')
    B = load(bf);
    cf = B.baseline_files(contains(B.baseline_files, '_4qam'));
    if ~isempty(cf)
        [refs, ~] = rec_build_refs(cellstr(cf(1)));
        if ~isempty(refs), ref_clean = refs(1); end
    end
end

sc_names = {'Clean', 'BJ', 'PBJ_narrow', 'PBJ_half', 'Sweep', 'AJ', 'Random', 'Pulse', 'Pilot_only'};
mode_names = {'SIM (Software)', 'REPLAY (Real RX IQ)', 'LIVE USRP (905 MHz)'};

% Build GUI figure
vis = 'on';
if headless_preview, vis = 'off'; end
fig = figure('Name', 'Group 4 OFDM Anti-Jamming Demo Dashboard', 'NumberTitle', 'off', ...
    'Position', [60 40 1320 820], 'Color', 'w', 'Visible', vis, ...
    'CloseRequestFcn', @on_close);

% Top control bar
uicontrol(fig, 'Style', 'text', 'String', 'Mode:', 'Units', 'normalized', ...
    'Position', [0.02 0.945 0.045 0.03], 'BackgroundColor', 'w', 'FontWeight', 'bold', 'HorizontalAlignment', 'right');
dd_mode = uicontrol(fig, 'Style', 'popupmenu', 'String', mode_names, 'Value', 1, ...
    'Units', 'normalized', 'Position', [0.07 0.948 0.16 0.032], 'FontSize', 9);

uicontrol(fig, 'Style', 'text', 'String', 'Jammer:', 'Units', 'normalized', ...
    'Position', [0.24 0.945 0.06 0.03], 'BackgroundColor', 'w', 'FontWeight', 'bold', 'HorizontalAlignment', 'right');
dd_scn = uicontrol(fig, 'Style', 'popupmenu', 'String', sc_names, 'Value', 8, ...
    'Units', 'normalized', 'Position', [0.305 0.948 0.12 0.032], 'FontSize', 9, 'Callback', @(~,~) run_once());

lbl_sir = uicontrol(fig, 'Style', 'text', 'String', 'Frame-avg SIR: +10 dB', 'Units', 'normalized', ...
    'Position', [0.435 0.945 0.16 0.03], 'BackgroundColor', 'w', 'FontWeight', 'bold', 'HorizontalAlignment', 'right');
sl_sir = uicontrol(fig, 'Style', 'slider', 'Min', 0, 'Max', 25, 'Value', 10, ...
    'SliderStep', [1/25 5/25], 'Units', 'normalized', 'Position', [0.60 0.950 0.16 0.026], ...
    'Callback', @(~,~) run_once());

uicontrol(fig, 'Style', 'pushbutton', 'String', 'Run 1 Frame', 'Units', 'normalized', ...
    'Position', [0.775 0.944 0.095 0.038], 'FontWeight', 'bold', 'BackgroundColor', [0.2 0.6 0.9], ...
    'ForegroundColor', 'w', 'Callback', @(~,~) run_once());
uicontrol(fig, 'Style', 'togglebutton', 'String', 'Continuous', 'Units', 'normalized', ...
    'Position', [0.88 0.944 0.10 0.038], 'FontWeight', 'bold', 'Callback', @on_continuous);

lbl_status = uicontrol(fig, 'Style', 'text', 'String', 'Ready (defaults to SIM mode - safe, no RF transmission)', ...
    'Units', 'normalized', 'Position', [0.02 0.905 0.96 0.03], 'BackgroundColor', [0.95 0.97 1.0], ...
    'FontSize', 10, 'FontWeight', 'bold', 'HorizontalAlignment', 'center');

% 2x2 axes layout
ax1 = axes(fig, 'Position', [0.06 0.50 0.40 0.36]);
ax2 = axes(fig, 'Position', [0.55 0.50 0.39 0.36]);
ax3 = axes(fig, 'Position', [0.06 0.07 0.40 0.35]);
ax4 = axes(fig, 'Position', [0.55 0.07 0.39 0.35]);

% Persistent state for live USRP & frame counter
st = struct('seed', 41000, 'radio_Tx', [], 'radio_Rx', [], 'gate', NaN, 'running', false);

run_once();

if headless_preview
    fig_dir = fullfile(root, 'results', 'figures_report_visuals');
    if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end
    exportgraphics(fig, fullfile(fig_dir, '06_Demo_Dashboard_Preview.png'), 'Resolution', 150);
    delete(fig);
    fprintf('Demo dashboard preview saved to %s\n', fullfile(fig_dir, '06_Demo_Dashboard_Preview.png'));
end

    function on_continuous(src, ~)
        st.running = logical(src.Value);
        while st.running && ishandle(fig)
            run_once();
            drawnow;
            pause(0.15);
        end
    end

    function on_close(~, ~)
        st.running = false;
        release_radios();
        delete(fig);
    end

    function release_radios()
        if ~isempty(st.radio_Tx), try release(st.radio_Tx); catch, end; st.radio_Tx = []; end
        if ~isempty(st.radio_Rx), try release(st.radio_Rx); catch, end; st.radio_Rx = []; end
    end

    function run_once()
        st.seed = st.seed + 1;
        mode_idx = dd_mode.Value;
        sc_nm = sc_names{dd_scn.Value};
        favg_sir = round(sl_sir.Value);
        lbl_sir.String = sprintf('Frame-avg SIR: %+d dB', favg_sir);
        I = scenario_intf(P, sc_nm, favg_sir);

        % Acquire / simulate 1 frame
        src_str = 'SIM';
        if mode_idx == 1
            [y, inf_ch] = ch_apply(tx_frame, P, struct('intf', I, 'snr_db', 26, 'cfo_hz', 800), st.seed);
            rec = struct('rx', y, 'g', [], 'true_start', inf_ch.true_start, 'tx_bits', tx_bits, 'tx_symbols', tx_sym);
            S = rx_sync_checks(double(y(:)), rec.true_start, P); S.sync_ok = S.in_buffer;
            D = rx_demod_frame(double(y(:)), rec.true_start, P);
            seg = double(y(rec.true_start - 100 : rec.true_start + P.frame_len + 99));
            F = eval_frame(S, D, rec, P);
        elseif mode_idx == 2
            src_str = 'REPLAY (Real 2920 IQ)';
            if isempty(ref_clean)
                lbl_status.String = 'REPLAY unavailable: results/rf_baseline.mat not found. Switch to SIM.';
                return;
            end
            C_rec = struct('intf', I, 'snr_db', Inf, 'noise_end', min(ref_clean.ref_start, ref_clean.g) - 200);
            y_rec = rec_inject(ref_clean.rx, ref_clean.ref_start, P, C_rec, st.seed);
            s_rec = ref_clean.ref_start;
            tx_sym_r = reshape(qammod(double(ref_clean.tx_bits(:)), P.M, 'InputType', 'bit', 'UnitAveragePower', true), ...
                numel(P.data_idx), P.num_ofdm_sym);
            rc = struct('rx', y_rec, 'g', ref_clean.g, 'true_start', s_rec, ...
                'tx_bits', ref_clean.tx_bits, 'tx_symbols', tx_sym_r);
            S = rx_sync_checks(double(y_rec(:)), s_rec, P); S.sync_ok = S.in_buffer;
            D = rx_demod_frame(double(y_rec(:)), s_rec, P);
            seg = double(y_rec(s_rec - 100 : s_rec + P.frame_len + 99));
            F = eval_frame(S, D, rc, P);
            % Map recorded random bits onto the demo image XOR error mask so image reflects real hardware errors
            err_mask = (D.rx_bits(:) ~= rc.tx_bits(:));
            D.rx_bits = xor(tx_bits, err_mask);
        else
            src_str = 'LIVE USRP (905 MHz)';
            try
                hw = acq_default_hw(struct('tx_gain', 30, 'rx_gain', 20, 'topology', 'dual_tx_2901'));
                if isempty(st.radio_Tx)
                    lbl_status.String = 'Initializing USRP-2901 + USRP-2920...'; drawnow;
                    [st.radio_Tx, st.radio_Rx] = acq_init_radios(P, hw);
                    st.gate = calibrate_gate(st.radio_Rx, hw.gate_blocks);
                end
                txi_in = I;
                if strcmpi(I.type, 'none'), txi_in = []; end
                [x_dual, ~] = acq_txinject(tx_frame, P, txi_in, st.seed + 1e6, true);
                tx_buf = repmat(x_dual, hw.n_copies, 1);
                cap = acq_capture_raw(st.radio_Tx, st.radio_Rx, tx_buf, st.gate, P, hw);
                if cap.outcome ~= "captured"
                    lbl_status.String = sprintf('[%s] %s: %s (no trigger)', src_str, sc_nm, cap.outcome);
                    return;
                end
                S = rx_sync(double(cap.rx(:)), cap.g, P);
                if ~S.sync_ok
                    lbl_status.String = sprintf('[%s] %s @ %+d dB | SYNC FAILED', src_str, sc_nm, favg_sir);
                    return;
                end
                D = rx_demod_frame(double(cap.rx(:)), S.start, P);
                seg = double(cap.rx(max(1, S.start - 100) : min(numel(cap.rx), S.start + P.frame_len + 99)));
                rec = struct('rx', cap.rx, 'g', cap.g, 'true_start', S.start, 'tx_bits', tx_bits, 'tx_symbols', tx_sym);
                F = eval_frame(S, D, rec, P);
            catch ME
                release_radios();
                lbl_status.String = sprintf('LIVE USRP error: %s (switch to REPLAY or SIM)', ME.message);
                return;
            end
        end

        % Update status banner
        lbl_status.String = sprintf('[%s]  Jammer: %s  |  Frame-avg SIR: %+d dB (In-burst: %+.0f dB)  |  BER: %.2e (%d/%d err)  |  MER: %.1f dB  |  CFO: %.0f Hz', ...
            src_str, sc_nm, favg_sir, I.sir_db, F.ber, F.n_err, F.n_bits, F.mer_db, D.cfo_est);

        % Panel 1: Spectrogram
        axes(ax1); cla(ax1);
        [S_stft, f_ax, t_ax] = stft(seg, P.fs, 'Window', hann(64), 'OverlapLength', 48, 'FFTLength', 128);
        P_db = 20 * log10(abs(S_stft) + 1e-12); P_db = P_db - max(P_db(:));
        imagesc(ax1, t_ax * 1e3, f_ax / 1e3, P_db, [-45 0]);
        axis(ax1, 'xy'); colormap(ax1, 'turbo'); ylim(ax1, [-500 500]);
        xlabel(ax1, 'Time (ms)'); ylabel(ax1, 'Freq offset (kHz)');
        title(ax1, sprintf('1. RX Spectrogram (%s)', sc_nm), 'Interpreter', 'none');

        % Panel 2: Constellation
        axes(ax2); cla(ax2);
        evm_mat = abs(D.rx_data_pt - tx_sym);
        hi = evm_mat > 0.45;
        hold(ax2, 'on');
        scatter(ax2, real(D.rx_data_pt(~hi)), imag(D.rx_data_pt(~hi)), 10, [0.15 0.45 0.85], 'filled', 'MarkerFaceAlpha', 0.45);
        if any(hi(:))
            scatter(ax2, real(D.rx_data_pt(hi)), imag(D.rx_data_pt(hi)), 14, [0.88 0.2 0.2], 'filled', 'MarkerFaceAlpha', 0.65);
        end
        ipts = qammod((0:3)', 4, 'UnitAveragePower', true);
        plot(ax2, real(ipts), imag(ipts), 'kx', 'MarkerSize', 10, 'LineWidth', 2);
        hold(ax2, 'off'); grid(ax2, 'on'); axis(ax2, 'equal'); xlim(ax2, [-2 2]); ylim(ax2, [-2 2]);
        xlabel(ax2, 'I'); ylabel(ax2, 'Q');
        title(ax2, sprintf('2. 4-QAM Constellation (MER = %.1f dB)', F.mer_db));

        % Panel 3: 48 x 100 Error Heatmap
        axes(ax3); cla(ax3);
        imagesc(ax3, 1:P.num_ofdm_sym, P.data_subc, min(evm_mat, 1.5), [0 1.5]);
        axis(ax3, 'xy'); colormap(ax3, 'hot');
        xlabel(ax3, 'OFDM Symbol Index'); ylabel(ax3, 'Data Subcarrier');
        title(ax3, '3. 2D Subcarrier x Symbol Error Map');

        % Panel 4: Decoded 96 x 100 Image
        axes(ax4); cla(ax4);
        img_rx = reshape(D.rx_bits(:), 96, 100);
        imagesc(ax4, img_rx); colormap(ax4, 'gray'); axis(ax4, 'image');
        set(ax4, 'XTick', [], 'YTick', []);
        title(ax4, sprintf('4. Decoded 96x100 Image (BER = %.2e, %d bit errors)', F.ber, F.n_err));
    end
end

function I = scenario_intf(P, name, favg_sir_db)
S_bj = bjpbj_scenarios(P, false);
S_ext = bjpbj_scenarios(P, true);
S_pul = pulse_scenarios(P);
switch name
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
        I = S_pul(1).intf; I.sir_db = favg_sir_db - 10;   % 10% duty -> in-burst SIR is 10 dB stronger
    case 'Pilot_only'
        d = zeros(P.N_fft, 1); d(P.pilot_idx) = 1;
        I = struct('type', 'arbitrary', 'mask', d, 'sir_db', favg_sir_db);
end
end

function [frame, syms] = build_custom_frame(P, bits)
syms = reshape(qammod(double(bits(:)), P.M, 'InputType', 'bit', 'UnitAveragePower', true), ...
    numel(P.data_idx), P.num_ofdm_sym);
Xf = zeros(P.N_fft, P.num_ofdm_sym);
Xf(P.data_idx, :) = syms;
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
% Crisp high-contrast 96x100 bitmap ("G4" + "OFDM" + border) without needing Image Processing Toolbox
img = false(H, W);
img([3:5, H-4:H-2], 3:W-2) = true;
img(3:H-2, [3:5, W-4:W-2]) = true;
% Draw "G4" in top half (rows 14..46)
img = draw_char(img, 'G', 14, 18, 5);
img = draw_char(img, '4', 14, 54, 5);
% Draw "OFDM" in bottom half (rows 56..82)
img = draw_char(img, 'O', 56, 12, 3);
img = draw_char(img, 'F', 56, 33, 3);
img = draw_char(img, 'D', 56, 54, 3);
img = draw_char(img, 'M', 56, 75, 3);
end

function img = draw_char(img, ch, r0, c0, sc)
switch ch
    case 'G'
        pat = [0 1 1 1 0; 1 0 0 0 1; 1 0 0 0 0; 1 0 1 1 1; 1 0 0 0 1; 0 1 1 1 0];
    case '4'
        pat = [1 0 0 1 0; 1 0 0 1 0; 1 0 0 1 0; 1 1 1 1 1; 0 0 0 1 0; 0 0 0 1 0];
    case 'O'
        pat = [0 1 1 1 0; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 0 1 1 1 0];
    case 'F'
        pat = [1 1 1 1 1; 1 0 0 0 0; 1 1 1 1 0; 1 0 0 0 0; 1 0 0 0 0; 1 0 0 0 0];
    case 'D'
        pat = [1 1 1 1 0; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 1 1 1 0];
    case 'M'
        pat = [1 0 0 0 1; 1 1 0 1 1; 1 0 1 0 1; 1 0 0 0 1; 1 0 0 0 1; 1 0 0 0 1];
    otherwise
        pat = zeros(6, 5);
end
blk = kron(logical(pat), true(sc, sc));
[bh, bw] = size(blk);
img(r0 : r0 + bh - 1, c0 : c0 + bw - 1) = blk;
end

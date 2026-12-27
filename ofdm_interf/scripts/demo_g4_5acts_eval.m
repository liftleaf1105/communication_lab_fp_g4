function out = demo_g4_5acts_eval(action, varargin)
% DEMO_G4_5ACTS_EVAL: Unified backend for Demo_G4_5Acts_Live.mlx (5-min On-Site Live Demo).
% Supports SIM (Software), REPLAY (Real USRP-2920 IQ), and LIVE USRP (905 MHz Dual-TX).
% Includes automatic per-demo wall-clock timing (tic/toc + clock timestamp) and summary report.
%
% Commands:
%   demo_g4_5acts_eval('init', mode)
%   demo_g4_5acts_eval('demo1', sir_db, mode)                          % 1. All 10 jamming waveforms
%   demo_g4_5acts_eval('demo2', inburst_sir_db, mode)                  % 2. Clean vs STS_only vs LTS_only
%   demo_g4_5acts_eval('demo3', sir_db, f_res_hz, K_pil, def_mode, mode) % 3. K=4 Pilot_only (Standard CPE)
%   demo_g4_5acts_eval('demo4_mrc', sir_db, f_res_hz, K_pil, mode)     % 4. Pilot Protection: Standard CPE vs Blind MRC
%   demo_g4_5acts_eval('demo5_pbj', favg_sir_db, mode)                 % 5. PBJ: BJ vs PBJ_half vs PBJ_narrow (alias: demo4)
%   demo_g4_5acts_eval('demo6_im', jammer, favg_sir_db, mode)          % 6. Classical OFDM vs OFDM-IM (alias: demo5)
%   demo_g4_5acts_eval('timing')                                       % Wall-clock summary table & bar plot
%   demo_g4_5acts_eval('release')                                      % Release USRP radios

persistent ST
if isempty(ST)
    ST = struct('P', [], 'IM', [], 'img_tx', [], 'tx_bits', [], ...
        'tx_frame_cls', [], 'tx_sym_cls', [], ...
        'tx_frame_im', [], 'tx_sym_im', [], 'scram', [], ...
        'ref_clean', [], 'radio_Tx', [], 'radio_Rx', [], 'gate', NaN, ...
        'ch_imbalance_db', 0, 'clean_mer_db', NaN, ...
        'seed', 62000, 'mode', 'SIM (Software)', ...
        't_master', uint64(0), 'timings', []);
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

if strcmp(action, 'timing')
    out = report_wall_clock();
    hold_if_recording();
    return;
end

ensure_initialized();
t_sec = tic;
t_clk = char(datetime('now', 'Format', 'HH:mm:ss.SSS'));

switch action
    case 'init'
        ST.t_master = tic;
        ST.timings = struct('section', {}, 'clock', {}, 'exec_sec', {}, 'talk_budget_sec', {}, 'detail', {});
        mode_str = 'SIM (Software)';
        if ~isempty(varargin), mode_str = char(string(varargin{1})); end
        ST.mode = mode_str;
        if contains(upper(mode_str), 'LIVE')
            init_live_usrp();
            det = sprintf('LIVE USRP %.0f MHz ready (gate=%.4f)', ST.P.fc / 1e6, ST.gate);
        elseif contains(upper(mode_str), 'REPLAY')
            if isempty(ST.ref_clean)
                det = 'REPLAY fallback -> SIM (no clean capture found)';
            else
                det = 'REPLAY ready (Real USRP-2920 clean IQ)';
            end
        else
            det = 'SIM ready (SNR=25 dB, CFO=800 Hz)';
        end
        dt = toc(t_sec);
        log_timing('0. Setup', t_clk, dt, 10, det);
        fprintf('[Setup] %s | Wall-clock: %.2f s (at %s)\n', det, dt, t_clk);
        out = struct('mode', ST.mode, 'wall_sec', dt);

    case 'demo1'
        % Demo 1: All Jamming Type Waveforms (Clean + 9 jammers = 2x5 STFT fingerprint grid)
        sir_db = -5;
        mode_str = ST.mode;
        if numel(varargin) >= 1 && ~isempty(varargin{1}), sir_db = double(varargin{1}); end
        if numel(varargin) >= 2 && ~isempty(varargin{2}), mode_str = char(string(varargin{2})); end

        jlist = {'Clean', 'BJ', 'PBJ_narrow', 'PBJ_half', 'Sweep', ...
                 'AJ', 'Random', 'Pulse', 'Pilot_only', 'Spoof_STS'};
        nJ = numel(jlist);
        Rs = cell(nJ, 1);
        for k = 1:nJ
            ST.seed = ST.seed + 1;
            Rs{k} = run_single_frame('Classical 4-QAM', jlist{k}, sir_db, mode_str, ST.seed, 0, 4, false, false, true);
        end
        plot_all_10_waveforms(Rs, jlist, sir_db);
        dt = toc(t_sec);
        log_timing('1. All 10 Attackers', t_clk, dt, 0, sprintf('10 waveforms @ SIR %+g dB [%s]', sir_db, Rs{1}.src_str));
        print_wall_clock('Demo 1 (Who are the attackers? 10 Waveforms)', dt);
        out = struct('results', {Rs}, 'wall_sec', dt);
        hold_if_recording();

    case 'demo2'
        % Demo 2: Clean vs STS_only vs LTS_only (1.92% time-selective preamble attacks)
        sir_db = -8;
        mode_str = ST.mode;
        if numel(varargin) >= 1 && ~isempty(varargin{1}), sir_db = double(varargin{1}); end
        if numel(varargin) >= 2 && ~isempty(varargin{2}), mode_str = char(string(varargin{2})); end

        ST.seed = ST.seed + 1;
        r_cln = run_single_frame('Classical 4-QAM', 'Clean',    Inf,    mode_str, ST.seed,     0, 4, false, true, false);
        r_sts = run_single_frame('Classical 4-QAM', 'STS_only', sir_db, mode_str, ST.seed + 1, 0, 4, false, true, false);
        r_lts = run_single_frame('Classical 4-QAM', 'LTS_only', sir_db, mode_str, ST.seed + 2, 0, 4, false, true, false);

        plot_clean_sts_lts(r_cln, r_sts, r_lts, sir_db);
        dt = toc(t_sec);
        log_timing('2. Preamble (STS/LTS)', t_clk, dt, 0, sprintf('In-burst %+g dB (1.92%% frame)', sir_db));
        print_wall_clock('Demo 2 (Preamble: Clean vs STS vs LTS)', dt);
        out = struct('clean', r_cln, 'sts', r_sts, 'lts', r_lts, 'wall_sec', dt);
        hold_if_recording();

    case 'demo3'
        % Demo 3: Can attacking only pilots break the data? (K=4 Pilot_only, Standard CPE)
        sir_db = 4;
        f_res  = 150;
        K_pil  = 4;
        def_str = 'Standard CPE';
        mode_str = ST.mode;
        if numel(varargin) >= 1 && ~isempty(varargin{1}), sir_db   = double(varargin{1}); end
        if numel(varargin) >= 2 && ~isempty(varargin{2}), f_res    = double(varargin{2}); end
        if numel(varargin) >= 3 && ~isempty(varargin{3}), K_pil    = round(double(varargin{3})); end
        if numel(varargin) >= 4 && ~isempty(varargin{4}), def_str  = char(string(varargin{4})); end
        if numel(varargin) >= 5 && ~isempty(varargin{5}), mode_str = char(string(varargin{5})); end

        use_mrc = contains(upper(def_str), 'MRC');
        ST.seed = ST.seed + 1;
        r = run_single_frame('Classical 4-QAM', 'Pilot_only', sir_db, mode_str, ST.seed, f_res, K_pil, double(use_mrc), false, false);
        plot_pilot_anatomy(r, K_pil, f_res, def_str);
        dt = toc(t_sec);
        log_timing('3. Pilot Attack (K=4)', t_clk, dt, 0, sprintf('K=%d, f_res=%g Hz, %s, BER=%.2e', K_pil, f_res, def_str, r.ber));
        print_wall_clock(sprintf('Demo 3 (K=%d Pilot_only @ %g Hz, %s)', K_pil, f_res, def_str), dt);
        out = struct('res', r, 'wall_sec', dt);
        hold_if_recording();

    case 'demo4_mrc'
        % Demo 4 (NEW): Can we protect phase tracking? Same-frame Standard CPE vs Blind Pilot-Health MRC
        sir_db = 2;
        f_res  = 150;
        K_pil  = 2;
        mode_str = ST.mode;
        if numel(varargin) >= 1 && ~isempty(varargin{1}), sir_db   = double(varargin{1}); end
        if numel(varargin) >= 2 && ~isempty(varargin{2}), f_res    = double(varargin{2}); end
        if numel(varargin) >= 3 && ~isempty(varargin{3}), K_pil    = round(double(varargin{3})); end
        if numel(varargin) >= 4 && ~isempty(varargin{4}), mode_str = char(string(varargin{4})); end

        ST.seed = ST.seed + 1;
        r_std = run_single_frame('Classical 4-QAM', 'Pilot_only', sir_db, mode_str, ST.seed, f_res, K_pil, 2, false, false);
        if isfield(r_std, 'mrc') && ~isempty(r_std.mrc)
            r_mrc = r_std.mrc;
        else
            r_mrc = r_std;
        end
        plot_pilot_protection(r_std, r_mrc, K_pil, f_res);
        dt = toc(t_sec);
        log_timing('4. Pilot Protection (MRC)', t_clk, dt, 0, sprintf('K=%d/4 @ %g Hz: Std=%.2e -> MRC=%.2e', K_pil, f_res, r_std.ber, r_mrc.ber));
        print_wall_clock(sprintf('Demo 4 (Pilot Protection: K=%d/4, Std vs Blind MRC)', K_pil), dt);
        out = struct('standard', r_std, 'mrc', r_mrc, 'wall_sec', dt);
        hold_if_recording();

    case {'demo5_pbj', 'demo4'}
        % Demo 5: What if the jammer picks some frequencies? (BJ vs PBJ_half vs PBJ_narrow)
        sir_db = 4;
        mode_str = ST.mode;
        if numel(varargin) >= 1 && ~isempty(varargin{1}), sir_db   = double(varargin{1}); end
        if numel(varargin) >= 2 && ~isempty(varargin{2}), mode_str = char(string(varargin{2})); end

        ST.seed = ST.seed + 1;
        r_bj   = run_single_frame('Classical 4-QAM', 'BJ',         sir_db, mode_str, ST.seed,     0, 4, false, false, false);
        r_half = run_single_frame('Classical 4-QAM', 'PBJ_half',   sir_db, mode_str, ST.seed + 1, 0, 4, false, false, false);
        r_nar  = run_single_frame('Classical 4-QAM', 'PBJ_narrow', sir_db, mode_str, ST.seed + 2, 0, 4, false, false, false);

        plot_pbj_trio(r_bj, r_half, r_nar, sir_db);
        dt = toc(t_sec);
        log_timing('5. PBJ Concentration', t_clk, dt, 0, sprintf('SIR %+g dB: BJ=%.2e vs PBJ_nar=%.2e', sir_db, r_bj.ber, r_nar.ber));
        print_wall_clock('Demo 5 (PBJ: BJ vs PBJ_half vs PBJ_narrow)', dt);
        out = struct('bj', r_bj, 'pbj_half', r_half, 'pbj_narrow', r_nar, 'wall_sec', dt);
        hold_if_recording();

    case {'demo6_im', 'demo5'}
        % Demo 6: Can we defend against that? (Classical OFDM vs Interleaved OFDM-IM, 5-frame avg)
        jam = 'PBJ_narrow';
        sir_db = 9;
        mode_str = ST.mode;
        if numel(varargin) >= 1 && ~isempty(varargin{1}), jam      = char(string(varargin{1})); end
        if numel(varargin) >= 2 && ~isempty(varargin{2}), sir_db   = double(varargin{2}); end
        if numel(varargin) >= 3 && ~isempty(varargin{3}), mode_str = char(string(varargin{3})); end

        % Capture 5 quick frames per waveform (grouped so TX1 doesn't toggle every frame)
        n_avg = 5;
        cls_list = cell(n_avg, 1); im_list = cell(n_avg, 1);
        for kk = 1:n_avg
            ST.seed = ST.seed + 1;
            cls_list{kk} = run_single_frame('Classical 4-QAM',    jam, sir_db, mode_str, ST.seed, 0, 4, false, false, false);
        end
        for kk = 1:n_avg
            ST.seed = ST.seed + 1;
            im_list{kk}  = run_single_frame('OFDM-IM (Stride-12)', jam, sir_db, mode_str, ST.seed, 0, 4, false, false, false);
        end
        r_cls = pick_rep_and_avg(cls_list);
        r_im  = pick_rep_and_avg(im_list);

        plot_ofdm_vs_im(r_cls, r_im, jam, sir_db, n_avg);
        dt = toc(t_sec);
        log_timing('6. OFDM-IM Defense', t_clk, dt, 0, sprintf('%s %+g dB (5-fr): Cls=%.2e vs IM=%.2e', jam, sir_db, r_cls.ber, r_im.ber));
        print_wall_clock(sprintf('Demo 6 (OFDM vs OFDM-IM under %s, 5-fr avg)', jam), dt);
        out = struct('classical', r_cls, 'ofdm_im', r_im, 'wall_sec', dt);
        hold_if_recording();

    otherwise
        error('demo_g4_5acts_eval: unknown action "%s".', action);
end

% ===================== NESTED HELPERS =====================

    function ensure_initialized()
        if ~isempty(ST.P), return; end
        root = fileparts(fileparts(mfilename('fullpath')));
        addpath(genpath(root));

        ST.P = ofdm_config('M', 4);
        ST.IM = im_config('im_4_3_4qam', 'Interleave', true);
        ST.img_tx = make_demo_bitmap(96, 100);
        img_for_tx = flipud(ST.img_tx);   % Map top image rows to +26 (top spectrum) & bottom rows to -26 (bottom spectrum)
        ST.scram = logical(randi(RandStream('mt19937ar', 'Seed', 202604), [0 1], numel(ST.img_tx), 1));
        ST.tx_bits = xor(logical(img_for_tx(:)), ST.scram);   % PRBS scrambler (like 802.11a) prevents all-zero PAPR spikes

        [ST.tx_frame_cls, ST.tx_sym_cls] = build_custom_ofdm_frame(ST.P, ST.tx_bits);
        [ST.tx_frame_im,  ST.tx_sym_im]  = build_custom_im_frame(ST.P, ST.IM, ST.tx_bits);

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
        ST.t_master = tic;
    end

    function init_live_usrp()
        % Simple, rock-solid init matching run_60 / run_61 + automatic clean-channel hop if 905 MHz is busy
        hw = acq_default_hw(struct('tx_gain', 30, 'rx_gain', 20, 'topology', 'dual_tx_2901', ...
            'max_hw_retry', 1, 'max_blocks', 30, 'flush_quiet', 4));
        if isempty(ST.radio_Tx) || isempty(ST.radio_Rx)
            [ST.radio_Tx, ST.radio_Rx] = acq_init_radios(ST.P, hw);
            % 1) Receive-only sweep BEFORE any transmission: avoid Groups 1-3 & 5-8 (875,885,895,915,925,935,945 MHz)
            %    Sweep Group 4 (905 MHz), out-of-band 855 & 955 MHz, plus clean guard channels (860, 865, 910, 960 MHz)
            cand_fc = [905, 855, 955, 860, 865, 910, 960] * 1e6;
            try
                [T_scan, best_fc] = scan_channels(ST.radio_Rx, cand_fc, 0.35, 2);
            catch ME_scan
                fprintf('[Setup] Channel sweep UDP hiccup (%s) -> resetting RX & retrying once...\n', ME_scan.message);
                try release(ST.radio_Rx); catch, end
                pause(0.3);
                [T_scan, best_fc] = scan_channels(ST.radio_Rx, cand_fc, 0.35, 2);
            end
            fprintf('[Setup] Channel sweep (receive only, cleanest first):\n');
            disp(T_scan);
            ST.P.fc = best_fc;
            ST.radio_Tx.CenterFrequency = best_fc;    % TX has not been stepped yet, so nothing was sent
            best_pk = T_scan.worst_pk(1);
            best_g  = 4 * best_pk;
            if best_pk > 0.0060
                fprintf(2, '[Setup] WARNING: every channel is busy (best is %.0f MHz, noise_pk=%.4f). Consider REPLAY mode.\n', ...
                    best_fc/1e6, best_pk);
            else
                fprintf('[Setup] Selected %.0f MHz (noise_pk=%.4f).\n', best_fc/1e6, best_pk);
            end
            % Keep gate safely above actual room noise peak (>= 2.5*pk) and below signal (~0.015)
            ST.gate = max(min(best_g, 0.0080), 2.5 * best_pk);

            % 2) Short 2-frame TX warmup so AD9361 & USB DMA are primed, then drain RX immediately (NO pause!)
            x_warm = repmat([ST.tx_frame_cls, zeros(size(ST.tx_frame_cls))], hw.n_copies, 1);
            for w = 1:2, step(ST.radio_Tx, x_warm); end
            drain_rx_fast(ST.radio_Rx, ST.gate, 0.45);
            fprintf('[Setup] USRP-2901 + USRP-2920 initialized & primed @ %.0f MHz (gate=%.4f, noise_pk=%.4f).\n', ...
                ST.P.fc/1e6, ST.gate, best_pk);
        else
            fprintf('[Setup] Reusing open USRP radios @ %.0f MHz (0 s FPGA reload, gate=%.4f).\n', ...
                ST.P.fc/1e6, ST.gate);
        end
    end

    function drain_rx_fast(radio_Rx, gate, max_sec)
        % Fast non-pausing UDP socket drain with hard wall-clock ceiling (prevents DOO overflow & stalls).
        if nargin < 3 || isempty(max_sec), max_sec = 0.30; end
        t_start = tic;
        n_q = 0;
        for nb = 1:25
            if toc(t_start) >= max_sec, break; end
            t0 = tic;
            try
                [rcv, len, ovf] = step(radio_Rx);
            catch
                try release(radio_Rx); catch, end
                return;
            end
            dt_blk = toc(t0);
            if len == 0
                n_q = n_q + 1;
            elseif ~ovf && dt_blk >= 0.020 && max(abs(rcv(1:len))) <= gate
                n_q = n_q + 1;
            else
                n_q = 0;
            end
            if n_q >= 2
                break;
            end
        end
    end

    function log_timing(sec_name, clk_str, dt, talk_sec, det)
        if isempty(ST.timings)
            ST.timings = struct('section', {}, 'clock', {}, 'exec_sec', {}, 'talk_budget_sec', {}, 'detail', {});
        end
        idx = find(strcmp({ST.timings.section}, sec_name), 1);
        entry = struct('section', sec_name, 'clock', clk_str, 'exec_sec', dt, ...
            'talk_budget_sec', talk_sec, 'detail', det);
        if isempty(idx)
            ST.timings(end+1) = entry;
        else
            ST.timings(idx) = entry;
        end
    end

    function print_wall_clock(label, dt)
        cum_t = toc(ST.t_master);
        fprintf('[WALL-CLOCK] %-42s | Step: %5.2f s | Since Setup: %6.2f s (at %s)\n', ...
            label, dt, cum_t, char(datetime('now', 'Format', 'HH:mm:ss.SSS')));
    end

    function hold_if_recording()
        % Optional display hold when recording a demo video (set G4_DEMO_HOLD_SEC=9.5); 0 s in normal live runs
        hs = str2double(getenv('G4_DEMO_HOLD_SEC'));
        if isfinite(hs) && hs > 0
            drawnow;
            f_cur = [];
            try
                f_cur = gcf;
                movegui(f_cur, 'center');
                figure(f_cur);
                drawnow;
            catch
            end
            if ~isempty(ST.radio_Rx)
                try release(ST.radio_Rx); catch, end
            end
            pause(hs);
            if strcmp(getenv('G4_DEMO_CLOSE_AFTER_HOLD'), '1') && ~isempty(f_cur) && isvalid(f_cur)
                try close(f_cur); drawnow; catch, end
            end
        end
    end

    function T = report_wall_clock()
        if isempty(ST.timings)
            fprintf('[Timing] No demo sections have been run yet.\n');
            T = table();
            return;
        end
        secs  = string({ST.timings.section})';
        clks  = string({ST.timings.clock})';
        execs = [ST.timings.exec_sec]';
        dets  = string({ST.timings.detail})';
        cum_e = cumsum(execs);

        secs(end+1)  = "TOTAL (All Sections)";
        clks(end+1)  = string(char(datetime('now', 'Format', 'HH:mm:ss.SSS')));
        execs(end+1) = sum(execs);
        cum_e(end+1) = sum(execs(1:end-1));
        dets(end+1)  = sprintf('Wall-clock elapsed since Setup: %.2f s', toc(ST.t_master));

        T = table(secs, clks, round(execs, 2), round(cum_e, 2), dets, ...
            'VariableNames', {'Section', 'WallClock_Start', 'Exec_sec', 'Cum_Exec_sec', 'Notes'});
        fprintf('\n==================== LIVE DEMO WALL-CLOCK TIMING REPORT ====================\n');
        disp(T);
        fprintf('Total MATLAB execution time : %6.2f s\n', execs(end));
        fprintf('Actual elapsed wall-clock   : %6.2f s\n', toc(ST.t_master));
        fprintf('============================================================================\n');

        % Compact single visual timing chart (measured compute / RF execution time only)
        light_figure('Color', 'w', 'Position', [180 140 760 380]);
        lbls = string({ST.timings.section});
        ex_v = [ST.timings.exec_sec];
        n_s  = numel(lbls);

        barh(1:n_s, ex_v, 'FaceColor', [0.12 0.48 0.80]);
        set(gca, 'YTick', 1:n_s, 'YTickLabel', lbls, 'YDir', 'reverse', 'TickLabelInterpreter', 'none');
        grid on; xlabel('MATLAB Wall-Clock Execution Time (s)');
        title(sprintf('Measured Live Demo Execution Time (Total = %.2f s)', sum(ex_v)), 'FontWeight', 'bold');
        for k = 1:n_s
            text(ex_v(k) + max(ex_v)*0.02, k, sprintf('%.2f s', ex_v(k)), 'VerticalAlignment', 'middle', 'FontSize', 9.5);
        end
        xlim([0, max(ex_v) * 1.22 + 0.1]);
    end

    function R = run_single_frame(wf_name, jam_name, sir_db, mode_str, seed, f_res_hz, K_pil, use_mrc, strict_sync, is_demo1)
        if nargin < 10 || isempty(is_demo1), is_demo1 = false; end
        P = ST.P;
        IM = ST.IM;
        is_im = contains(upper(wf_name), 'IM');
        I = make_scenario_intf(P, jam_name, sir_db, K_pil);

        if is_im
            tx_frame = ST.tx_frame_im;
            tx_sym   = ST.tx_sym_im;
        else
            tx_frame = ST.tx_frame_cls;
            tx_sym   = ST.tx_sym_cls;
        end

        R = struct('waveform', wf_name, 'jammer', jam_name, ...
            'favg_sir', sir_db, 'inburst_sir', I.sir_db, ...
            'src_str', 'SIM', 'sync_ok', false, 'real_sync_ok', false, ...
            'ber', NaN, 'n_err', NaN, 'n_bits', numel(ST.tx_bits), ...
            'mer_db', NaN, 'cfo_est', NaN, 'lts_sim', NaN, ...
            'seg', [], 'rx_eq', [], 'tx_sym', tx_sym, ...
            'evm_mat', [], 'ber_sc', zeros(48, 1), 'spec_db', zeros(64, 1), ...
            'img_rx', false(96, 100), 'is_im', is_im, 'K_pil', K_pil, ...
            'f_res_hz', f_res_hz, 'use_mrc', use_mrc);

        use_live   = contains(upper(mode_str), 'LIVE');
        use_replay = contains(upper(mode_str), 'REPLAY') && ~isempty(ST.ref_clean);

        pay_idx = (P.n_pad + 321) : (P.n_pad + 320 + P.num_ofdm_sym * P.N_sym);
        rot_pay = exp(1j * 2 * pi * f_res_hz * (0 : numel(pay_idx) - 1)' / P.fs);

        if use_live
            hw = acq_default_hw(struct('tx_gain', 30, 'rx_gain', 20, 'topology', 'dual_tx_2901', ...
                'max_hw_retry', 1, 'max_blocks', 30, 'flush_quiet', 4));
            if isempty(ST.radio_Tx), init_live_usrp(); end
            R.src_str = sprintf('LIVE USRP (%.0f MHz)', ST.P.fc / 1e6);
            txi_in = I;
            if strcmpi(I.type, 'none')
                txi_in = [];
            end
            % Direct nominal TX SIR — exact same convention as run_39 / run_43 / run_60!
            [x_dual, tx_info] = acq_txinject(tx_frame, P, txi_in, seed + 1e6, true);
            if strict_sync && ~isempty(txi_in)
                % The 2901 starts TX2 later than TX1 by a random 44-103 samples (measured over the air,
                % typically ~60). Send the 160-sample preamble jammer 60 samples early so that it lands on
                % the STS / LTS it is aimed at (the 100 leading zeros leave room for the shift).
                x_dual(:, 2) = circshift(x_dual(:, 2), -60);
            end
            if f_res_hz ~= 0
                x_dual(pay_idx, :) = x_dual(pay_idx, :) .* rot_pay;
                pk = max([abs(real(x_dual(:))); abs(imag(x_dual(:)))]);
                if pk > 0.99, x_dual = x_dual * (0.99 / pk); end
            end

            % Fast non-pausing UDP drain (max 0.25 s) so we ALWAYS capture the CURRENT waveform
            drain_rx_fast(ST.radio_Rx, ST.gate, 0.25);

            % Higher retry cap ("retry until clean valid frame") + strict per-frame wall-clock ceiling (4.5 s)
            is_clean_jam = strcmpi(jam_name, 'Clean');
            is_lts_jam   = strcmpi(jam_name, 'LTS_only');
            is_sts_jam   = strcmpi(jam_name, 'STS_only');
            max_tries = 12;
            if strict_sync && is_lts_jam
                max_tries = 10;   % Retry until we capture a well-aligned LTS_only frame with LTS hit
            end
            best_cap = []; best_S = []; best_score = -Inf; best_pay_ok = false;
            gate_cur = ST.gate;
            live_ok = false;
            tx_buf = repmat(x_dual, hw.n_copies, 1);
            t_frame_cap = tic;
            t_cap_lim = 4.5;
            if is_demo1, t_cap_lim = 2.5; end
            n_hw_fail = 0;

            try
                for rec = 1:max_tries
                    if rec > 1 && toc(t_frame_cap) > t_cap_lim
                        break;
                    end
                    cap = acq_capture_raw(ST.radio_Tx, ST.radio_Rx, tx_buf, gate_cur, P, hw);
                    if cap.outcome == "hw_failed"
                        n_hw_fail = n_hw_fail + 1;
                        if n_hw_fail >= 2
                            try release(ST.radio_Rx); catch, end
                            n_hw_fail = 0;
                        end
                        drain_rx_fast(ST.radio_Rx, gate_cur, 0.25);
                        continue;
                    end
                    n_hw_fail = 0;
                    if cap.outcome == "no_trigger"
                        gate_cur = max(0.0012, gate_cur * 0.75);
                        continue;
                    end
                    rx_d = double(cap.rx(:));
                    S = rx_sync(rx_d, cap.g, P);
                    pay_ok = check_payload_present(rx_d, S, P, gate_cur);

                    % Score prefers: payload present -> sync_ok -> high lts_sim & peak_ratio
                    lts_v = max(get_field_or(S, 'lts_sim', 0), 0);
                    if strict_sync && is_lts_jam
                        % For LTS_only, prefer aligned frame where LTS was genuinely disrupted
                        sc = 1000 * double(pay_ok && S.in_buffer) + 20 * double(lts_v < 0.88) + min(S.peak_ratio, 20);
                    else
                        sc = 1000 * double(pay_ok && S.in_buffer) + 100 * double(S.sync_ok) + 10 * lts_v + min(S.peak_ratio, 20);
                    end
                    if sc > best_score
                        best_score = sc; best_cap = cap; best_S = S; best_pay_ok = pay_ok;
                    end

                    if is_clean_jam || (strict_sync && is_sts_jam)
                        if S.sync_ok && pay_ok
                            live_ok = true;
                            break;
                        end
                    elseif strict_sync && is_lts_jam
                        if S.in_buffer && isfinite(S.start) && pay_ok && (S.peak_ratio > 3.5) && (lts_v < 0.88)
                            live_ok = true;
                            break;
                        end
                    else
                        % Non-preamble jammers: require payload present AND either full sync or solid LTS lock
                        if pay_ok && (S.sync_ok || (S.in_buffer && isfinite(S.start) && S.peak_ratio > 6 && lts_v > 0.65))
                            live_ok = true;
                            break;
                        end
                    end
                end
            catch ME
                fprintf('[LIVE Backup] Hardware exception (%s) -> seamless fallback to REPLAY.\n', ME.message);
                live_ok = false;
            end

            if ~isempty(best_cap) && ~isempty(best_S)
                cap = best_cap; S = best_S;
                R.real_sync_ok = S.sync_ok;
                R.lts_sim = get_field_or(S, 'lts_sim', NaN);
                % Clean & STS_only MUST pass strict sync + payload check; jammed waveforms require payload present
                relaxed_ok = (~is_clean_jam) && best_pay_ok && S.in_buffer && isfinite(S.start) && (S.peak_ratio > 3.5);
                if (S.sync_ok && best_pay_ok) || (relaxed_ok && (~strict_sync || is_lts_jam))
                    R.sync_ok = true;
                    R = decode_and_pack(R, double(cap.rx(:)), S.start, P, IM, ST.tx_bits, tx_sym, is_im, false, ST.scram, use_mrc);
                    return;
                elseif strict_sync && is_lts_jam && best_pay_ok
                    s_vis = cap.g;
                    if S.in_buffer && isfinite(S.start), s_vis = S.start; end
                    R.seg = double(cap.rx(max(1, s_vis - 100) : min(numel(cap.rx), s_vis + P.frame_len + 99)));
                    return;
                end
            end

            % Last-resort zero-crash safety airbag: fall back seamlessly to REPLAY/SIM
            if ~live_ok
                b_lts = NaN; b_pkr = NaN;
                if ~isempty(best_S)
                    b_lts = get_field_or(best_S, 'lts_sim', NaN);
                    b_pkr = get_field_or(best_S, 'peak_ratio', NaN);
                end
                fprintf('[LIVE Backup] %s failed after %d tries (lts_sim=%.2f, peak_ratio=%.1f, pay_ok=%d, backoff=%.1f dB) -> REPLAY backup.\n', ...
                    jam_name, max_tries, b_lts, b_pkr, double(best_pay_ok), tx_info.backoff_db);
                R = run_single_frame(wf_name, jam_name, sir_db, 'REPLAY (Real 2920 IQ)', seed, f_res_hz, K_pil, use_mrc, strict_sync, is_demo1);
                R.src_str = 'LIVE->REPLAY Backup';
                return;
            end

        elseif use_replay && ~is_im
            R.src_str = 'REPLAY (Real 2920 IQ)';
            I_sim = I;
            if ~strcmpi(I_sim.type, 'none')
                % Align REPLAY/SIM (no TX2 antenna loss) with LIVE nominal TX SIR parameters
                I_sim.sir_db = I_sim.sir_db + 6;
            end
            C_rec = struct('intf', I_sim, 'snr_db', Inf, ...
                'noise_end', min(ST.ref_clean.ref_start, ST.ref_clean.g) - 200);
            y_rec = rec_inject(ST.ref_clean.rx, ST.ref_clean.ref_start, P, C_rec, seed);
            s_rec = ST.ref_clean.ref_start;
            if f_res_hz ~= 0
                pr = (s_rec + 320) : (s_rec + 319 + P.num_ofdm_sym * P.N_sym);
                y_rec(pr) = y_rec(pr) .* rot_pay;
            end
            S_chk = rx_sync_checks(double(y_rec(:)), s_rec, P);
            R.lts_sim = get_field_or(S_chk, 'lts_sim', NaN);
            R.real_sync_ok = S_chk.sync_ok;
            R.sync_ok = S_chk.in_buffer;
            if ~R.sync_ok, return; end
            tx_sym_r = reshape(qammod(double(ST.ref_clean.tx_bits(:)), P.M, ...
                'InputType', 'bit', 'UnitAveragePower', true), numel(P.data_idx), P.num_ofdm_sym);
            R = decode_and_pack(R, double(y_rec(:)), s_rec, P, IM, ...
                ST.ref_clean.tx_bits(:), tx_sym_r, false, true, logical(ST.img_tx(:)), use_mrc);

        else
            if use_replay && is_im
                R.src_str = 'REPLAY-matched SIM (24 dB)';
                snr_sim = 24;
            else
                R.src_str = 'SIM';
                snr_sim = 25;
            end
            I_sim = I;
            if ~strcmpi(I_sim.type, 'none')
                I_sim.sir_db = I_sim.sir_db + 6;
            end
            [y, inf_ch] = ch_apply(tx_frame, P, struct('intf', I_sim, 'snr_db', snr_sim, 'cfo_hz', 800), seed);
            s_sim = inf_ch.true_start;
            if f_res_hz ~= 0
                pr = (s_sim + 320) : (s_sim + 319 + P.num_ofdm_sym * P.N_sym);
                y(pr) = y(pr) .* rot_pay;
            end
            S_chk = rx_sync_checks(double(y(:)), s_sim, P);
            R.lts_sim = get_field_or(S_chk, 'lts_sim', NaN);
            R.real_sync_ok = S_chk.sync_ok;
            R.sync_ok = S_chk.in_buffer;
            if ~R.sync_ok, return; end
            R = decode_and_pack(R, double(y(:)), s_sim, P, IM, ST.tx_bits, tx_sym, is_im, false, ST.scram, use_mrc);
            if strict_sync && ~R.real_sync_ok && strcmp(jam_name, 'STS_only')
                % Keep real_sync_ok flag visible in title while showing actual forced-demod impact
            end
        end
    end

    function R_out = pick_rep_and_avg(R_cell)
        % Picks median-BER synced frame for visual display and averages BER/MER across valid frames
        n = numel(R_cell);
        ok = cellfun(@(r) r.sync_ok && isfinite(r.ber), R_cell);
        if ~any(ok)
            R_out = R_cell{1};
            return;
        end
        valid = R_cell(ok);
        bers = cellfun(@(r) r.ber, valid);
        mers = cellfun(@(r) r.mer_db, valid);
        [~, idx] = min(abs(bers - median(bers)));
        R_out = valid{idx};
        R_out.ber    = mean(bers);
        R_out.mer_db = mean(mers);
        R_out.n_err  = round(R_out.ber * R_out.n_bits);
    end
end

% ===================== STANDALONE DSP & PLOTTING =====================

function R = decode_and_pack(R, rx_vec, s_idx, P, IM, ref_bits, ref_sym, is_im, xor_to_demo, demo_bits, use_mrc)
n_tot = numel(rx_vec);
seg = rx_vec(max(1, s_idx - 100) : min(n_tot, s_idx + P.frame_len + 99));
R.seg = seg;

% Extract per-subcarrier average power spectrum + pilots
rx = double(rx_vec(s_idx - 100 : s_idx + 320 + P.num_ofdm_sym * P.N_sym - 1 + 100));
rx = rx(:);
rx = rx - mean(rx(11:90));
nn = (0:length(rx)-1)';

if ~is_im
    D = rx_demod_frame(rx_vec, s_idx, P);
    cfo_est = D.cfo_est;
    rx_cfo = rx .* exp(-1j * 2 * pi * cfo_est * nn * P.Ts);
    Y_pil = zeros(numel(P.pilot_idx), P.num_ofdm_sym);
    Y_pow = zeros(P.N_fft, 1);
    for k = 1:P.num_ofdm_sym
        st = 421 + (k - 1) * P.N_sym;
        Y = fftshift(fft(rx_cfo(st + P.N_cp : st + P.N_sym - 1)));
        Y_pil(:, k) = (Y(P.pilot_idx) ./ D.H_avg(P.pilot_idx)) .* P.pilot_seq(:);
        Y_pow = Y_pow + abs(Y).^2;
    end
    R.spec_db = 10 * log10(Y_pow / P.num_ofdm_sym + 1e-12);
    R.mrc_w   = [0.25; 0.25; 0.25; 0.25];

    if double(use_mrc) == 1
        [rx_eq, rx_bits, w] = apply_blind_mrc(D, Y_pil, P);
        R.mrc_w = w;
    else
        rx_eq   = D.rx_data_pt;
        rx_bits = logical(D.rx_bits(:));
    end
else
    x  = rx(117 : 244);
    y  = rx(133 : 260);
    cfo_coarse = angle(sum(conj(x) .* y)) / (2 * pi * 16 * P.Ts);
    rx_c = rx .* exp(-1j * 2 * pi * cfo_coarse * nn * P.Ts);
    l1 = rx_c(293 : 356);
    l2 = rx_c(357 : 420);
    cfo_est = cfo_coarse + angle(sum(conj(l1) .* l2)) / (2 * pi * 64 * P.Ts);
    rx_cfo = rx .* exp(-1j * 2 * pi * cfo_est * nn * P.Ts);

    active_subc = [-26:-1, 1:26] + 33;
    L1_rx = fftshift(fft(rx_cfo(293 : 356)));
    L2_rx = fftshift(fft(rx_cfo(357 : 420)));
    H_avg = zeros(64, 1);
    H_avg(active_subc) = (L1_rx(active_subc) + L2_rx(active_subc)) ./ P.L(active_subc) / 2;

    Y_pt = zeros(numel(P.data_idx), P.num_ofdm_sym);
    Y_pow = zeros(P.N_fft, 1);
    for k = 1:P.num_ofdm_sym
        st = 421 + (k - 1) * P.N_sym;
        Y = fftshift(fft(rx_cfo(st + P.N_cp : st + P.N_sym - 1)));
        cpe = angle(sum(Y(P.pilot_idx) ./ H_avg(P.pilot_idx) .* P.pilot_seq(:)));
        Y_pt(:, k) = Y(P.data_idx) .* exp(-1j * cpe);
        Y_pow = Y_pow + abs(Y).^2;
    end
    R.spec_db = 10 * log10(Y_pow / P.num_ofdm_sym + 1e-12);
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

if ~is_im
    err_mat = squeeze(sum(reshape(err_mask, log2(P.M), numel(P.data_idx), P.num_ofdm_sym), 1));
    R.ber_sc = sum(err_mat, 2) / (P.num_ofdm_sym * log2(P.M));
end

if xor_to_demo
    err_2d = flipud(reshape(err_mask, 96, 100));
    R.img_rx = xor(logical(reshape(demo_bits, 96, 100)), err_2d);
elseif ~isempty(demo_bits)
    disp_bits = xor(rx_bits(:), logical(demo_bits(:)));   % Descramble PRBS
    R.img_rx = flipud(reshape(disp_bits, 96, 100));       % Flip back so top of spectrum (+26) = top of "G4 / OFDM"
else
    R.img_rx = flipud(reshape(rx_bits, 96, 100));
end

% Pair mode (use_mrc == 2): also demodulate the EXACT SAME captured IQ frame with Blind Pilot-Health MRC
if ~is_im && double(use_mrc) == 2
    R_m = R;
    R_m.use_mrc = true;
    [rx_eq_m, rx_bits_m, w_m] = apply_blind_mrc(D, Y_pil, P);
    em_m = (rx_bits_m(:) ~= logical(ref_bits(:)));
    R_m.mrc_w   = w_m;
    R_m.n_err   = sum(em_m);
    R_m.n_bits  = numel(ref_bits);
    R_m.ber     = R_m.n_err / R_m.n_bits;
    R_m.rx_eq   = rx_eq_m;
    R_m.evm_mat = abs(rx_eq_m - ref_sym);
    ep_m = mean(abs(rx_eq_m(:) - ref_sym(:)).^2);
    R_m.mer_db  = 10 * log10(sig_pow / max(ep_m, 1e-12));
    if xor_to_demo
        R_m.img_rx = xor(logical(reshape(demo_bits, 96, 100)), flipud(reshape(em_m, 96, 100)));
    elseif ~isempty(demo_bits)
        R_m.img_rx = flipud(reshape(xor(rx_bits_m(:), logical(demo_bits(:))), 96, 100));
    else
        R_m.img_rx = flipud(reshape(rx_bits_m, 96, 100));
    end
    R.mrc = R_m;
end
end

function [rx_eq, rx_bits, w] = apply_blind_mrc(D, Y_pil, P)
amp_err = mean((abs(Y_pil) - 1).^2, 2);
lts_err = abs(D.H_lts1(P.pilot_idx) - D.H_lts2(P.pilot_idx)).^2 ./ (2 * abs(D.H_avg(P.pilot_idx)).^2 + 1e-9);
sig2 = amp_err + lts_err;
w = 1 ./ (sig2 + 1e-4);
if min(sig2) < 0.08
    w(sig2 > max(5 * min(sig2), 0.06)) = 0;
end
if sum(w) <= 0, w = ones(4, 1); end
w = w / sum(w);
cpe_mrc = angle((w.' * Y_pil).');
rx_eq = D.rx_data_eq .* exp(-1j * cpe_mrc.');
rx_bits = logical(qamdemod(rx_eq(:), P.M, 'OutputType', 'bit', 'UnitAveragePower', true));
end

% ===================== DEMO PLOTS =====================

function f = light_figure(varargin)
% Figure in the light theme even if MATLAB uses the dark theme (R2025a+), which prints pale text on white
f = figure(varargin{:});
if isprop(f, 'Theme'), f.Theme = 'light'; end
end

function plot_all_10_waveforms(Rs, jlist, sir_db)
light_figure('Color', 'w', 'Position', [40 60 1280 560]);
tiledlayout(2, 5, 'TileSpacing', 'compact', 'Padding', 'compact');
for k = 1:numel(Rs)
    nexttile(k);
    R = Rs{k};
    if ~isempty(R.seg)
        [S_stft, f_ax, t_ax] = stft(R.seg, 1e6, 'Window', hann(64), 'OverlapLength', 48, 'FFTLength', 128);
        P_db = 20 * log10(abs(S_stft) + 1e-12);
        P_db = P_db - max(P_db(:));
        imagesc(t_ax * 1e3, f_ax / 1e3, P_db, [-32 0]);
        axis xy; colormap(gca, 'turbo'); ylim([-500 500]);
    end
    if k == 1 || k == 6, ylabel('Freq (kHz)'); end
    if k >= 6, xlabel('Time (ms)'); end
    bkp_tag = '';
    if contains(R.src_str, 'Backup')
        bkp_tag = ' [REPLAY]';
    end
    if strcmp(jlist{k}, 'Clean')
        ttl = sprintf('Clean | BER=%.1e%s', R.ber, bkp_tag);
    elseif isnan(R.ber)
        ttl = sprintf('%s | SYNC FAIL%s', jlist{k}, bkp_tag);
    else
        ttl = sprintf('%s | BER=%.2e%s', jlist{k}, R.ber, bkp_tag);
    end
    title(ttl, 'Interpreter', 'none', 'FontSize', 9.5, 'FontWeight', 'bold');
end
cb = colorbar;
cb.Layout.Tile = 'east';
cb.Label.String = 'Normalized STFT Power (dB, rel. peak)  [Blue = Noise Floor, Red = Peak Power]';
cb.Label.FontSize = 9.5;
cb.Label.FontWeight = 'bold';
n_bkp = sum(cellfun(@(r) contains(r.src_str, 'Backup'), Rs));
hdr_src = Rs{1}.src_str;
for k = 1:numel(Rs)
    if ~contains(Rs{k}.src_str, 'Backup')
        hdr_src = Rs{k}.src_str;
        break;
    end
end
if n_bkp > 0 && ~contains(hdr_src, 'Backup')
    hdr_src = sprintf('%s, %d/%d REPLAY', hdr_src, n_bkp, numel(Rs));
end
sgtitle(sprintf('Demo 1 — All 10 Jamming Type Waveforms (STFT Fingerprints @ Frame-avg SIR %+g dB, [%s])', ...
    sir_db, hdr_src), 'FontSize', 12.5, 'FontWeight', 'bold', 'Interpreter', 'none');
end

function plot_clean_sts_lts(r_cln, r_sts, r_lts, sir_db)
light_figure('Color', 'w', 'Position', [60 60 1240 620]);
tiledlayout(2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
items = {r_cln, r_sts, r_lts};
names = {'Clean (No Jammer)', ...
    sprintf('STS_only (1.92%% frame, TX %+g dB)', sir_db), ...
    sprintf('LTS_only (1.92%% frame, TX %+g dB)', sir_db)};

% Common Y-axis ceiling across all 3 preamble envelopes so STS/LTS spikes stand out visually
y_max = 0.015;
for k = 1:3
    if ~isempty(items{k}.seg)
        n_s = min(1000, numel(items{k}.seg));
        y_max = max(y_max, max(abs(items{k}.seg(1:n_s))) * 1.15);
    end
end

for k = 1:3
    R = items{k};
    % Row 1: Zoomed Preamble Envelope (0..1.0 ms)
    nexttile(k);
    if ~isempty(R.seg)
        n_show = min(1000, numel(R.seg));
        t_ms = (0:n_show-1) / 1e3;
        plot(t_ms, abs(R.seg(1:n_show)), 'LineWidth', 1.0, 'Color', [0.12 0.45 0.78]); hold on;
        patch([0.10 0.26 0.26 0.10], [0 0 y_max y_max], [0.95 0.65 0.15], 'FaceAlpha', 0.16, 'EdgeColor', 'none');
        patch([0.26 0.42 0.42 0.26], [0 0 y_max y_max], [0.85 0.20 0.20], 'FaceAlpha', 0.16, 'EdgeColor', 'none');
        xline(0.10, 'k:', 'STS'); xline(0.26, 'k:', 'LTS'); xline(0.42, 'k:', 'Payload');
        hold off; grid on; xlim([0 1.0]); ylim([0 y_max]);
        xlabel('Time (ms) — Zoomed Preamble');
        if k == 1, ylabel('|IQ| amplitude'); end
    end
    if R.real_sync_ok
        title(sprintf('%s\n[SYNC PASS | LTS sim = %.2f]', names{k}, R.lts_sim), ...
            'Interpreter', 'none', 'FontWeight', 'bold', 'Color', [0.05 0.42 0.18]);
    else
        title(sprintf('%s\n[PREAMBLE KILLED! | LTS sim = %.2f < 0.90]', names{k}, R.lts_sim), ...
            'Interpreter', 'none', 'FontWeight', 'bold', 'Color', [0.80 0.10 0.10]);
    end

    % Row 2: Decoded "G4 / OFDM" Image (shows forced-demod snow when LTS_only breaks preamble!)
    nexttile(k + 3);
    if R.sync_ok
        imagesc(R.img_rx); colormap(gca, 'gray'); axis image; set(gca, 'XTick', [], 'YTick', []);
        if R.real_sync_ok
            title(sprintf('BER = %.2e | MER = %.1f dB\n(%d / %d bit errors)', R.ber, R.mer_db, R.n_err, R.n_bits), ...
                'FontWeight', 'bold');
        else
            title(sprintf('Real RX Drops Frame -> Forced Demod: BER = %.2e\nH_est Corrupted: MER = %.1f dB (%d / %d err)', ...
                R.ber, R.mer_db, R.n_err, R.n_bits), 'FontWeight', 'bold', 'Color', [0.80 0.10 0.10]);
        end
    else
        text(0.5, 0.5, {'REAL RX DROPS FRAME', '(LTS CORRUPTED)', sprintf('LTS sim = %.2f < 0.90', R.lts_sim)}, ...
            'HorizontalAlignment', 'center', 'FontSize', 13, 'FontWeight', 'bold', 'Color', [0.85 0.15 0.15]);
        axis off;
    end
end
sgtitle(sprintf('Demo 2 — Preamble Vulnerability: Clean vs. STS_only vs. LTS_only (1.92%% Duty, TX In-burst %+g dB) [%s]', ...
    sir_db, r_cln.src_str), 'FontSize', 12.5, 'FontWeight', 'bold', 'Interpreter', 'none');
end

function plot_pilot_anatomy(R, K_pil, f_res, def_str)
light_figure('Color', 'w', 'Position', [70 60 1200 720]);
if ~R.sync_ok
    text(0.5, 0.5, {'FRAME LOST', '(SYNC FAILED)'}, 'HorizontalAlignment', 'center', ...
        'FontSize', 16, 'FontWeight', 'bold', 'Color', [0.85 0.15 0.15]);
    axis off;
    title(sprintf('Demo 3 — K=%d Pilot_only @ f_res=%g Hz, SIR %+g dB (%s) [%s]', ...
        K_pil, f_res, R.favg_sir, def_str, R.src_str), 'Interpreter', 'none');
    return;
end
tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
subc_d = [-26:-22,-20:-8,-6:-1,1:6,8:20,22:26];

% 1. Per-Subcarrier BER Profile (with 4 pilot red dashed lines)
nexttile(1);
bar(subc_d, R.ber_sc, 'FaceColor', [0.2 0.45 0.78]); hold on;
xline([-21 -7 7 21], 'r--', 'LineWidth', 1.1);
hold off; grid on; xlim([-28 28]);
xlabel('Data Subcarrier Index (red dashed = 4 pilots)'); ylabel('Per-Subcarrier BER');
title('1. Frequency-Domain Damage Profile (0 data tones jammed!)');

% 2. Equalized Constellation
nexttile(2);
hi = R.evm_mat > 0.45;
hold on;
scatter(real(R.rx_eq(~hi)), imag(R.rx_eq(~hi)), 10, [0.15 0.45 0.85], 'filled', 'MarkerFaceAlpha', 0.45, 'DisplayName', 'Clean / low-error');
if any(hi(:))
    scatter(real(R.rx_eq(hi)), imag(R.rx_eq(hi)), 14, [0.88 0.2 0.2], 'filled', 'MarkerFaceAlpha', 0.65, 'DisplayName', 'Jammed / high-error');
end
ipts = qammod((0:3)', 4, 'UnitAveragePower', true);
plot(real(ipts), imag(ipts), 'kx', 'MarkerSize', 10, 'LineWidth', 2, 'DisplayName', 'Ideal 4-QAM');
hold off; grid on; axis equal; xlim([-2 2]); ylim([-2 2]);
xlabel('In-Phase (I)'); ylabel('Quadrature (Q)'); legend('Location', 'northeast', 'FontSize', 8);
title(sprintf('2. Equalized Constellation (MER = %.1f dB)', R.mer_db));

% 3. 2D Time-Frequency Error Heatmap
nexttile(3);
imagesc(1:size(R.evm_mat,2), subc_d, min(R.evm_mat, 1.5), [0 1.5]);
axis xy; colormap(gca, 'hot'); cb = colorbar; cb.Label.String = 'Symbol Error |e|';
xlabel('OFDM Symbol Index (time ->)'); ylabel('Data Subcarrier Index');
title('3. 2D Time-Frequency Error Heatmap (Vertical CPE Stripes)');

% 4. Decoded "G4 / OFDM" Image
nexttile(4);
imagesc(R.img_rx); colormap(gca, 'gray'); axis image; set(gca, 'XTick', [], 'YTick', []);
title(sprintf('4. Decoded "G4 / OFDM" Image\nBER = %.2e (%d / %d bit errors)', R.ber, R.n_err, R.n_bits), ...
    'FontWeight', 'bold');

sgtitle(sprintf('Demo 3 — K=%d Pilot_only @ f_res=%g Hz, SIR %+g dB (%s) [%s]', ...
    K_pil, f_res, R.favg_sir, def_str, R.src_str), 'FontSize', 12.5, 'FontWeight', 'bold', 'Interpreter', 'none');
end

function plot_pilot_protection(r_std, r_mrc, K_pil, f_res)
light_figure('Color', 'w', 'Position', [70 60 1180 660]);
if ~r_std.sync_ok
    text(0.5, 0.5, {'FRAME LOST', '(SYNC FAILED)'}, 'HorizontalAlignment', 'center', ...
        'FontSize', 16, 'FontWeight', 'bold', 'Color', [0.85 0.15 0.15]);
    axis off;
    return;
end
tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
ipts = qammod((0:3)', 4, 'UnitAveragePower', true);

% 1. Top-Left: Standard CPE Constellation
nexttile(1);
hi1 = r_std.evm_mat > 0.45;
hold on;
scatter(real(r_std.rx_eq(~hi1)), imag(r_std.rx_eq(~hi1)), 10, [0.15 0.45 0.85], 'filled', 'MarkerFaceAlpha', 0.45, 'DisplayName', 'Clean / low-error');
if any(hi1(:))
    scatter(real(r_std.rx_eq(hi1)), imag(r_std.rx_eq(hi1)), 14, [0.88 0.2 0.2], 'filled', 'MarkerFaceAlpha', 0.65, 'DisplayName', 'Jammed / high-error');
end
plot(real(ipts), imag(ipts), 'kx', 'MarkerSize', 10, 'LineWidth', 2, 'DisplayName', 'Ideal 4-QAM');
hold off; grid on; axis equal; xlim([-2 2]); ylim([-2 2]);
xlabel('In-Phase (I)'); ylabel('Quadrature (Q)'); legend('Location', 'northeast', 'FontSize', 8);
title(sprintf('Standard CPE (Equal Pilot Weights [0.25, 0.25, 0.25, 0.25])\nMER = %.1f dB', r_std.mer_db), ...
    'FontWeight', 'bold', 'Color', [0.78 0.12 0.12]);

% 2. Top-Right: Blind Pilot-Health MRC Constellation
nexttile(2);
hi2 = r_mrc.evm_mat > 0.45;
hold on;
scatter(real(r_mrc.rx_eq(~hi2)), imag(r_mrc.rx_eq(~hi2)), 10, [0.15 0.45 0.85], 'filled', 'MarkerFaceAlpha', 0.45, 'DisplayName', 'Clean / low-error');
if any(hi2(:))
    scatter(real(r_mrc.rx_eq(hi2)), imag(r_mrc.rx_eq(hi2)), 14, [0.88 0.2 0.2], 'filled', 'MarkerFaceAlpha', 0.65, 'DisplayName', 'Jammed / high-error');
end
plot(real(ipts), imag(ipts), 'kx', 'MarkerSize', 10, 'LineWidth', 2, 'DisplayName', 'Ideal 4-QAM');
hold off; grid on; axis equal; xlim([-2 2]); ylim([-2 2]);
xlabel('In-Phase (I)'); ylabel('Quadrature (Q)'); legend('Location', 'northeast', 'FontSize', 8);
w = r_mrc.mrc_w(:);
title(sprintf('Blind Pilot-Health MRC (Auto Weights [%.2f, %.2f, %.2f, %.2f])\nMER = %.1f dB  (+%.1f dB gain!)', ...
    w(1), w(2), w(3), w(4), r_mrc.mer_db, r_mrc.mer_db - r_std.mer_db), ...
    'FontWeight', 'bold', 'Color', [0.05 0.45 0.18]);

% 3. Bottom-Left: Standard CPE Image
nexttile(3);
imagesc(r_std.img_rx); colormap(gca, 'gray'); axis image; set(gca, 'XTick', [], 'YTick', []);
title(sprintf('Standard CPE — Decoded "G4 / OFDM"\nBER = %.2e (%d / %d bit errors)', ...
    r_std.ber, r_std.n_err, r_std.n_bits), 'FontWeight', 'bold', 'Color', [0.78 0.12 0.12]);

% 4. Bottom-Right: Blind MRC Image
nexttile(4);
imagesc(r_mrc.img_rx); colormap(gca, 'gray'); axis image; set(gca, 'XTick', [], 'YTick', []);
if r_mrc.n_err == 0 && r_std.n_err > 0
    badge = sprintf('RESCUED! 0 errors (saved %d bits)', r_std.n_err);
elseif r_mrc.ber > 0
    badge = sprintf('BER %.1fx lower (%d -> %d err)', r_std.ber / r_mrc.ber, r_std.n_err, r_mrc.n_err);
else
    badge = '0 bit errors';
end
title(sprintf('Blind Pilot-Health MRC — Decoded "G4 / OFDM"\nBER = %.2e (%s)', r_mrc.ber, badge), ...
    'FontWeight', 'bold', 'Color', [0.05 0.45 0.18]);

sgtitle(sprintf('Demo 4 — Pilot Protection: Standard CPE vs. Blind MRC (K=%d/4 Pilots @ %g Hz, Same Frame) [%s]', ...
    K_pil, f_res, r_std.src_str), 'FontSize', 12.2, 'FontWeight', 'bold', 'Interpreter', 'none');
end

function plot_pbj_trio(r_bj, r_half, r_nar, sir_db)
light_figure('Color', 'w', 'Position', [60 60 1240 620]);
tiledlayout(2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
subc_d = [-26:-22,-20:-8,-6:-1,1:6,8:20,22:26];
items = {r_bj, r_half, r_nar};
lbls  = {'BJ (48/48 tones, +0 dB)', 'PBJ_half (24/48 tones, +3.0 dB)', 'PBJ_narrow (7/48 tones, +8.7 dB)'};

for k = 1:3
    R = items{k};
    nexttile(k);
    if R.sync_ok
        imagesc(1:size(R.evm_mat,2), subc_d, min(R.evm_mat, 1.5), [0 1.5]);
        axis xy; colormap(gca, 'hot');
        xlabel('OFDM Symbol Index');
        if k == 1, ylabel('Data Subcarrier'); end
        title(sprintf('%s\nMER = %.1f dB', lbls{k}, R.mer_db), 'Interpreter', 'none', 'FontWeight', 'bold');
    else
        text(0.5, 0.5, {'SYNC FAILED'}, 'HorizontalAlignment', 'center', 'FontSize', 13, 'Color', 'r'); axis off;
        title(lbls{k}, 'Interpreter', 'none', 'FontWeight', 'bold');
    end

    nexttile(k + 3);
    if R.sync_ok
        imagesc(R.img_rx); colormap(gca, 'gray'); axis image; set(gca, 'XTick', [], 'YTick', []);
        title(sprintf('BER = %.2e (%d / %d err)', R.ber, R.n_err, R.n_bits), 'FontWeight', 'bold');
    else
        text(0.5, 0.5, {'FRAME LOST', '(SYNC FAILED)'}, 'HorizontalAlignment', 'center', 'FontSize', 13, 'Color', 'r'); axis off;
    end
end
sgtitle(sprintf('Demo 5 — PBJ Concentration Paradox at Equal Total Power (Frame-avg SIR = %+g dB) [%s]', ...
    sir_db, r_bj.src_str), 'FontSize', 12.5, 'FontWeight', 'bold', 'Interpreter', 'none');
end

function plot_ofdm_vs_im(r_cls, r_im, jam, sir_db, n_avg)
if nargin < 5 || isempty(n_avg), n_avg = 1; end
light_figure('Color', 'w', 'Position', [80 80 1160 640]);
tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
subc_d = [-26:-22,-20:-8,-6:-1,1:6,8:20,22:26];

nexttile(1);
if r_cls.sync_ok
    imagesc(1:size(r_cls.evm_mat,2), subc_d, min(r_cls.evm_mat, 1.5), [0 1.5]);
    axis xy; colormap(gca, 'hot');
    xlabel('OFDM Symbol Index'); ylabel('Data Subcarrier');
    title(sprintf('Classical 4-QAM OFDM — 2D Error Map (MER = %.1f dB)', r_cls.mer_db));
else
    text(0.5, 0.5, {'SYNC FAILED'}, 'HorizontalAlignment', 'center', 'FontSize', 13, 'Color', 'r'); axis off;
end

nexttile(2);
if r_im.sync_ok
    imagesc(1:size(r_im.evm_mat,2), subc_d, min(r_im.evm_mat, 1.5), [0 1.5]);
    axis xy; colormap(gca, 'hot');
    xlabel('OFDM Symbol Index'); ylabel('Data Subcarrier');
    title(sprintf('Stride-12 Interleaved OFDM-IM — 2D Error Map (MER = %.1f dB)', r_im.mer_db));
else
    text(0.5, 0.5, {'SYNC FAILED'}, 'HorizontalAlignment', 'center', 'FontSize', 13, 'Color', 'r'); axis off;
end

nexttile(3);
if r_cls.sync_ok
    imagesc(r_cls.img_rx); colormap(gca, 'gray'); axis image; set(gca, 'XTick', [], 'YTick', []);
    title(sprintf('Classical 4-QAM OFDM (%d-fr avg)\nBER = %.2e (%d / %d bit errors)', n_avg, r_cls.ber, r_cls.n_err, r_cls.n_bits), ...
        'FontWeight', 'bold');
else
    text(0.5, 0.5, {'FRAME LOST', '(SYNC FAILED)'}, 'HorizontalAlignment', 'center', 'FontSize', 13, 'Color', 'r'); axis off;
end

nexttile(4);
if r_im.sync_ok
    imagesc(r_im.img_rx); colormap(gca, 'gray'); axis image; set(gca, 'XTick', [], 'YTick', []);
    title(sprintf('Stride-12 Interleaved OFDM-IM (%d-fr avg)\nBER = %.2e (%d / %d bit errors)', n_avg, r_im.ber, r_im.n_err, r_im.n_bits), ...
        'FontWeight', 'bold');
else
    text(0.5, 0.5, {'FRAME LOST', '(SYNC FAILED)'}, 'HorizontalAlignment', 'center', 'FontSize', 13, 'Color', 'r'); axis off;
end

gain_str = '';
if r_im.n_err == 0 && r_cls.n_err > 0
    gain_str = sprintf(' | 0 errors (saved %d bits!)', r_cls.n_err);
elseif r_im.ber > 0
    gain_str = sprintf(' | BER Reduction: %.1fx', r_cls.ber / r_im.ber);
end
sgtitle(sprintf('Demo 6 — Classical OFDM vs. Stride-12 OFDM-IM under %s (TX SIR %+g dB, Equal 9,600 b/f)%s', ...
    jam, sir_db, gain_str), 'FontSize', 12.5, 'FontWeight', 'bold', 'Interpreter', 'none');
end

function ok = check_payload_present(rx, S, P, gate)
% Verify full OFDM payload is actually present (rejects cropped tails / empty blue frames).
% Uses quiet-air gate (NOT rx(s-90:s-11), which contains continuous jammer under active='all').
ok = false;
if ~S.in_buffer || ~isfinite(S.start), return; end
s = round(S.start);
n_pay = P.num_ofdm_sym * P.N_sym;
p1 = s + 320;
p2 = p1 + n_pay - 1;
if p1 < 1 || p2 > numel(rx), return; end
pay = rx(p1:p2);
mid = floor(n_pay / 2);
rms_h1 = sqrt(mean(abs(pay(1:mid)).^2));
rms_h2 = sqrt(mean(abs(pay(mid+1:end)).^2));
rms_all = sqrt(mean(abs(pay).^2));
ok = (rms_all > 0.45 * gate) && (min(rms_h1, rms_h2) > 0.35 * rms_all);
end

% ===================== SCENARIO & BITMAP HELPERS =====================

function I = make_scenario_intf(P, name, sir_db, K_pil)
S_bj  = bjpbj_scenarios(P, false);
S_ext = bjpbj_scenarios(P, true);
S_pul = pulse_scenarios(P);
switch char(string(name))
    case 'Clean'
        I = struct('type', 'none', 'sir_db', Inf);
    case 'BJ'
        I = S_bj(1).intf; I.sir_db = sir_db;
    case 'PBJ_narrow'
        I = S_bj(2).intf; I.sir_db = sir_db;
    case 'PBJ_half'
        I = S_bj(3).intf; I.sir_db = sir_db;
    case 'Sweep'
        I = S_ext(1).intf; I.sir_db = sir_db;
    case 'AJ'
        I = S_ext(2).intf; I.sir_db = sir_db;
    case 'Random'
        I = S_ext(3).intf; I.sir_db = sir_db;
    case 'Pulse'
        I = S_pul(1).intf; I.sir_db = sir_db - 10; % 10% duty -> +10 dB in-burst
    case 'STS_only'
        I = struct('type', 'awgn', 'active', [0 159], 'sir_db', sir_db);
    case 'LTS_only'
        I = struct('type', 'awgn', 'active', [160 319], 'sir_db', sir_db);
    case 'Pilot_only'
        subsets = {[-7], [-7, 7], [-21, -7, 7], [-21, -7, 7, 21]};
        K_clamped = max(1, min(4, K_pil));
        d = zeros(P.N_fft, 1);
        d(subsets{K_clamped} + P.N_fft/2 + 1) = 1;
        I = struct('type', 'arbitrary', 'mask', d, 'sir_db', sir_db);
    case 'Spoof_STS'
        I = struct('type', 'spoof_sts', 'active', 'all', 'sir_db', sir_db);
    otherwise
        error('demo_g4_5acts_eval: unknown jammer "%s".', name);
end
end

function v = get_field_or(S, fn, def)
if isstruct(S) && isfield(S, fn), v = S.(fn); else, v = def; end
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

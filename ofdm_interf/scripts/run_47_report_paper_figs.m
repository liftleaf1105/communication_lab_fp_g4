%% run_47_report_paper_figs: Generate compact, publication-grade composite figures for the written report.
% Uses ONLY verified existing CSVs in results/<exp>/ (does NOT touch or overwrite any CSVs, and skips
% any experiment whose data has not been pushed yet, e.g., teammate's CFO vs Pilot tolerance).
% Outputs 5 high-density multi-panel PNGs (300 DPI) to results/report/figures/paper/:
%   P01_4QAM_All7_ThreeTier_Summary.png
%   P02_Convexity_16QAM_and_PulseDuty.png
%   P03_Protocol_Targeted_and_Spoofing_OTA.png
%   P04_OFDM_IM_Theory_Fading_and_OTA.png
%   P05_Appendix_Diagnostics_RxModes_and_Controls.png

root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
paper_dir = fullfile(exp_results_dir('report'), 'figures', 'paper');
if ~exist(paper_dir, 'dir'), mkdir(paper_dir); end
close all;

P4 = ofdm_config('M', 4);
S_bj = bjpbj_scenarios(P4, false);

sc7 = ["BJ", "PBJ_narrow", "PBJ_half", "Sweep", "AJ", "Random", "Pulse"];
c7  = [0.000 0.447 0.741;   % BJ - blue
       0.850 0.325 0.098;   % PBJ_narrow - orange-red
       0.929 0.694 0.125;   % PBJ_half - gold
       0.494 0.184 0.556;   % Sweep - purple
       0.466 0.674 0.188;   % AJ - green
       0.301 0.745 0.933;   % Random - cyan
       0.635 0.078 0.184];  % Pulse - crimson
mk7 = {'s-', 'o-', '^-', 'd-', 'v-', 'p-', 'h-'};

%% =========================================================================
%  P01: 4-QAM All-7 Jammers Across Three Tiers (SIM + Theory / REC / RF OTA)
%  =========================================================================
T_sim_bj = readtable(fullfile(exp_results_dir('bjpbj_4qam'), 'sim_bjpbj.csv'), 'TextType', 'string');
T_sim_ex = readtable(fullfile(exp_results_dir('sweep_aj_random_4qam'), 'sim_sweep_aj_random.csv'), 'TextType', 'string');
T_sim_pu = readtable(fullfile(exp_results_dir('pulse_4qam'), 'sim_pulse.csv'), 'TextType', 'string');

T_rec_bj = readtable(fullfile(exp_results_dir('bjpbj_4qam'), 'rec_bjpbj.csv'), 'TextType', 'string');
T_rec_ex = readtable(fullfile(exp_results_dir('sweep_aj_random_4qam'), 'rec_sweep_aj_random.csv'), 'TextType', 'string');
T_rec_pu = readtable(fullfile(exp_results_dir('pulse_4qam'), 'rec_pulse.csv'), 'TextType', 'string');

T_rf_bj  = readtable(fullfile(exp_results_dir('bjpbj_4qam'), 'rf_bjpbj.csv'), 'TextType', 'string');
T_rf_pbr = readtable(fullfile(exp_results_dir('pbj_narrow_rerun_4qam'), 'rf_pbj_narrow_rerun_20261212.csv'), 'TextType', 'string');
T_rf_ex  = readtable(fullfile(exp_results_dir('sweep_aj_random_4qam'), 'rf_sweep_aj_random.csv'), 'TextType', 'string');
T_rf_pu  = readtable(fullfile(exp_results_dir('pulse_4qam'), 'rf_pulse.csv'), 'TextType', 'string');

fig1 = figure('Visible', 'off', 'Position', [40 40 1380 430], 'Color', 'w');
tl1 = tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl1, '4-QAM Baseline Across All 7 Jammers: (a) Software SIM & Theory, (b) Hardware Clean-IQ Injection (REC), (c) 905 MHz Dual-TX OTA (RF)', ...
    'FontWeight', 'bold', 'FontSize', 11);

% (a) SIM genie_timing + analytical theory for BJ & PBJ_narrow
nexttile; hold on;
for i = 1:numel(sc7)
    V = get_sub_multi({T_sim_bj, T_sim_ex, T_sim_pu}, sc7(i), "genie_timing");
    if ~isempty(V)
        plot(V.sir_db, floor_ber(V.ber), mk7{i}, 'Color', c7(i, :), 'LineWidth', 1.5, ...
            'MarkerSize', 5.5, 'DisplayName', char(sc7(i)));
    end
end
sirs_th = -5:2.5:25;
th_bj  = theory_bj_pbj(P4, S_bj(1), sirs_th, 30, 1.8);
th_pbn = theory_bj_pbj(P4, S_bj(2), sirs_th, 30, 1.8);
plot(sirs_th, max(th_bj, 1e-7),  '--', 'Color', c7(1, :)*0.75, 'LineWidth', 1.2, 'DisplayName', 'BJ theory (+1.8 dB LS)');
plot(sirs_th, max(th_pbn, 1e-7), '--', 'Color', c7(2, :)*0.75, 'LineWidth', 1.2, 'DisplayName', 'PBJ_narrow theory');
hold off; set(gca, 'YScale', 'log'); grid on; xlim([-10 25]); ylim([5e-8 1]);
xlabel('In-burst SIR (dB)'); ylabel('BER (0 drawn at 10^{-7})');
title('(a) SIM (Genie Timing) + Analytical Theory');
legend('Location', 'southwest', 'FontSize', 7.5, 'NumColumns', 2, 'Interpreter', 'none');

% (b) REC genie_timing
nexttile; hold on;
for i = 1:numel(sc7)
    V = get_sub_multi({T_rec_bj, T_rec_ex, T_rec_pu}, sc7(i), "genie_timing");
    if ~isempty(V)
        plot(V.sir_db, floor_ber(V.ber), mk7{i}, 'Color', c7(i, :), 'LineWidth', 1.5, ...
            'MarkerSize', 5.5, 'DisplayName', char(sc7(i)));
    end
end
hold off; set(gca, 'YScale', 'log'); grid on; xlim([-10 25]); ylim([5e-8 1]);
xlabel('In-burst SIR (dB)'); ylabel('BER (0 drawn at 10^{-7})');
title('(b) REC (USRP Clean IQ + Digital Jammer)');

% (c) RF OTA practical (with evening clean rerun overriding PBJ_narrow 20/25 dB)
nexttile; hold on;
for i = 1:numel(sc7)
    sc = sc7(i);
    if ismember(sc, ["BJ", "PBJ_narrow", "PBJ_half"])
        V = get_sub_one(T_rf_bj, sc, "practical");
        if sc == "PBJ_narrow"
            Vr = get_sub_one(T_rf_pbr, "PBJ_narrow", "practical");
            for k = 1:height(Vr)
                idx = find(V.sir_db == Vr.sir_db(k));
                if ~isempty(idx), V(idx, :) = Vr(k, :); end
            end
        end
    elseif sc == "Pulse"
        V = get_sub_one(T_rf_pu, "Pulse", "practical");
    else
        V = get_sub_one(T_rf_ex, sc, "practical");
    end
    if ~isempty(V)
        ok = isfinite(V.ber) & V.sync_rate > 0;
        plot(V.sir_db(ok), floor_ber(V.ber(ok)), mk7{i}, 'Color', c7(i, :), 'LineWidth', 1.5, ...
            'MarkerSize', 5.5, 'DisplayName', char(sc));
    end
end
hold off; set(gca, 'YScale', 'log'); grid on; xlim([-10 25]); ylim([5e-8 1]);
xlabel('Nominal TX In-burst SIR (dB)'); ylabel('BER (decoded frames; 0 at 10^{-7})');
title('(c) Dual-TX USRP OTA (Practical Receiver)');
exportgraphics(fig1, fullfile(paper_dir, 'P01_4QAM_All7_ThreeTier_Summary.png'), 'Resolution', 300);

%% =========================================================================
%  P02: Power-Concentration Convexity — 16-QAM Shift, All-7 RX-SIR Alignment, & Pulse Duty Sweep
%  =========================================================================
T_rec16 = readtable(fullfile(exp_results_dir('all_jammers_16qam'), 'rec_16qam.csv'), 'TextType', 'string');
T_rf16  = readtable(fullfile(exp_results_dir('all_jammers_16qam'), 'rf_16qam_all7.csv'), 'TextType', 'string');
T_off16 = readtable(fullfile(exp_results_dir('all_jammers_16qam'), 'rf_16qam_all7_sir_offset.csv'), 'TextType', 'string');
T_duty  = readtable(fullfile(exp_results_dir('pulse_4qam'), 'rf_pulse_duty.csv'), 'TextType', 'string');

fig2 = figure('Visible', 'off', 'Position', [40 60 1380 430], 'Color', 'w');
tl2 = tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl2, 'Frequency & Time Power-Concentration Convexity: (a) 4-QAM -> 16-QAM Shift, (b) 16-QAM All-7 OTA vs REC, (c) Equal-Power Pulse Duty OTA', ...
    'FontWeight', 'bold', 'FontSize', 11);

% (a) 4-QAM vs 16-QAM REC crossover shift (~6 dB -> ~13.5 dB)
nexttile; hold on;
V4_bj   = get_sub_one(T_rec_bj, "BJ", "genie_timing");
V4_pbn  = get_sub_one(T_rec_bj, "PBJ_narrow", "genie_timing");
V16_bj  = get_sub_one(T_rec16,  "BJ", "genie_timing");
V16_pbn = get_sub_one(T_rec16,  "PBJ_narrow", "genie_timing");
plot(V4_bj.sir_db,   floor_ber(V4_bj.ber),   's--', 'Color', c7(1, :), 'LineWidth', 1.4, 'MarkerSize', 5.5, 'DisplayName', '4-QAM BJ (REC)');
plot(V4_pbn.sir_db,  floor_ber(V4_pbn.ber),  'o--', 'Color', c7(2, :), 'LineWidth', 1.4, 'MarkerSize', 5.5, 'DisplayName', '4-QAM PBJ_narrow (REC)');
plot(V16_bj.sir_db,  floor_ber(V16_bj.ber),  's-',  'Color', c7(1, :), 'LineWidth', 1.8, 'MarkerSize', 6,   'DisplayName', '16-QAM BJ (REC)');
plot(V16_pbn.sir_db, floor_ber(V16_pbn.ber), 'o-',  'Color', c7(2, :), 'LineWidth', 1.8, 'MarkerSize', 6,   'DisplayName', '16-QAM PBJ_narrow (REC)');
xline(6.0,  ':', '4-QAM cross ~6 dB',    'Color', [0.35 0.35 0.35], 'LineWidth', 1.1, 'LabelVerticalAlignment', 'top', 'LabelHorizontalAlignment', 'right', 'HandleVisibility', 'off');
xline(13.5, ':', '16-QAM cross ~13.5 dB', 'Color', [0.15 0.15 0.15], 'LineWidth', 1.1, 'LabelVerticalAlignment', 'top', 'LabelHorizontalAlignment', 'right', 'HandleVisibility', 'off');
hold off; set(gca, 'YScale', 'log'); grid on; xlim([-5 25]); ylim([5e-8 1]);
xlabel('In-burst SIR (dB)'); ylabel('BER (Genie Timing)');
title('(a) +7 dB Crossover Shift (4-QAM vs 16-QAM)');
legend('Location', 'southwest', 'FontSize', 8, 'Interpreter', 'none');

% (b) 16-QAM All-7 RF shifted to estimated RX SIR (with single-frame REC outlier guard E_rec < 6*e_nom)
nexttile; hold on;
for i = 1:numel(sc7)
    sc = sc7(i);
    Vrec = get_sub_one(T_rec16, sc, "genie_timing");
    if ~isempty(Vrec)
        plot(Vrec.sir_db, floor_ber(Vrec.ber), '--', 'Color', [c7(i, :) 0.55], 'LineWidth', 1.2, 'HandleVisibility', 'off');
    end
    To = T_off16(T_off16.scenario == sc, :);
    e_nom = 48 * 10.^(-To.sir_nominal_db / 10);
    valid_off = logical(To.used) & (To.E_rec < 6 * e_nom);
    if any(valid_off)
        med_off = median(To.offset_db(valid_off), 'omitnan');
    else
        med_off = median(To.offset_db(logical(To.used)), 'omitnan');
    end
    Vrf = get_sub_one(T_rf16, sc, "practical");
    ok = isfinite(Vrf.ber) & Vrf.sync_rate >= 0.10;
    plot(Vrf.sir_db(ok) + med_off, floor_ber(Vrf.ber(ok)), mk7{i}, 'Color', c7(i, :), ...
        'LineWidth', 1.6, 'MarkerSize', 5.8, 'DisplayName', sprintf('%s (+%.1f dB)', sc, med_off));
end
c16 = T_rf16(T_rf16.intf_type == "none" & T_rf16.rx_mode == "practical", :);
yline(mean(c16.ber, 'omitnan'), 'k:', 'Clean 16-QAM floor', 'LabelHorizontalAlignment', 'left', ...
    'LabelVerticalAlignment', 'top', 'HandleVisibility', 'off');
hold off; set(gca, 'YScale', 'log'); grid on; xlim([-2 32]); ylim([5e-7 1]);
xlabel('Estimated RX In-burst SIR (dB)'); ylabel('BER (Solid=RF OTA, Dashed=REC)');
title('(b) 16-QAM All-7 OTA Aligned to REC');
legend('Location', 'southwest', 'FontSize', 7.3, 'NumColumns', 2, 'Interpreter', 'none');

% (c) Equal-Average-Power Pulse Duty Cycle Sweep OTA
nexttile;
Vd = sortrows(T_duty(T_duty.duty_cycle > 0, :), 'duty_cycle');
yyaxis left;
semilogy(Vd.duty_cycle * 100, Vd.ber, 'o-', 'LineWidth', 1.9, 'MarkerSize', 6.5, 'MarkerFaceColor', c7(7, :), 'Color', c7(7, :));
ylabel('OTA Practical BER (log scale)'); ylim([8e-5 3e-2]);
yyaxis right;
plot(Vd.duty_cycle * 100, Vd.fer * 100, 's--', 'LineWidth', 1.5, 'MarkerSize', 6, 'Color', c7(1, :));
ylabel('OTA Practical FER (%)'); ylim([40 108]);
grid on; xlim([0 106]);
xlabel('Pulse Duty Cycle d (%) at Fixed Frame-Avg SIR = +10 dB');
title('(c) Equal-Energy Duty Concentration (45.9x BER)');
legend({'BER (4-QAM OTA)', 'FER (%)'}, 'Location', 'northeast', 'FontSize', 8);
exportgraphics(fig2, fullfile(paper_dir, 'P02_Convexity_16QAM_and_PulseDuty.png'), 'Resolution', 300);

%% =========================================================================
%  P03: Protocol-Aware Targeted & Pattern-Spoofing Attacks (69-Session OTA Summary)
%  =========================================================================
T_tgt = readtable(fullfile(exp_results_dir('preamble_pilot_4qam'), 'rf_targeted.csv'), 'TextType', 'string');

fig3 = figure('Visible', 'off', 'Position', [40 80 1380 430], 'Color', 'w');
tl3 = tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl3, 'Protocol-Aware Targeted & Waveform-Spoofing Attacks (905 MHz Dual-TX OTA, 4-QAM, 0-25 dB, 69 Sessions)', ...
    'FontWeight', 'bold', 'FontSize', 11);

% (a) Time-selective Synchronization Vulnerability (STS vs LTS)
nexttile; hold on;
g_time = ["BJ_all", "STS_only", "LTS_only", "Preamble_all", "Payload_only"];
lbl_time = ["BJ_all (100%)", "STS_only (1.9%)", "LTS_only (1.9%)", "Preamble_all (3.8%)", "Payload_only (96.2%)"];
ct = lines(numel(g_time)); mkt = {'s-', 'o-', '^-', 'd--', 'v-'};
for i = 1:numel(g_time)
    V = sortrows(T_tgt(T_tgt.intf_type == g_time(i) & isfinite(T_tgt.sir_db), :), 'sir_db');
    plot(V.sir_db, V.sync_practical * 100, mkt{i}, 'Color', ct(i, :), 'LineWidth', 1.7, ...
        'MarkerSize', 5.8, 'DisplayName', char(lbl_time(i)));
end
hold off; grid on; xlim([-1 26]); ylim([-4 105]);
xlabel('Nominal TX In-burst SIR (dB)'); ylabel('Practical Sync Success Rate (%)');
title('(a) Time-Selective Sync: STS Resilient vs LTS Lethal');
legend('Location', 'southeast', 'FontSize', 7.8, 'Interpreter', 'none');

% (b) Pilot-Targeting BER Escalation
nexttile; hold on;
g_pil = ["BJ_all", "PBJ_data_only", "PBJ_pilot_hit", "Pilot_only"];
lbl_pil = ["BJ_all (48D+4P)", "PBJ_data_only (7D, 0P)", "PBJ_pilot_hit (6D, 1P)", "Pilot_only (0D, 4P)"];
cp = [c7(1,:); c7(2,:); c7(3,:); c7(7,:)]; mkp = {'s--', 'o-', '^-', 'd-'};
for i = 1:numel(g_pil)
    V = sortrows(T_tgt(T_tgt.intf_type == g_pil(i) & isfinite(T_tgt.sir_db), :), 'sir_db');
    ok = isfinite(V.ber_practical);
    plot(V.sir_db(ok), floor_ber(V.ber_practical(ok)), mkp{i}, 'Color', cp(i, :), ...
        'LineWidth', 1.7, 'MarkerSize', 6, 'DisplayName', char(lbl_pil(i)));
end
hold off; set(gca, 'YScale', 'log'); grid on; xlim([-1 26]); ylim([5e-8 1]);
xlabel('Nominal TX In-burst SIR (dB)'); ylabel('Decoded BER (0 drawn at 10^{-7})');
title('(b) Pilot Attack: 0 Data Tones Hit -> 19.7% BER');
legend('Location', 'southwest', 'FontSize', 7.8, 'Interpreter', 'none');

% (c) STS/LTS Pattern Spoofing BER
nexttile; hold on;
g_spf = ["BJ_all", "Spoof_STS", "Spoof_LTS", "Spoof_Preamble"];
lbl_spf = ["BJ_all (Noise)", "Spoof_STS (100% Sync, 12-Comb)", "Spoof_LTS", "Spoof_Preamble"];
cs = [c7(1,:); 0.85 0.15 0.15; 0.49 0.18 0.56; 0.20 0.63 0.17]; mks = {'s--', 'o-', '^-', 'd-'};
for i = 1:numel(g_spf)
    V = sortrows(T_tgt(T_tgt.intf_type == g_spf(i) & isfinite(T_tgt.sir_db), :), 'sir_db');
    ok = isfinite(V.ber_practical);
    plot(V.sir_db(ok), floor_ber(V.ber_practical(ok)), mks{i}, 'Color', cs(i, :), ...
        'LineWidth', 1.7, 'MarkerSize', 6, 'DisplayName', char(lbl_spf(i)));
end
hold off; set(gca, 'YScale', 'log'); grid on; xlim([-1 26]); ylim([5e-8 1]);
xlabel('Nominal TX In-burst SIR (dB)'); ylabel('Decoded BER (0 drawn at 10^{-7})');
title('(c) Waveform Spoofing (+6.4 dB Comb Concentration)');
legend('Location', 'southwest', 'FontSize', 7.8, 'Interpreter', 'none');
exportgraphics(fig3, fullfile(paper_dir, 'P03_Protocol_Targeted_and_Spoofing_OTA.png'), 'Resolution', 300);

%% =========================================================================
%  P04: OFDM-IM End-to-End Story — Kaplan Threshold, 6-Tap TDL Interleaving, & 42-Session OTA
%  =========================================================================
T_kap = readtable(fullfile(exp_results_dir('ofdm_im'), 'sim_ofdm_im_kaplan.csv'), 'TextType', 'string');
T_il  = readtable(fullfile(exp_results_dir('ofdm_im'), 'sim_ofdm_im_interleave.csv'), 'TextType', 'string');
T_ota = readtable(fullfile(exp_results_dir('ofdm_im'), 'rf_ofdm_im_vs_lab5.csv'), 'TextType', 'string');

fig4 = figure('Visible', 'off', 'Position', [40 100 1380 430], 'Color', 'w');
tl4 = tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl4, 'Subcarrier-Interleaved OFDM-IM (Equal Rate 9,600 bits/frame & Equal Power): (a) Kaplan Threshold, (b) Multipath & Interleaving, (c) USRP OTA', ...
    'FontWeight', 'bold', 'FontSize', 11);

% (a) Kaplan ITNAC 2020 Fig. 3 reproduction (SJR crossover thresholds at SNR = 30 dB, L = 10 Rayleigh)
nexttile; hold on;
Vk_bj  = sortrows(T_kap(T_kap.exp_group == "Fig3_BJ", :), 'sjr_db');
Vk_pbj = sortrows(T_kap(T_kap.exp_group == "Fig3_PBJ_half", :), 'sjr_db');
plot(Vk_bj.sjr_db,  Vk_bj.ber_ofdm_classical,  's--', 'Color', c7(1, :), 'LineWidth', 1.4, 'DisplayName', 'Classical OFDM (BJ, \rho=1)');
plot(Vk_bj.sjr_db,  Vk_bj.ber_ofdm_im,         's-',  'Color', c7(1, :), 'LineWidth', 1.8, 'DisplayName', 'OFDM-IM (BJ, cross ~17 dB)');
plot(Vk_pbj.sjr_db, Vk_pbj.ber_ofdm_classical, 'o--', 'Color', c7(2, :), 'LineWidth', 1.4, 'DisplayName', 'Classical OFDM (PBJ, \rho=0.5)');
plot(Vk_pbj.sjr_db, Vk_pbj.ber_ofdm_im,        'o-',  'Color', c7(2, :), 'LineWidth', 1.8, 'DisplayName', 'OFDM-IM (PBJ, cross ~19.5 dB)');
hold off; set(gca, 'YScale', 'log'); grid on; xlim([10 30]); ylim([2e-4 6e-2]);
xlabel('SJR (dB) [SNR = 30 dB, L = 10 Rayleigh]'); ylabel('BER');
title('(a) Kaplan (2020) SJR Threshold Validation');
legend('Location', 'southwest', 'FontSize', 7.6);

% (b) Candidate & Interleaving comparison under PBJ_narrow (AWGN_Lab5 & 6-tap TDL Rayleigh)
nexttile; hold on;
schs = ["OFDM_4QAM", "IM_4_3_4QAM_contig", "IM_4_3_4QAM_interl", "IM_4_2_8PSK_interl"];
slbl = ["Classical 4-QAM (AWGN)", "IM (4,3,4-QAM) Contig (AWGN)", "IM (4,3,4-QAM) Stride-12 (AWGN)", "IM (4,2,8-PSK) Stride-12 (AWGN)"];
scol = [0.25 0.25 0.25; c7(2,:); c7(5,:); c7(4,:)]; smk = {'s--', '^-.', 'o-', 'd:'};
for i = 1:numel(schs)
    V = sortrows(T_il(T_il.channel == "AWGN_Lab5" & T_il.intf_type == "PBJ_narrow" & T_il.scheme == schs(i), :), 'sir_db');
    plot(V.sir_db, floor_ber(V.ber_genie), smk{i}, 'Color', scol(i, :), 'LineWidth', 1.6, 'MarkerSize', 5.5, 'DisplayName', char(slbl(i)));
end
Vt_cls = sortrows(T_il(T_il.channel == "TDL_6tap_Ray" & T_il.intf_type == "BJ" & T_il.scheme == "OFDM_4QAM", :), 'sir_db');
Vt_im  = sortrows(T_il(T_il.channel == "TDL_6tap_Ray" & T_il.intf_type == "BJ" & T_il.scheme == "IM_4_3_4QAM_interl", :), 'sir_db');
plot(Vt_cls.sir_db, floor_ber(Vt_cls.ber_genie), 's--', 'Color', c7(1, :), 'LineWidth', 1.3, 'MarkerSize', 5, 'DisplayName', 'Classical 4-QAM (6-Tap TDL, BJ)');
plot(Vt_im.sir_db,  floor_ber(Vt_im.ber_genie),  'o-',  'Color', c7(1, :), 'LineWidth', 1.7, 'MarkerSize', 5.5, 'DisplayName', 'IM (4,3) Stride-12 (6-Tap TDL, BJ)');
hold off; set(gca, 'YScale', 'log'); grid on; xlim([0 25]); ylim([5e-8 1]);
xlabel('In-burst SIR (dB)'); ylabel('BER (Genie Timing; 0 at 10^{-7})');
title('(b) Candidate & Stride-12 Gain (AWGN & 6-Tap TDL)');
legend('Location', 'southwest', 'FontSize', 7.1, 'Interpreter', 'none');

% (c) 42-Session Back-to-Back USRP Dual-TX OTA (BJ, PBJ_narrow, Pulse combined)
nexttile; hold on;
ota_sc = ["BJ", "PBJ_narrow", "Pulse"];
ota_c  = [c7(1,:); c7(2,:); c7(7,:)];
for i = 1:numel(ota_sc)
    V1 = sortrows(T_ota(T_ota.intf_type == ota_sc(i) & T_ota.scheme == "OFDM_4QAM" & isfinite(T_ota.sir_db), :), 'sir_db');
    V2 = sortrows(T_ota(T_ota.intf_type == ota_sc(i) & T_ota.scheme == "OFDM_IM_4_3_interl" & isfinite(T_ota.sir_db), :), 'sir_db');
    ok1 = isfinite(V1.ber); ok2 = isfinite(V2.ber);
    plot(V1.sir_db(ok1), floor_ber(V1.ber(ok1)), 's--', 'Color', ota_c(i, :), 'LineWidth', 1.3, ...
        'MarkerSize', 5.2, 'DisplayName', char(ota_sc(i) + " - Classical 4-QAM"));
    plot(V2.sir_db(ok2), floor_ber(V2.ber(ok2)), 'o-',  'Color', ota_c(i, :), 'LineWidth', 1.8, ...
        'MarkerSize', 5.8, 'DisplayName', char(ota_sc(i) + " - OFDM-IM Stride-12"));
end
hold off; set(gca, 'YScale', 'log'); grid on; xlim([-10 25]); ylim([5e-8 1]);
xlabel('Nominal TX In-burst SIR (dB)'); ylabel('OTA Practical BER (0 at 10^{-7})');
title('(c) 905 MHz Dual-TX OTA Back-to-Back (42 Sessions)');
legend('Location', 'southwest', 'FontSize', 7.3, 'Interpreter', 'none');
exportgraphics(fig4, fullfile(paper_dir, 'P04_OFDM_IM_Theory_Fading_and_OTA.png'), 'Resolution', 300);

%% =========================================================================
%  P05: Appendix Engineering Rigor — Rx Diagnostic Modes, Energy Leverage & Clean Control Stability
%  =========================================================================
T_sim_pp = readtable(fullfile(exp_results_dir('preamble_pilot_4qam'), 'sim_preamble_pilot.csv'), 'TextType', 'string');
T_spd    = readtable(fullfile(exp_results_dir('sweep_aj_random_4qam'), 'sweep_speed_sim_rec_rf.csv'), 'TextType', 'string');

fig5 = figure('Visible', 'off', 'Position', [40 120 1380 420], 'Color', 'w');
tl5 = tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl5, 'Appendix Diagnostics & Quality Gates: (a) Practical vs Genie Sync Wall, (b) Equal-Energy Preamble Leverage, (c) OTA Clean Control Stability', ...
    'FontWeight', 'bold', 'FontSize', 11);

% (a) Receiver diagnostic decoupling: practical vs genie_timing (BJ & PBJ_narrow)
nexttile;
yyaxis left; hold on;
Vp_bj  = get_sub_one(T_sim_bj, "BJ", "practical");
Vg_bj  = get_sub_one(T_sim_bj, "BJ", "genie_timing");
Vp_pbn = get_sub_one(T_sim_bj, "PBJ_narrow", "practical");
Vg_pbn = get_sub_one(T_sim_bj, "PBJ_narrow", "genie_timing");
semilogy(Vg_bj.sir_db,  floor_ber(Vg_bj.ber),  's--', 'Color', c7(1,:), 'LineWidth', 1.5, 'DisplayName', 'BJ BER (genie_timing)');
semilogy(Vg_pbn.sir_db, floor_ber(Vg_pbn.ber), 'o--', 'Color', c7(2,:), 'LineWidth', 1.5, 'DisplayName', 'PBJ_narrow BER (genie)');
ok_pb = isfinite(Vp_bj.ber);  semilogy(Vp_bj.sir_db(ok_pb),  floor_ber(Vp_bj.ber(ok_pb)),  's-', 'Color', c7(1,:), 'LineWidth', 1.8, 'DisplayName', 'BJ BER (practical)');
ok_pp = isfinite(Vp_pbn.ber); semilogy(Vp_pbn.sir_db(ok_pp), floor_ber(Vp_pbn.ber(ok_pp)), 'o-', 'Color', c7(2,:), 'LineWidth', 1.8, 'DisplayName', 'PBJ_narrow BER (practical)');
set(gca, 'YScale', 'log'); ylim([5e-8 1]); ylabel('BER');
yyaxis right;
plot(Vp_bj.sir_db, Vp_bj.sync_rate * 100, 'k:', 'LineWidth', 1.8, 'DisplayName', 'Practical Sync Rate (%)');
ylabel('Practical Sync Rate (%)'); ylim([-5 108]);
grid on; xlim([-5 25]); xlabel('In-burst SIR (dB)');
title('(a) Trigger/Sync Wall (<=10 dB) vs Genie Demod');
legend('Location', 'southwest', 'FontSize', 7.3, 'Interpreter', 'none');

% (b) Preamble vs Payload vs BJ_all at Equal Frame-Average Energy (SIM genie_timing)
nexttile; hold on;
V_all = sortrows(T_sim_pp(T_sim_pp.intf_type == "BJ_all"      & T_sim_pp.rx_mode == "genie_timing", :), 'measured_frame_avg_sir_db');
V_pre = sortrows(T_sim_pp(T_sim_pp.intf_type == "BJ_preamble" & T_sim_pp.rx_mode == "genie_timing", :), 'measured_frame_avg_sir_db');
V_pay = sortrows(T_sim_pp(T_sim_pp.intf_type == "BJ_payload"  & T_sim_pp.rx_mode == "genie_timing", :), 'measured_frame_avg_sir_db');
plot(V_all.measured_frame_avg_sir_db, floor_ber(V_all.ber), 's-',  'Color', c7(1,:), 'LineWidth', 1.6, 'DisplayName', 'BJ_all (100% frame)');
plot(V_pay.measured_frame_avg_sir_db, floor_ber(V_pay.ber), 'v--', 'Color', c7(5,:), 'LineWidth', 1.6, 'DisplayName', 'BJ_payload (96.15%)');
plot(V_pre.measured_frame_avg_sir_db, floor_ber(V_pre.ber), 'o-',  'Color', c7(7,:), 'LineWidth', 1.9, 'DisplayName', 'BJ_preamble (3.85%, -14.1 dB energy)');
hold off; set(gca, 'YScale', 'log'); grid on; xlim([-5 35]); ylim([5e-8 1]);
xlabel('Measured Frame-Average SIR (dB) [Equal Total Jammer Energy]');
ylabel('BER (Genie Timing; 0 at 10^{-7})');
title('(b) Preamble Energy Leverage (>2x10^5x BER @ 14 dB)');
legend('Location', 'southwest', 'FontSize', 7.6, 'Interpreter', 'none');

% (c) Cross-Campaign Clean Control MER Stability (Gate G3 / Drift Rule)
nexttile; hold on;
camp_names = {'12/12 PM\n(DRIFT!)', '12/12 Eve\nExt 4Q', '12/13\nPulse 4Q', '12/13\n16-QAM', ...
              '12/22\n16-QAM', '12/22\nTarget 4Q', '12/22\nDuty 4Q', '12/22\nSweepSpd'};
mer_sets = {
    extract_ctrl_mer(T_rf_bj, true)
    extract_ctrl_mer(T_rf_ex, true)
    extract_ctrl_mer(T_rf_pu, true)
    extract_ctrl_mer(readtable(fullfile(exp_results_dir('all_jammers_16qam'), 'rf_16qam.csv'), 'TextType', 'string'), true)
    T_rf16.mer_db(T_rf16.intf_type == "none" & T_rf16.rx_mode == "practical" & contains(T_rf16.source, "20261222"))
    T_tgt.mer_db(T_tgt.intf_type == "none")
    T_duty.mer_db(T_duty.duty_cycle == 0)
    T_spd.mer_db(T_spd.tier == "RF" & T_spd.intf_type == "Clean")
};
for k = 1:numel(mer_sets)
    mv = mer_sets{k}; mv = mv(isfinite(mv));
    if isempty(mv), continue; end
    clr = [0.15 0.55 0.25];
    if k == 1, clr = [0.85 0.15 0.15]; end
    plot(repmat(k, size(mv)), mv, 'o', 'Color', clr, 'MarkerFaceColor', clr, 'MarkerSize', 6.5);
    plot([k k], [min(mv) max(mv)], '-', 'Color', clr, 'LineWidth', 2.2);
end
yline(20, 'k--', '20 dB Clean Target', 'LabelHorizontalAlignment', 'right', 'HandleVisibility', 'off');
hold off; grid on; xlim([0.4 numel(mer_sets)+0.6]); ylim([14 25.5]);
set(gca, 'XTick', 1:numel(mer_sets), 'XTickLabel', strrep(camp_names, '\n', ' '));
xtickangle(25);
ylabel('Clean Control MER (dB)');
title('(c) OTA Pre/Mid/Post Clean Control Stability');
exportgraphics(fig5, fullfile(paper_dir, 'P05_Appendix_Diagnostics_RxModes_and_Controls.png'), 'Resolution', 300);

fprintf('run_47_report_paper_figs: Successfully generated P01..P05 in %s\n', paper_dir);

%% --- Helpers ---
function y = floor_ber(b)
y = b;
y(y <= 0) = 1e-7;
end

function V = get_sub_one(T, sc, mode)
V = T(T.intf_type == sc & T.rx_mode == mode & isfinite(T.sir_db), :);
if ~isempty(V), V = sortrows(V, 'sir_db'); end
end

function V = get_sub_multi(T_list, sc, mode)
V = table();
for k = 1:numel(T_list)
    Tk = T_list{k};
    Vk = Tk(Tk.intf_type == sc & Tk.rx_mode == mode & isfinite(Tk.sir_db), :);
    if ~isempty(Vk)
        V = Vk;
        break;
    end
end
if ~isempty(V), V = sortrows(V, 'sir_db'); end
end

function m = extract_ctrl_mer(T, is_std)
if is_std
    m = T.mer_db(T.intf_type == "none" & T.rx_mode == "practical");
else
    m = [];
end
end

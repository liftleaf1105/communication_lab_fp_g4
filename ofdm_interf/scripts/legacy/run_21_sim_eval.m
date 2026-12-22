%% run_21_sim_eval: software simulation (category SIM), calibrated to the measured clean baseline
% LEGACY: tone / narrowband / co-channel OFDM / pulsed experiment from before the BJ-PBJ framework (its results were never committed);
% superseded by run_22 ... run_39. Kept for reference and moved to scripts/legacy/, so the repository root is three levels up.
% SNR and CFO are taken from the baseline captures so that SIM, REC and RF start from the same
% operating point. Fading cases (flat Rayleigh, short TDL inside the CP) are SIM-only: the
% lab link is short and nearly static, so they show what the hardware results do NOT cover.
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(genpath(root));
out_dir = exp_results_dir('legacy');
B = load(find_result('rf_baseline.mat'));

types = {'tone', 'narrowband', 'ofdm', 'pulsed', 'awgn'};
sirs = -10:5:30;
bi.tone.f_off = 3 * 15625 + 2e3;
bi.narrowband.f_off = -100e3; bi.narrowband.bw = 60e3;
bi.ofdm.f_off = 15625 * 10;
bi.pulsed.duty = 0.1; bi.pulsed.period = 1000;
channels = {'none', 'rayleigh_flat', 'tdl'};
n_frames = 200;

all_res = [];
for M = [4 16]
    Tb = B.T(B.T.pass & B.T.M == M, :);
    if isempty(Tb)
        fprintf('No baseline-passing %d-QAM sessions: using SNR 30 dB, CFO 0\n', M);
        snr = 30; cfo = 0;
    else
        snr = median(Tb.snr_td_db);
        cfo = median(Tb.cfo_mean_hz);
    end
    fprintf('%d-QAM SIM operating point: SNR %.1f dB, CFO %.0f Hz\n', M, snr, cfo);
    P = ofdm_config('M', M);
    for c = 1:numel(channels)
        base_ch = struct('fading', channels{c}, 'cfo_hz', cfo);
        grid = eval_make_grid(types, sirs, bi, snr, base_ch);
        res = eval_run_sim(P, grid, n_frames, {'practical', 'full_search', 'genie_timing'}, 100 * M + c);
        for i = 1:numel(res)
            res(i).label = sprintf('%dqam_%s_%s', M, channels{c}, res(i).label);
            res(i).intf_type = sprintf('%dqam_%s_%s', M, channels{c}, res(i).intf_type);
        end
        all_res = [all_res, res]; %#ok<AGROW>
    end
end
T = eval_results_table(all_res);
save(fullfile(out_dir, 'sim_eval.mat'), 'T', 'all_res', 'types', 'sirs', 'bi', 'channels', '-v7.3');
writetable(T, fullfile(out_dir, 'sim_eval.csv'));

for mode = ["practical", "genie_timing"]
    eval_plot_sweep(T(contains(T.label, '_none_'), :), 'fer', 'SIM', mode, "SIM AWGN channel, FER, " + mode);
    eval_plot_sweep(T(contains(T.label, '_none_'), :), 'ber', 'SIM', mode, "SIM AWGN channel, BER, " + mode);
end
eval_plot_sweep(T(contains(T.label, '_tdl_'), :), 'fer', 'SIM', 'practical', 'SIM TDL channel, FER, practical');

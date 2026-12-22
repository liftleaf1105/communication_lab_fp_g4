%% run_20_rec_eval: recorded-IQ evaluation (category REC) on baseline-passing clean captures
% LEGACY: tone / narrowband / co-channel OFDM / pulsed experiment from before the BJ-PBJ framework (its results were never committed);
% superseded by run_22 ... run_39. Kept for reference and moved to scripts/legacy/, so the repository root is three levels up.
% The same captured frames are reused for every condition (repeatable). Interference is added
% digitally after the RF chain, so REC isolates the receiver's response to the interference.
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(genpath(root));
out_dir = exp_results_dir('legacy');
B = load(find_result('rf_baseline.mat'));

types = {'tone', 'narrowband', 'ofdm', 'pulsed', 'awgn'};
sirs = -10:5:30;
bi.tone.f_off = 3 * 15625 + 2e3;                   % CW between subcarriers +3 and +4 (off the grid)
bi.narrowband.f_off = -100e3; bi.narrowband.bw = 60e3;   % About 4 subcarriers around -6
bi.ofdm.f_off = 15625 * 10;                        % Same numerology, shifted 10 subcarriers
bi.pulsed.duty = 0.1; bi.pulsed.period = 1000;     % 10% duty, 1 ms period (in-burst SIR)

all_res = [];
for M = [4 16]
    files = B.baseline_files(contains(B.baseline_files, sprintf('_%dqam', M)));
    if isempty(files)
        fprintf('No baseline-passing %d-QAM captures: skipped\n', M);
        continue;
    end
    [refs, P] = rec_build_refs(cellstr(files));
    grid = eval_make_grid(types, sirs, bi, Inf);
    res = eval_run_rec(refs, P, grid, {'practical', 'full_search', 'genie_timing'}, 20 + M);
    for i = 1:numel(res)
        res(i).label = sprintf('%dqam_%s', M, res(i).label);
        res(i).intf_type = sprintf('%dqam_%s', M, res(i).intf_type);
    end
    all_res = [all_res, res]; %#ok<AGROW>
end
T = eval_results_table(all_res);
save(fullfile(out_dir, 'rec_eval.mat'), 'T', 'all_res', 'types', 'sirs', 'bi', '-v7.3');
writetable(T, fullfile(out_dir, 'rec_eval.csv'));

for mode = ["practical", "full_search", "genie_timing"]
    eval_plot_sweep(T, 'fer', 'REC', mode);
    eval_plot_sweep(T, 'ber', 'REC', mode);
end
eval_plot_sweep(T, 'sync_rate', 'REC', 'practical');
eval_plot_sweep(T, 'evm_pct', 'REC', 'genie_timing');

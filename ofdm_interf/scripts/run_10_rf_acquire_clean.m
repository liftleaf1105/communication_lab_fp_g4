%% run_10_rf_acquire_clean: clean-link captures for the baseline (category RF, no interference)
% Supervised measurement. Before running:
%   - findsdru lists both radios with Status 'Success'; 2901 on a USB 3 port, 2920 link stable
%   - fixed antenna positions (or SMA cables + attenuators), distance measured and written below
%   - no other transmitter active near 905 MHz
% Record several sessions per modulation at different times: the baseline must be stable across
% sessions, not only within one.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = fullfile(root, 'data');

cond = struct('distance_m', NaN, 'link', 'unspecified', 'intf_type', 'none');
hw = struct('tx_gain', 20, 'rx_gain', 10, 'topology', 'dual_tx_2901');

files = {};
for M = [4 16]
    if isfinite(cond.distance_m)
        lbl = sprintf('clean_dual_%gm_%dqam', cond.distance_m, M);
    else
        lbl = sprintf('clean_dual_%dqam', M);
    end
    cfg = struct('label', lbl, 'condition', cond, ...
        'n_frames', 100, 'seed0', 10000 * M + 100 * numel(files), 'M', M, 'fs', 1e6, ...
        'hw', hw, 'out_dir', data_dir, 'txinj', []);
    files{end+1} = acq_session(cfg); %#ok<SAGROW>
end
disp(files');

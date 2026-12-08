%% run_10_rf_acquire_clean: clean-link captures for the baseline (category RF, no interference)
% Supervised measurement. Before running:
%   - findsdru lists both radios with Status 'Success'; 2901 on a USB 3 port, 2920 link stable
%   - fixed antenna positions (or SMA cables + attenuators), distance measured and written below
%   - no other transmitter active near 905 MHz; record who supervised and when
% Record several sessions per modulation at different times: the baseline must be stable across
% sessions, not only within one.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = fullfile(root, 'data');

cond = struct('distance_m', 1.0, 'link', 'antenna', 'intf_type', 'none', ...
    'room', 'lab', 'supervisor', '', 'notes', '');
hw = struct('tx_gain', 5, 'rx_gain', 10);           % Lab 5 values; keep them fixed for the whole study

files = {};
for M = [4 16]
    cfg = struct('label', sprintf('clean_%gm_%dqam', cond.distance_m, M), 'condition', cond, ...
        'n_frames', 100, 'seed0', 10000 * M + 100 * numel(files), 'M', M, 'fs', 1e6, ...
        'hw', hw, 'out_dir', data_dir, 'txinj', []);
    files{end+1} = acq_session(cfg); %#ok<SAGROW>
end
disp(files');

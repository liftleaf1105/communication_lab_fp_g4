%% run_30_rf_acquire_txinj: supervised RF captures with the interferer added at the transmitter
% LEGACY: tone / narrowband / co-channel OFDM / pulsed experiment from before the BJ-PBJ framework (its results were never committed);
% superseded by run_22 ... run_39. Kept for reference and moved to scripts/legacy/, so the repository root is three levels up.
% The interferer goes through the real DAC, RF chain, air/cable and receiver together with the
% frame, so receiver effects (gain, quantization, I/Q imbalance, phase noise) act on both.
% It shares the desired signal's channel and CFO (not an independent interferer).
% A clean control session is recorded before and after the sweep to detect drift.
% Run only after run_11 reports PASS for the same setup.
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(genpath(root));
data_dir = exp_data_dir('legacy');

cond = struct('distance_m', NaN, 'link', 'unspecified', 'intf_type', 'none', ...
    'injection', 'tx', 'rf_approved', true);
hw = struct('tx_gain', 5, 'rx_gain', 10);
M = 4;
n_frames = 100;
types = {'tone', 'narrowband', 'ofdm', 'pulsed'};
sirs = [0 10 20];
bi.tone.f_off = 3 * 15625 + 2e3;
bi.narrowband.f_off = -100e3; bi.narrowband.bw = 60e3;
bi.ofdm.f_off = 15625 * 10;
bi.pulsed.duty = 0.1; bi.pulsed.period = 1000;

files = {};
files{end+1} = acq_session(struct('label', sprintf('ctrl_pre_%dqam', M), 'condition', cond, ...
    'n_frames', n_frames, 'seed0', 500000, 'M', M, 'hw', hw, 'out_dir', data_dir, 'txinj', []));
k = 0;
for t = 1:numel(types)
    for s = 1:numel(sirs)
        k = k + 1;
        I = struct('type', types{t}, 'sir_db', sirs(s));
        if isfield(bi, types{t})
            fn = fieldnames(bi.(types{t}));
            for i = 1:numel(fn)
                I.(fn{i}) = bi.(types{t}).(fn{i});
            end
        end
        cfg = struct('label', sprintf('txinj_%s_sir%+g_%dqam', types{t}, sirs(s), M), ...
            'condition', cond, 'n_frames', n_frames, 'seed0', 600000 + 1000 * k, 'M', M, ...
            'hw', hw, 'out_dir', data_dir, 'txinj', I);
        files{end+1} = acq_session(cfg); %#ok<SAGROW>
    end
end
files{end+1} = acq_session(struct('label', sprintf('ctrl_post_%dqam', M), 'condition', cond, ...
    'n_frames', n_frames, 'seed0', 700000, 'M', M, 'hw', hw, 'out_dir', data_dir, 'txinj', []));
disp(files');

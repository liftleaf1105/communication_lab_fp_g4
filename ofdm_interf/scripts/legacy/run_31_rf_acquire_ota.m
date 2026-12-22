%% run_31_rf_acquire_ota: supervised RF captures with an independent over-the-air interferer
% LEGACY: tone / narrowband / co-channel OFDM / pulsed experiment from before the BJ-PBJ framework (its results were never committed);
% superseded by run_22 ... run_39. Kept for reference and moved to scripts/legacy/, so the repository root is three levels up.
% Procedure per condition (two MATLAB instances):
%   1) instance B: rf_interferer_tx(struct('intf', I, 'gain', g, 'duration_s', 300))
%   2) instance A (this script): one acq_session with the interferer ON (gate calibrated with it on)
%   3) stop the interferer; record an 'off' session right after with the same setup
% The SIR over the air is not set digitally: it is estimated in run_32 from the receiver noise
% floor with and without the interferer (calibrate_gate RMS) and the clean-link SNR.
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(genpath(root));
data_dir = exp_data_dir('legacy');

intf_desc = struct('intf_type', 'tone', 'f_off', 3 * 15625 + 2e3, 'itx_gain_db', 0, ...
    'itx_distance_m', 1.0, 'sir_db', NaN);           % Fill in what instance B is running
cond = struct('distance_m', 1.0, 'link', 'antenna');
fn = fieldnames(intf_desc);
for i = 1:numel(fn)
    cond.(fn{i}) = intf_desc.(fn{i});
end
M = 4;
state = input('Interferer state now (on/off): ', 's');
lbl = sprintf('ota_%s_g%+g_%s_%dqam', intf_desc.intf_type, intf_desc.itx_gain_db, state, M);
if strcmpi(state, 'off')
    cond.intf_type = 'none';
end
f = acq_session(struct('label', lbl, 'condition', cond, 'n_frames', 100, ...
    'seed0', 800000 + round(1e3 * rand), 'M', M, 'hw', struct('tx_gain', 5, 'rx_gain', 10), ...
    'out_dir', data_dir, 'txinj', []));
disp(f);

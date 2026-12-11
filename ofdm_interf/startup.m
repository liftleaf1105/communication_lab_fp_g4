% STARTUP: Add all ofdm_interf folders to the MATLAB path (runs automatically when MATLAB opens this folder).
root = fileparts(mfilename('fullpath'));
for d = {'common', 'acq', 'channel', 'rx', 'eval', 'scripts'}
    p = fullfile(root, d{1});
    if isfolder(p), addpath(p); end
end
for d = {'data', 'results'}
    p = fullfile(root, d{1});
    if ~isfolder(p), mkdir(p); end
end
fprintf('[ofdm_interf] Path ready: %s\n', root);
fprintf('  Software check : run_00_sim_selftest  |  BJ/PBJ SIM : run_22_sim_bj_pbj\n');
fprintf('  Hardware check : run_01_hw_check      |  Clean cap  : run_10_rf_acquire_clean\n');

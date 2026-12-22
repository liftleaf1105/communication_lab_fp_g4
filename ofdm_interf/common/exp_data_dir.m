function d = exp_data_dir(name)
% EXP_DATA_DIR: Folder with the raw RF captures (RF_*.mat) of one experiment: <ofdm_interf>/data/<name>.
% One folder per experiment keeps captures with equal labels apart (for example the 2026-12-12 PBJ_narrow
% rerun and the afternoon BJ/PBJ run), and every script finds its captures through this one function.
%   clean | bjpbj_4qam | pbj_narrow_rerun_4qam | sweep_aj_random_4qam | pulse_4qam | all_jammers_16qam | legacy
% data/<name>/MANIFEST.csv lists the files (written by tools/capture_manifest.py); the .mat files are
% not in Git.
d = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'data', name);
end

function d = exp_results_dir(name)
% EXP_RESULTS_DIR: results/<name>/ holds the CSV summaries, checksum lists and local .mat files of one
% experiment (see exp_data_dir for the raw captures). The folder is created when it does not exist.
%   gates | bjpbj_4qam | pbj_narrow_rerun_4qam | sweep_aj_random_4qam | pulse_4qam | preamble_pilot_4qam
%   | all_jammers_16qam | ofdm_im | report
d = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'results', name);
if ~isfolder(d), mkdir(d); end
end

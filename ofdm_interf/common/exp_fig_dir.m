function d = exp_fig_dir(name, kind)
% EXP_FIG_DIR: results/<name>/figures/<kind>/ for the figures of one experiment (created if missing).
%   kind: 'sim' | 'rec' | 'rf' (the result category of the script), or a topic name for the report folder.
d = fullfile(exp_results_dir(name), 'figures', kind);
if ~isfolder(d), mkdir(d); end
end

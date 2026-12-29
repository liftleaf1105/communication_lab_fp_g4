function f = find_result(name)
% FIND_RESULT: full path of a derived result file (CSV or MAT) by its name. Result files live in
% results/<experiment>/, and file names are unique across experiments, so a script that needs a result of
% another experiment (for example rf_baseline.mat from gates/, or sim_bjpbj.csv) does not hard-code the folder.
% If nothing is found it returns the legacy flat path results/<name> (normally absent), so exist(f, 'file')
% is simply false for an optional file. Two files with the same name in different experiments are an error.
root = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'results');
name = char(name);
hits = dir(fullfile(root, '*', name));
hits = hits(~[hits.isdir]);
if numel(hits) > 1
    error('find_result:ambiguous', '%s exists in several experiment folders: %s', name, strjoin(string({hits.folder}), ', '));
end
if isscalar(hits)
    f = fullfile(hits.folder, hits.name);
else
    f = fullfile(root, name);
end
end

function files = eval_save_figs(fig_dir)
% EVAL_SAVE_FIGS: Export every open figure to <fig_dir>/NN_<figure name>.png (NN = creation order, 150 dpi).
% The name comes from the figure's 'Name' (else its first axes title); runs of other characters become '_'.
% Call it at the end of an analysis script so the figures can be rebuilt from the repository alone.
if ~isfolder(fig_dir), mkdir(fig_dir); end
figs = findall(0, 'Type', 'figure');
[~, ord] = sort([figs.Number]);
figs = figs(ord);
files = strings(numel(figs), 1);
for i = 1:numel(figs)
    nm = string(get(figs(i), 'Name'));
    if strlength(nm) == 0
        ax = findobj(figs(i), 'Type', 'axes');
        if ~isempty(ax) && ~isempty(ax(1).Title.String)
            nm = string(ax(1).Title.String);
        else
            nm = sprintf('fig_%02d', i);
        end
    end
    nm = regexprep(nm, '[^A-Za-z0-9+\-]+', '_');
    files(i) = fullfile(fig_dir, sprintf('%02d_%s.png', i, nm));
    exportgraphics(figs(i), files(i), 'Resolution', 150);
end
end

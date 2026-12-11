function res = bjpbj_relabel(res, prefix)
% BJPBJ_RELABEL: Set res(i).intf_type to the scenario name (BJ / PBJ_narrow / PBJ_half) taken from
% the label, because eval_run_* only record the generator type ('awgn' / 'narrowband'), which
% would merge the two PBJ scenarios into one curve in eval_plot_sweep.
if nargin < 2, prefix = ""; end
for i = 1:numel(res)
    lbl = char(res(i).label);
    lbl = regexprep(lbl, '^(txinj_|dualtx_|bjpbj_)', '');
    tok = regexp(lbl, '^(.*?)_sir', 'tokens', 'once');
    if isempty(tok)
        res(i).intf_type = "none";
    else
        res(i).intf_type = string(prefix) + string(tok{1});
    end
end
end

function eval_plot_sweep(T, metric, category, rx_mode, ttl)
% EVAL_PLOT_SWEEP: metric vs SIR, one line per interference type, for ONE category and ONE receiver
% mode (categories are never mixed in one plot line). BER/FER of 0 are drawn at the lower plot edge
% with an open marker, because 0 errors only means "below 1/N".
%   metric : 'ber' | 'fer' | 'sync_rate' | 'evm_pct' | 'mer_db' | ...
if nargin < 5
    ttl = sprintf('%s, %s, %s', metric, category, rx_mode);
end
sel = T.category == string(category) & T.rx_mode == string(rx_mode) & isfinite(T.sir_db);
U = T(sel, :);
if isempty(U)
    warning('eval_plot_sweep: no rows for %s / %s', category, rx_mode);
    return;
end
types = unique(U.intf_type, 'stable');
logy = any(strcmp(metric, {'ber', 'fer'}));
figure('Name', ttl);
hold on;
h = gobjects(numel(types), 1);
for i = 1:numel(types)
    V = sortrows(U(U.intf_type == types(i), :), 'sir_db');
    y = V.(metric);
    if logy
        floor_v = 0.5 ./ max(V.n_bits, 1);
        if strcmp(metric, 'fer')
            floor_v = 0.5 ./ max(V.n_frames, 1);
        end
        z = y == 0;
        y(z) = floor_v(z);
        h(i) = plot(V.sir_db, y, '-o', 'LineWidth', 1.3);
        plot(V.sir_db(z), y(z), 'o', 'Color', h(i).Color, 'MarkerFaceColor', 'w', 'HandleVisibility', 'off');
    else
        h(i) = plot(V.sir_db, y, '-o', 'LineWidth', 1.3);
    end
end
hold off;
grid on;
if logy
    set(gca, 'YScale', 'log');
end
xlabel('SIR (dB)');
ylabel(strrep(metric, '_', '\_'));
title(ttl, 'Interpreter', 'none');
legend(h, cellstr(types), 'Location', 'best', 'Interpreter', 'none');
end

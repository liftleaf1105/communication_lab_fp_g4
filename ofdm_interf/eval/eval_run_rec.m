function res = eval_run_rec(refs, P, grid, modes, seed0)
% EVAL_RUN_REC: Recorded-IQ evaluation (category REC). For every condition in grid, the same clean
% hardware frames (refs) get the condition's interference / extra noise added digitally, then go
% through the offline trigger and receiver. Fixed seeds make every run repeatable.
%   grid(k).label, grid(k).intf (struct, see intf_generate), grid(k).snr_db (Inf = keep capture SNR)
if nargin < 4 || isempty(modes)
    modes = {'practical', 'full_search', 'genie_timing'};
end
if nargin < 5
    seed0 = 1;
end
res = struct('category', {}, 'source', {}, 'label', {}, 'intf_type', {}, 'sir_db', {}, ...
    'snr_db', {}, 'rx_mode', {}, 'A', {}, 'Fs', {});
for k = 1:numel(grid)
    C = struct('intf', grid(k).intf, 'snr_db', grid(k).snr_db);
    n_refs = numel(refs);
    signal_power = nan(n_refs, 1);
    jammer_power = nan(n_refs, 1);
    jammer_power_on = nan(n_refs, 1);
    jammer_on_fraction = nan(n_refs, 1);
    noise_power = nan(n_refs, 1);
    sig_valid = false(n_refs, 1);
    recs = repmat(struct('rx', [], 'g', [], 'tx_bits', [], 'true_start', NaN, 'copy_spacing', P.buf_len), n_refs, 1);
    for i = 1:n_refs
        Ci = C;
        if isfield(refs(i), 'g') && ~isempty(refs(i).g) && refs(i).g > 2200
            Ci.noise_end = min(refs(i).ref_start - 200, refs(i).g - 200);
        end
        [y, info] = rec_inject(refs(i).rx, refs(i).ref_start, P, Ci, seed0 + 1000 * k + i);
        sig_valid(i) = info.signal_power_valid;
        signal_power(i) = info.P_sig;
        jammer_power(i) = info.jammer_power_frame;
        jammer_power_on(i) = info.jammer_power_on;
        jammer_on_fraction(i) = info.jammer_on_fraction;
        noise_power(i) = info.noise_power_total;
        recs(i).rx = y;
        recs(i).g = rx_trigger(y, info.noise_range, P);
        recs(i).tx_bits = refs(i).tx_bits;
        recs(i).true_start = refs(i).ref_start;
    end
    if any(~sig_valid)
        warning('eval_run_rec:invalidSignalPower', ...
            '%s: %d of %d reference(s) had invalid signal power estimate and were excluded.', ...
            grid(k).label, sum(~sig_valid), n_refs);
    end
    recs_valid = recs(sig_valid);
    for m = 1:numel(modes)
        c = arrayfun(@(rr) rx_process_record(rr, P, modes{m}), recs_valid, 'UniformOutput', false);
        Fs = [c{:}];
        A = eval_aggregate(Fs);
        A.signal_power = mean(signal_power, 'omitnan');
        A.jammer_power = mean(jammer_power, 'omitnan');
        A.jammer_power_on = mean(jammer_power_on, 'omitnan');
        A.jammer_on_fraction = mean(jammer_on_fraction, 'omitnan');
        A.noise_power = mean(noise_power, 'omitnan');
        A.n_signal_power_valid = sum(sig_valid);
        A.n_rx_window_power_valid = NaN;
        res(end+1) = struct('category', "REC", 'source', "refs", 'label', string(grid(k).label), ...
            'intf_type', string(grid(k).intf(1).type), 'sir_db', grid(k).intf(1).sir_db, ...
            'snr_db', grid(k).snr_db, 'rx_mode', string(modes{m}), 'A', A, 'Fs', Fs); %#ok<AGROW>
    end
    fprintf('REC %-28s done (%d frames)\n', grid(k).label, numel(refs));
end
end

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
    recs = repmat(struct('rx', [], 'g', [], 'tx_bits', [], 'true_start', NaN, 'copy_spacing', P.buf_len), numel(refs), 1);
    for i = 1:numel(refs)
        [y, info] = rec_inject(refs(i).rx, refs(i).ref_start, P, C, seed0 + 1000 * k + i);
        recs(i).rx = y;
        recs(i).g = rx_trigger(y, info.noise_range, P);
        recs(i).tx_bits = refs(i).tx_bits;
        recs(i).true_start = refs(i).ref_start;
    end
    for m = 1:numel(modes)
        c = arrayfun(@(rr) rx_process_record(rr, P, modes{m}), recs, 'UniformOutput', false);
        Fs = [c{:}];
        res(end+1) = struct('category', "REC", 'source', "refs", 'label', string(grid(k).label), ...
            'intf_type', string(grid(k).intf(1).type), 'sir_db', grid(k).intf(1).sir_db, ...
            'snr_db', grid(k).snr_db, 'rx_mode', string(modes{m}), 'A', eval_aggregate(Fs), 'Fs', Fs); %#ok<AGROW>
    end
    fprintf('REC %-28s done (%d frames)\n', grid(k).label, numel(refs));
end
end

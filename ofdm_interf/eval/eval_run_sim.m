function res = eval_run_sim(P, grid, n_frames, modes, seed0)
% EVAL_RUN_SIM: Software simulation (category SIM). New seeded frames go through ch_apply with
% the condition's channel, impairments, interference and noise, then the offline trigger and receiver.
%   grid(k).label, grid(k).ch (struct for ch_apply, incl. .intf and .snr_db)
if nargin < 4 || isempty(modes)
    modes = {'practical', 'full_search', 'genie_timing'};
end
if nargin < 5
    seed0 = 1;
end
res = struct('category', {}, 'source', {}, 'label', {}, 'intf_type', {}, 'sir_db', {}, ...
    'snr_db', {}, 'rx_mode', {}, 'A', {}, 'Fs', {});
for k = 1:numel(grid)
    signal_power = nan(n_frames, 1);
    jammer_power = nan(n_frames, 1);
    jammer_power_on = nan(n_frames, 1);
    jammer_on_fraction = nan(n_frames, 1);
    noise_power = nan(n_frames, 1);
    recs = repmat(struct('rx', [], 'g', [], 'tx_bits', [], 'tx_symbols', [], 'true_start', NaN, ...
        'copy_spacing', 0), n_frames, 1);
    for f = 1:n_frames
        T = make_tx_frame(P, seed0 + f);
        [y, info] = ch_apply(T.frame, P, grid(k).ch, seed0 + 1e5 * k + f);
        signal_power(f) = info.P_sig;
        jammer_power(f) = info.jammer_power_frame;
        jammer_power_on(f) = info.jammer_power_on;
        jammer_on_fraction(f) = info.jammer_on_fraction;
        noise_power(f) = info.noise_var;
        recs(f).rx = y;
        recs(f).g = rx_trigger(y, info.noise_range, P);
        recs(f).tx_bits = T.bits;
        recs(f).tx_symbols = T.symbols;
        recs(f).true_start = info.true_start;
    end
    intf = struct('type', 'none', 'sir_db', Inf);
    if isfield(grid(k).ch, 'intf') && ~isempty(grid(k).ch.intf)
        intf = grid(k).ch.intf(1);
    end
    snr = Inf;
    if isfield(grid(k).ch, 'snr_db')
        snr = grid(k).ch.snr_db;
    end
    for m = 1:numel(modes)
        c = arrayfun(@(rr) rx_process_record(rr, P, modes{m}), recs, 'UniformOutput', false);
        Fs = [c{:}];
        A = eval_aggregate(Fs);
        A.signal_power = mean(signal_power, 'omitnan');
        A.jammer_power = mean(jammer_power, 'omitnan');
        A.jammer_power_on = mean(jammer_power_on, 'omitnan');
        A.jammer_on_fraction = mean(jammer_on_fraction, 'omitnan');
        A.noise_power = mean(noise_power, 'omitnan');
        A.n_signal_power_valid = sum(isfinite(signal_power) & signal_power > 0);
        A.n_rx_window_power_valid = NaN;
        res(end+1) = struct('category', "SIM", 'source', "ch_apply", 'label', string(grid(k).label), ...
            'intf_type', string(intf.type), 'sir_db', intf.sir_db, 'snr_db', snr, ...
            'rx_mode', string(modes{m}), 'A', A, 'Fs', Fs); %#ok<AGROW>
    end
    fprintf('SIM %-28s done (%d frames)\n', grid(k).label, n_frames);
end
end

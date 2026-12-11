function res = eval_process_rf(file, modes)
% EVAL_PROCESS_RF: Offline receiver + metrics for one supervised RF capture file (category RF).
% Frames whose acquisition failed for hardware reasons ('hw_failed') or that captured the previous
% frame ('stale_frame') are left out of the link statistics and only counted as acquisition errors. Frames whose trigger never fired
% ('no_trigger') stay in: they count as detection failures (frame errors).
% For an over-the-air interferer that is on all the time, snr_td_db is the measured SINR.
if nargin < 2
    modes = {'practical', 'full_search'};
end
Sx = load(file);
meta = Sx.meta;
recs = Sx.recs;
P = ofdm_config('fs', meta.P.fs, 'M', meta.P.M, 'fc', meta.P.fc, 'num_ofdm_sym', meta.P.num_ofdm_sym);

recs = flag_stale(recs, P);
keep = find(~ismember(string({recs.outcome}), ["hw_failed", "stale_frame"]));
R = repmat(struct('rx', [], 'g', [], 'tx_bits', [], 'true_start', NaN, 'copy_spacing', P.buf_len), numel(keep), 1);
for i = 1:numel(keep)
    r = recs(keep(i));
    R(i).rx = r.rx;
    R(i).g = r.g;
    R(i).tx_bits = r.tx_bits;
end

[intf_type, sir_db] = describe_condition(meta);
res = struct('category', {}, 'source', {}, 'label', {}, 'intf_type', {}, 'sir_db', {}, ...
    'snr_db', {}, 'rx_mode', {}, 'A', {}, 'Fs', {});
for m = 1:numel(modes)
    if strcmpi(modes{m}, 'genie_timing')
        continue;                                  % No true start is known for RF captures
    end
    c = arrayfun(@(rr) rx_process_record(rr, P, modes{m}), R, 'UniformOutput', false);
    Fs = [c{:}];
    A = eval_aggregate(Fs, recs);
    recs_keep = recs(keep);
    txinfo = {recs_keep.txinj};
    txinfo = txinfo(cellfun(@(v) isstruct(v) && isfield(v, 'signal_power_after_backoff'), txinfo));
    A.signal_power = NaN;
    A.jammer_power = NaN;
    A.jammer_power_on = NaN;
    A.jammer_on_fraction = NaN;
    A.noise_power = NaN;
    A.n_signal_power_valid = numel(txinfo);
    rx_power = nan(numel(recs_keep), 1);
    for j = 1:numel(recs_keep)
        if ~isempty(recs_keep(j).rx)
            rx_power(j) = mean(abs(double(recs_keep(j).rx)).^2);
        end
    end
    A.n_rx_window_power_valid = sum(~isnan(rx_power));
    A.rx_window_power = mean(rx_power, 'omitnan');
    if ~isempty(txinfo)
        A.signal_power = mean(cellfun(@(v) v.signal_power_after_backoff, txinfo));
        A.jammer_power = mean(cellfun(@(v) v.jammer_power_after_backoff, txinfo));
        has_on = cellfun(@(v) isfield(v, 'jammer_power_on_after_backoff'), txinfo);
        if any(has_on)
            A.jammer_power_on = mean(cellfun(@(v) v.jammer_power_on_after_backoff, txinfo(has_on)));
        end
        has_frac = cellfun(@(v) isfield(v, 'jammer_on_fraction'), txinfo);
        if any(has_frac)
            A.jammer_on_fraction = mean(cellfun(@(v) v.jammer_on_fraction, txinfo(has_frac)));
        end
    end
    res(end+1) = struct('category', "RF", 'source', string(file), 'label', meta.label, ...
        'intf_type', intf_type, 'sir_db', sir_db, 'snr_db', NaN, 'rx_mode', string(modes{m}), ...
        'A', A, 'Fs', Fs); %#ok<AGROW>
end
end

function recs = flag_stale(recs, P)
% A capture that decodes to the PREVIOUS frame's bits (BER > 0.25 against its own bits, < 0.1
% against the previous ones) was triggered by leftover samples: acquisition error, not link error.
for f = 2:numel(recs)
    if recs(f).outcome ~= "captured"
        continue;
    end
    S = rx_sync(recs(f).rx, recs(f).g, P);
    if ~S.sync_ok
        continue;
    end
    D = rx_demod_frame(double(recs(f).rx), S.start, P);
    b_cur = mean(D.rx_bits(:) ~= logical(recs(f).tx_bits(:)));
    b_prev = mean(D.rx_bits(:) ~= logical(recs(f-1).tx_bits(:)));
    if b_cur > 0.25 && b_prev < 0.1
        recs(f).outcome = "stale_frame";
    end
end
end

function [intf_type, sir_db] = describe_condition(meta)
intf_type = "none";
sir_db = Inf;
if isfield(meta, 'txinj') && ~isempty(meta.txinj)
    intf_type = "txinj_" + string(meta.txinj(1).type);
    sir_db = meta.txinj(1).sir_db;
elseif isfield(meta.condition, 'intf_type') && ~any(strcmpi(meta.condition.intf_type, {'none', 'txinj'}))
    intf_type = "ota_" + string(meta.condition.intf_type);
    if isfield(meta.condition, 'sir_db')
        sir_db = meta.condition.sir_db;            % Nominal (setup) value; compare with snr_td_db
    else
        sir_db = NaN;
    end
end
end

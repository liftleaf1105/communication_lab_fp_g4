function [T, best_fc] = scan_channels(radio_Rx, fc_list, dwell_sec, n_pass)
% SCAN_CHANNELS: Receive-only sweep over candidate carriers, run BEFORE anything is transmitted.
%   [T, best_fc] = scan_channels(radio_Rx, [905 915 920]*1e6, 0.35, 2)
% Every carrier is visited n_pass times for dwell_sec each, with the passes spread over the whole sweep,
% because other groups send short bursts. Carriers are ranked by their WORST block peak, not the median:
% a single burst above the gate is enough to spoil a capture. burst_pct is the share of blocks whose peak
% is more than twice the quietest block seen in the whole sweep.
% The carrier is retuned while streaming (no release, which costs about 3 s per carrier); the first blocks
% after each retune are discarded because they can still hold samples from the previous carrier.
% radio_Rx is left tuned to best_fc. T is sorted from cleanest to busiest.
if nargin < 3 || isempty(dwell_sec), dwell_sec = 0.35; end
if nargin < 4 || isempty(n_pass), n_pass = 2; end
N_DISCARD = 3;
nF = numel(fc_list);
n_need = max(3, ceil(dwell_sec * 1e6 / radio_Rx.SamplesPerFrame));       % fs = 1 MS/s
pk = cell(nF, 1);
acc = zeros(nF, 1);
cnt = zeros(nF, 1);
for ps = 1:n_pass
    for i = 1:nF
        radio_Rx.CenterFrequency = fc_list(i);
        got_n = 0;
        for b = 1:(n_need + N_DISCARD) * 4
            [r, len] = step(radio_Rx);
            if len == 0, continue; end
            got_n = got_n + 1;
            if got_n <= N_DISCARD, continue; end
            x = r(1:len);
            pk{i}(end+1) = max(abs(x));
            acc(i) = acc(i) + sum(abs(x).^2);
            cnt(i) = cnt(i) + double(len);
            if got_n >= n_need + N_DISCARD, break; end
        end
    end
end
got = ~cellfun(@isempty, pk);
if ~any(got) || all(cellfun(@(p) all(p == 0), pk(got)))
    error('scan_channels: no samples received from the RX USRP.');
end
floor_pk = min(cellfun(@min, pk(got)));
worst = inf(nF, 1); med = inf(nF, 1); burst = 100 * ones(nF, 1);
for i = find(got(:))'
    worst(i) = max(pk{i});
    med(i)   = median(pk{i});
    burst(i) = 100 * mean(pk{i} > 2 * floor_pk);
end
T = table(fc_list(:) / 1e6, worst, med, sqrt(acc ./ cnt), burst, ...
    'VariableNames', {'fc_MHz', 'worst_pk', 'median_pk', 'rms', 'burst_pct'});
T = sortrows(T, 'worst_pk');
best_fc = T.fc_MHz(1) * 1e6;
radio_Rx.CenterFrequency = best_fc;
for b = 1:N_DISCARD, step(radio_Rx); end
end

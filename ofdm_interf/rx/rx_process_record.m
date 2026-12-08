function F = rx_process_record(rec, P, mode)
% RX_PROCESS_RECORD: Offline receiver for one recorded (or simulated) frame window.
%   rec.rx         : received window (complex column)
%   rec.g          : trigger index ([] if the trigger did not fire)
%   rec.tx_bits    : transmitted bits; rec.tx_symbols (optional, rebuilt from bits if missing)
%   rec.true_start : first STS sample in rec.rx if known (simulation / reference), else NaN
%   mode : 'practical'    trigger -> rx_sync near the trigger -> demodulate only if sync_ok
%          'full_search'  ignore the trigger, search the whole window (isolates the trigger)
%          'genie_timing' demodulate at rec.true_start (isolates synchronization; SIM/REC only)
% Returns one row of frame metrics (eval_frame).
if ~isfield(rec, 'true_start') || isempty(rec.true_start)
    rec.true_start = NaN;
end
if ~isfield(rec, 'tx_symbols') || isempty(rec.tx_symbols)
    rec.tx_symbols = reshape(qammod(double(rec.tx_bits(:)), P.M, 'InputType', 'bit', 'UnitAveragePower', true), ...
        numel(P.data_idx), P.num_ofdm_sym);
end
r = double(rec.rx(:));
trigger_ok = true;
D = [];

switch lower(mode)
    case 'practical'
        if isempty(r) || isempty(rec.g)
            trigger_ok = false;
            S = rx_sync_checks(r, NaN, P);
        else
            S = rx_sync(r, rec.g, P);
        end
    case 'full_search'
        if isempty(r)
            trigger_ok = false;
            S = rx_sync_checks(r, NaN, P);
        else
            S = rx_sync(r, [], P);
        end
    case 'genie_timing'
        if isnan(rec.true_start)
            error('rx_process_record: genie_timing needs rec.true_start.');
        end
        S = rx_sync_checks(r, rec.true_start, P);
        S.sync_ok = S.in_buffer;                  % Timing is given, so only the buffer limits apply
    otherwise
        error('rx_process_record: unknown mode %s', mode);
end

if S.sync_ok
    D = rx_demod_frame(r, S.start, P);
end
F = eval_frame(S, D, rec, P);
F.trigger_ok = trigger_ok;
F.rx_mode = string(mode);
end

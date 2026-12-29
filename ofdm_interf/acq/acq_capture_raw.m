function [cap, alog] = acq_capture_raw(radio_Tx, radio_Rx, tx_buf, gate, P, hw)
% ACQ_CAPTURE_RAW: Hardware acquisition only (Lab 5 capture_frame_x steps 1-3).
% Transmit, drain stale blocks until one exceeds the gate, keep previous + gated + next block,
% and store the raw window. NO synchronization or quality check is done here.
% Retries happen only for hardware errors (USRP exception, RX overflow, no data, RX buffer not
% flushed before transmitting), which do not
% depend on the radio channel. A gate that never opens is logged as 'no_trigger' and, by
% default, not retried: it is a receiver detection failure and must count in the statistics.
W = P.buf_len;
cap = struct('rx', single([]), 'g', [], 'crop_offset', NaN, 'outcome', "hw_failed");
alog = struct('attempt', {}, 'outcome', {}, 'msg', {}, 't', {});

for attempt = 1:hw.max_hw_retry
    t = datetime('now');
    try
        % 0. Flush before transmitting: read until hw.flush_quiet consecutive reads are empty or
        %    below the gate, so an above-gate block after step 1 cannot be a leftover of the
        %    previous frame. Not flushed within max_blocks -> 'stale_buffer', retried (hardware).
        prev_blk = [];
        q = 0;
        nb = 0;
        while q < hw.flush_quiet && nb < hw.max_blocks
            [rcv, len] = step(radio_Rx);
            nb = nb + 1;
            if len == 0
                q = q + 1;
            elseif max(abs(rcv(1:len))) <= gate
                q = q + 1;
                prev_blk = rcv(1:len);
            else
                q = 0;
            end
        end
        if q < hw.flush_quiet
            alog = add_log(alog, attempt, "stale_buffer", sprintf('not quiet after %d reads', nb), t);
            continue;
        end

        % 1. Transmit the frame copies
        step(radio_Tx, tx_buf);

        % 2. Drain stale samples: discard valid blocks until one exceeds the gate (len = 0 -> empty read)
        %    Keep prev_blk from step 0 if the very first block already contains the frame.
        blk = [];
        hit = false;
        ovf_blk = false;
        b = 0;
        n_empty = 0;
        while b < hw.max_blocks && n_empty < hw.max_empty
            [rcv, len, ovf] = step(radio_Rx);
            if len == 0
                n_empty = n_empty + 1;
                continue;
            end
            n_empty = 0;
            b = b + 1;
            cur = rcv(1:len);
            if max(abs(cur)) > gate
                blk = cur;
                ovf_blk = ovf;                       % Samples lost right before the gated block
                hit = true;
                break;
            end
            prev_blk = cur;
        end
        if ~hit
            if n_empty >= hw.max_empty
                alog = add_log(alog, attempt, "no_data", sprintf('%d empty reads', n_empty), t);
                continue;
            end
            alog = add_log(alog, attempt, "no_trigger", sprintf('gate %.4g not exceeded in %d blocks', gate, b), t);
            if hw.retry_no_trigger
                continue;
            end
            cap.outcome = "no_trigger";
            return;
        end

        % 3. Keep previous + gated + next valid block (the frame may straddle a block boundary)
        nxt = [];
        ovf_nxt = false;
        n_empty = 0;
        while isempty(nxt) && n_empty < hw.max_empty
            [rcv, len, ovf] = step(radio_Rx);
            if len > 0
                nxt = rcv(1:len);
                ovf_nxt = ovf;                       % Samples lost between the gated and the next block
            else
                n_empty = n_empty + 1;
            end
        end
        if isempty(nxt)
            alog = add_log(alog, attempt, "no_data", 'no block after the gated block', t);
            continue;
        end
        rx = [prev_blk; blk; nxt];
        if ovf_blk || ovf_nxt
            alog = add_log(alog, attempt, "overflow", 'RX overflow inside the kept window', t);
            continue;
        end
    catch ME
        alog = add_log(alog, attempt, "usrp_error", ME.message, t);
        continue;
    end

    % Keep the part around the trigger: 3 frame lengths before, 7 after (3 copies stay < 50% so median(T) sits in noise)
    g = numel(prev_blk) + find(abs(blk) > gate, 1);
    c_lo = max(1, g - 3 * W);
    c_hi = min(numel(rx), g + 7 * W);
    cap.rx = single(rx(c_lo:c_hi));
    cap.g = g - c_lo + 1;
    cap.crop_offset = c_lo - 1;
    cap.outcome = "captured";
    alog = add_log(alog, attempt, "captured", '', t);
    return;
end
end

function alog = add_log(alog, attempt, outcome, msg, t)
alog(end+1) = struct('attempt', attempt, 'outcome', outcome, 'msg', string(msg), 't', t);
end

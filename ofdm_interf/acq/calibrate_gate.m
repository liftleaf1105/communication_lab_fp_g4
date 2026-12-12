function [gate, pk, rms_n] = calibrate_gate(radio_Rx, n_blocks)
% CALIBRATE_GATE: Starts the RX stream and sets the gate to 4x the noise peak while nothing is
% transmitted (Lab 5 rule). With an external interferer running, call it with the interferer ON:
% the gate then sits above noise + interference. Also returns the peak and RMS for logging.
pk = 0;
acc = 0;
cnt = 0;
for b = 1:n_blocks + 2
    [r, len] = step(radio_Rx);
    if b > 2 && len > 0                          % Skip the first 2 blocks (start-up transient)
        pk = max(pk, max(abs(r(1:len))));
        acc = acc + sum(abs(r(1:len)).^2);
        cnt = cnt + double(len);
    end
end
if pk == 0
    error('calibrate_gate: no samples received from the RX USRP.');
end
gate = 4 * pk;
rms_n = sqrt(acc / cnt);
end

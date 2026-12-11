function T = bjpbj_add_measurements(T, P, S)
% Add nominal spectral coverage and digital power provenance to BJ/PBJ results.
% RF settings come from each capture, so old captures are not relabeled with
% the current scenario settings. Power values are not calibrated RF power.
n = height(T);
T.jammer_center_offset_hz = nan(n, 1);
T.jammer_bandwidth_hz = nan(n, 1);
T.rho_data = nan(n, 1);
T.rho_active = nan(n, 1);
T.jammed_data_tones = nan(n, 1);
T.jammed_pilot_tones = nan(n, 1);
T.jammed_data_indices = strings(n, 1);
T.power_reference = strings(n, 1);
for i = 1:n
    rowP = P;
    cat = string(T.category(i));
    switch cat
        case "RF"
            T.power_reference(i) = "RF TX digital after backoff and saved RX IQ window; RF power uncalibrated";
            capture = load(char(T.source(i)), 'meta');
            if isfield(capture.meta, 'hw') && isfield(capture.meta.hw, 'topology') && ...
                    strcmp(capture.meta.hw.topology, 'dual_tx_2901')
                T.power_reference(i) = "Dual-TX digital before separate RF paths; RX SIR uncalibrated";
            end
            rowP = capture.meta.P;
            if ~isfield(capture.meta, 'txinj') || isempty(capture.meta.txinj)
                continue;
            end
            I = capture.meta.txinj(1);
        case "SIM"
            T.power_reference(i) = "SIM digital at jammer injection before receiver impairments";
            idx = find(string({S.name}) == T.intf_type(i), 1);
            if isempty(idx)
                continue;
            end
            I = S(idx).intf;
        case "REC"
            T.power_reference(i) = "REC clean RX IQ signal/noise estimate plus offline digital jammer; RF power uncalibrated";
            idx = find(string({S.name}) == T.intf_type(i), 1);
            if isempty(idx)
                continue;
            end
            I = S(idx).intf;
        otherwise
            T.power_reference(i) = "unknown category: " + cat;
            warning('bjpbj_add_measurements:unknownCategory', 'Unknown category "%s" at row %d.', cat, i);
            continue;
    end
    data_freq = rowP.data_subc * rowP.fs / rowP.N_fft;
    pilot_freq = (rowP.pilot_idx - (rowP.N_fft / 2 + 1)) * rowP.fs / rowP.N_fft;
    if strcmpi(I.type, 'awgn')
        center = 0;
        bandwidth = rowP.fs;
        data_hit = true(size(data_freq));
        pilot_hit = true(size(pilot_freq));
    elseif strcmpi(I.type, 'narrowband') && isfield(I, 'f_off') && isfield(I, 'bw')
        center = I.f_off;
        bandwidth = I.bw;
        data_hit = abs(data_freq - center) <= bandwidth / 2;
        pilot_hit = abs(pilot_freq - center) <= bandwidth / 2;
    else
        continue;
    end
    T.jammer_center_offset_hz(i) = center;
    T.jammer_bandwidth_hz(i) = bandwidth;
    T.jammed_data_tones(i) = sum(data_hit);
    T.jammed_pilot_tones(i) = sum(pilot_hit);
    T.rho_data(i) = sum(data_hit) / numel(data_freq);
    T.rho_active(i) = (sum(data_hit) + sum(pilot_hit)) / (numel(data_freq) + numel(pilot_freq));
    T.jammed_data_indices(i) = string(mat2str(rowP.data_subc(data_hit)));
end
end

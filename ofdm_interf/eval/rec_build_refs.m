function [refs, P, info] = rec_build_refs(files)
% REC_BUILD_REFS: Clean hardware frames used as the basis of recorded-IQ evaluation (category REC).
% A frame is kept if the clean-link receiver synchronizes AND its capture is intact (no sample
% drops, quiet zeros). Bit errors are NOT a selection criterion, so the reference set is not
% biased towards lucky frames. The reference start is moved to the first of the 3 copies so that
% the samples before it are frame-free.
if ischar(files) || isstring(files)
    files = cellstr(files);
end
refs = struct('rx', {}, 'ref_start', {}, 'g', {}, 'tx_bits', {}, 'seed', {}, 'source', {});
info = struct('n_records', 0, 'n_captured', 0, 'n_sync', 0, 'n_kept', 0);
P = [];
for fi = 1:numel(files)
    Sx = load(files{fi});
    Pi = ofdm_config('fs', Sx.meta.P.fs, 'M', Sx.meta.P.M, 'fc', Sx.meta.P.fc, ...
        'num_ofdm_sym', Sx.meta.P.num_ofdm_sym);
    if isempty(P)
        P = Pi;
    elseif Pi.M ~= P.M || Pi.fs ~= P.fs
        error('rec_build_refs: all files must use the same M and fs.');
    end
    for i = 1:numel(Sx.recs)
        r = Sx.recs(i);
        info.n_records = info.n_records + 1;
        if r.outcome ~= "captured"
            continue;
        end
        info.n_captured = info.n_captured + 1;
        S = rx_sync(r.rx, r.g, P);
        if ~S.sync_ok
            continue;
        end
        info.n_sync = info.n_sync + 1;
        s1 = rx_first_copy(double(r.rx), S.start, P, 3);
        C = rx_sync_checks(r.rx, s1, P);
        if ~(C.sync_ok && C.integrity_ok) || s1 < 2500
            continue;                              % Need intact capture and >= 2000 noise samples before it
        end
        refs(end+1) = struct('rx', r.rx, 'ref_start', s1, 'g', r.g, 'tx_bits', r.tx_bits, 'seed', r.seed, ...
            'source', string(files{fi})); %#ok<AGROW>
    end
end
info.n_kept = numel(refs);
fprintf('rec_build_refs: %d records, %d captured, %d synchronized, %d kept as references\n', ...
    info.n_records, info.n_captured, info.n_sync, info.n_kept);
end

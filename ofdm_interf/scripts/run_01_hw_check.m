%% run_01_hw_check: H0 hardware / software inspection. TRANSMITS NOTHING.
% Checks MATLAB toolboxes, the USRP support package, both radios (findsdru), and that the RX
% radio can stream a few blocks (receive only). Run this first in every lab session.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
out_dir = fullfile(root, 'results');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
chk = struct('item', {}, 'ok', {}, 'detail', {});

v = ver; names = string({v.Name});
chk = rec(chk, 'MATLAB', true, version);
chk = rec(chk, 'Communications Toolbox', any(names == "Communications Toolbox"), '');
chk = rec(chk, 'Signal Processing Toolbox', any(names == "Signal Processing Toolbox"), '');
has_sdru = ~isempty(which('comm.SDRuReceiver')) && ~isempty(which('comm.SDRuTransmitter'));
chk = rec(chk, 'USRP support package (SDRu)', has_sdru, '');
r = struct('Platform', {}, 'SerialNum', {}, 'IPAddress', {}, 'Status', {});
if has_sdru
    try
        r = findsdru;
        for i = 1:numel(r)
            chk = rec(chk, sprintf('radio %d: %s', i, r(i).Platform), strcmp(r(i).Status, 'Success'), ...
                sprintf('serial/ip %s %s status %s', string(r(i).SerialNum), string(r(i).IPAddress), r(i).Status));
        end
        chk = rec(chk, 'USRP-2901 (B210) present', any(strcmp({r.Platform}, 'B210')), '');
        chk = rec(chk, 'USRP-2920 (N200/N210) present', any(ismember({r.Platform}, {'N200/N210/USRP2', 'N200', 'N210'})), ...
            'if missing: check Ethernet, host IP 192.168.10.1, radio IP 192.168.10.2');
    catch ME
        chk = rec(chk, 'findsdru', false, ME.message);
    end
end

% Receive-only streaming test on the 2920 (no transmission anywhere)
rx_ok = false; detail = 'skipped (no USRP-2920 connected)';
idx_2920 = find(ismember({r.Platform}, {'N200/N210/USRP2', 'N200', 'N210'}) & strcmp({r.Status}, 'Success'), 1);
if ~isempty(idx_2920)
    try
        P = ofdm_config();
        hw = acq_default_hw(struct());
        rx = comm.SDRuReceiver('Platform', "N200/N210/USRP2", 'IPAddress', hw.ip_2920, ...
            'CenterFrequency', P.fc, 'Gain', hw.rx_gain, 'DecimationFactor', 100e6 / P.fs, ...
            'SamplesPerFrame', hw.rx_l, 'OutputDataType', 'double');
        c = onCleanup(@() release(rx));
        nOvf = 0; nValid = 0; nEmpty = 0; pk = 0; rmsv = [];
        for k = 1:30
            [d, len, ovf] = step(rx);
            if len == 0, nEmpty = nEmpty + 1; continue; end
            nValid = nValid + 1; nOvf = nOvf + double(ovf > 0);
            pk = max(pk, max(abs(d(1:len)))); rmsv(end+1) = rms(d(1:len)); %#ok<AGROW>
        end
        rx_ok = nValid >= 10 && nOvf == 0;
        detail = sprintf('%d valid, %d empty, %d overflow, noise rms %.2e, peak %.2e', nValid, nEmpty, nOvf, median(rmsv), pk);
        release(rx);
        clear rx c;
    catch ME
        if exist('rx', 'var'), try release(rx); catch, end; clear rx; end
        clear c;
        detail = ME.message;
    end
end
chk = rec(chk, 'RX streaming (30 blocks)', rx_ok, detail);

T = struct2table(chk);
disp(T);
writetable(T, fullfile(out_dir, 'hw_check.csv'));
if all(T.ok), disp('H0 PASS'); else, warning('H0 FAIL: fix the items above before any capture.'); end

function chk = rec(chk, item, ok, detail)
chk(end+1) = struct('item', string(item), 'ok', logical(ok), 'detail', string(detail));
fprintf('%-34s %s  %s\n', item, ternary(ok, 'OK  ', 'FAIL'), detail);
end
function s = ternary(c, a, b)
if c, s = a; else, s = b; end
end

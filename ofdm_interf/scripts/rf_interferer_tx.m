function rf_interferer_tx(cfg)
% RF_INTERFERER_TX: Independent over-the-air interferer from a THIRD radio (not the 2920 TX or
% the 2901 RX of the link). Run it in a second MATLAB instance, start it before acq_session
% (so calibrate_gate sees it), and stop it after. Supervised use only: assigned carrier (905 MHz),
% lowest gain that gives the wanted SIR, hard time limit, cabled setup with attenuators preferred.
%   cfg.platform  : 'B210' (cfg.serial) or 'N200/N210/USRP2' (cfg.ip)
%   cfg.intf      : interferer settings (type, f_off, bw, duty, period, pulse_base), see intf_generate
%   cfg.gain      : TX gain in dB (default 0)
%   cfg.amp       : peak amplitude of the baseband waveform (default 0.3)
%   cfg.duration_s: transmit time (default 60 s, capped at 600 s)
d = struct('platform', 'B210', 'serial', '', 'ip', '192.168.10.3', 'fc', 905e6, 'fs', 1e6, ...
    'gain', 0, 'amp', 0.3, 'duration_s', 60, 'intf', struct('type', 'tone', 'f_off', 50e3), 'seed', 1);
fn = fieldnames(d);
for i = 1:numel(fn)
    if ~isfield(cfg, fn{i}) || isempty(cfg.(fn{i}))
        cfg.(fn{i}) = d.(fn{i});
    end
end
cfg.duration_s = min(cfg.duration_s, 600);
P = ofdm_config('fs', cfg.fs, 'fc', cfg.fc);

N = 50000;
I = cfg.intf;
I.sir_db = 0;
I.active = 'all';
z = intf_generate(N, P, I, 1, RandStream('mt19937ar', 'Seed', cfg.seed), 1);
z = z * (cfg.amp / max(max(abs(real(z))), max(abs(imag(z)))));

if strcmp(cfg.platform, 'B210')
    if isempty(cfg.serial)
        r = findsdru;
        cfg.serial = r(find(strcmp({r.Platform}, 'B210'), 1)).SerialNum;
    end
    tx = comm.SDRuTransmitter('Platform', 'B210', 'SerialNum', cfg.serial, 'CenterFrequency', cfg.fc, ...
        'MasterClockRate', 20e6, 'InterpolationFactor', 20e6 / cfg.fs, 'Gain', cfg.gain);
else
    tx = comm.SDRuTransmitter('Platform', cfg.platform, 'IPAddress', cfg.ip, 'CenterFrequency', cfg.fc, ...
        'InterpolationFactor', 100e6 / cfg.fs, 'Gain', cfg.gain);
end
cleanupObj = onCleanup(@() release(tx));
fprintf('Interferer %s ON at %.3f MHz, gain %g dB, for %g s (Ctrl+C stops it)\n', ...
    I.type, cfg.fc / 1e6, cfg.gain, cfg.duration_s);
t0 = tic;
n_under = 0;
while toc(t0) < cfg.duration_s
    n_under = n_under + step(tx, z);
end
fprintf('Interferer OFF after %.1f s (%d underruns)\n', toc(t0), n_under);
end

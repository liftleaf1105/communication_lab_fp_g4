%% run_00_sim_selftest: check the receiver and the metrics in software (category SIM)
% Run this before any hardware work. It must pass before results of any category are trusted.
% 1) noiseless loopback  2) AWGN BER vs theory  3) CFO range  4) interference module smoke test
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
out_dir = fullfile(root, 'results');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
modes = {'practical', 'genie_timing'};
pass = true;

%% 1) Noiseless loopback: no errors, correct timing
% EVM floor is about 0.2%, not 0: STS/LTS are normalized over 160 samples incl. CP while the
% data is normalized over the whole payload (Lab 5 frame), so the LTS-based channel estimate
% carries a small constant gain error. Harmless for detection.
P4 = ofdm_config('M', 4);
g1 = eval_make_grid({}, [], [], Inf);
r1 = eval_run_sim(P4, g1, 5, modes, 1);
A = r1(1).A;
ok = A.sync_rate == 1 && A.n_err == 0 && A.evm_rms < 0.005 && A.sync_correct_rate == 1;
fprintf('1) Loopback: sync %.2f, bit errors %d, EVM %.2e -> %s\n', A.sync_rate, A.n_err, A.evm_rms, pf(ok));
pass = pass && ok;

%% 2) AWGN: BER vs theory (uncoded M-QAM on each subcarrier)
% Time-domain SNR -> per-subcarrier Es/N0 = SNR + 10log10(64/52) (52 of 64 bins carry signal).
% The LS channel estimate (average of 2 LTS) adds noise: about 10log10(1.5) = 1.8 dB loss for
% 4-QAM; more for 16-QAM at high SNR (the estimate error scales with the outer points and is
% fixed over the frame). Pass: simulated BER between ideal-CSI theory and theory 3 dB worse.
snrs = 0:2:24;
figure('Name', 'Selftest: BER vs SNR (AWGN)');
for M = [4 16]
    P = ofdm_config('M', M);
    grid = struct('label', {}, 'intf', {}, 'snr_db', {}, 'ch', {});
    for s = 1:numel(snrs)
        grid(s).label = sprintf('awgn_%gdB', snrs(s));
        grid(s).intf = struct('type', 'none', 'sir_db', Inf);
        grid(s).snr_db = snrs(s);
        grid(s).ch = struct('snr_db', snrs(s), 'cfo_hz', 1e3);
    end
    rs = eval_run_sim(P, grid, 30, {'genie_timing'}, 10 + M);
    ber = arrayfun(@(x) x.A.ber, rs);
    es_n0 = snrs + 10 * log10(64 / 52);
    th = berawgn(es_n0 - 10 * log10(log2(M)), 'qam', M);
    th_ce = berawgn(es_n0 - 10 * log10(1.5) - 10 * log10(log2(M)), 'qam', M);
    semilogy(snrs, max(ber, 1e-7), 'o-', 'LineWidth', 1.3, 'DisplayName', sprintf('%d-QAM simulated', M)); hold on;
    semilogy(snrs, th, '--', 'DisplayName', sprintf('%d-QAM theory (ideal CSI)', M));
    semilogy(snrs, th_ce, ':', 'LineWidth', 1.3, 'DisplayName', sprintf('%d-QAM theory (+1.8 dB LS estimate)', M));
    th_3db = berawgn(es_n0 - 3 - 10 * log10(log2(M)), 'qam', M);
    use = ber > 1e-4 & ber < 0.2;                  % Compare where the estimate has enough errors
    ok = all(ber(use) >= th(use) & ber(use) <= th_3db(use));
    fprintf('2) AWGN %2d-QAM: %d of %d points inside [ideal, ideal - 3 dB] -> %s\n', M, ...
        sum(ber(use) >= th(use) & ber(use) <= th_3db(use)), sum(use), pf(ok));
    pass = pass && ok;
end
hold off; grid on; ylim([1e-6 1]);
xlabel('Time-domain SNR (dB)'); ylabel('BER'); legend('Location', 'southwest');

%% 3) CFO: estimate within +-31.25 kHz (STS lag 16 at fs = 1 MHz), no bit errors at 30 dB SNR
cfos = [-30e3 -10e3 -2e3 0 2e3 10e3 30e3];
grid = struct('label', {}, 'intf', {}, 'snr_db', {}, 'ch', {});
for c = 1:numel(cfos)
    grid(c).label = sprintf('cfo_%g', cfos(c));
    grid(c).intf = struct('type', 'none', 'sir_db', Inf);
    grid(c).snr_db = 30;
    grid(c).ch = struct('snr_db', 30, 'cfo_hz', cfos(c));
end
r3 = eval_run_sim(P4, grid, 5, {'practical'}, 3);
for c = 1:numel(cfos)
    A = r3(c).A;
    ok = abs(A.cfo_mean - cfos(c)) < 100 && A.n_err == 0 && A.sync_rate == 1;
    fprintf('3) CFO %+7.0f Hz: estimated %+9.1f Hz, bit errors %d -> %s\n', cfos(c), A.cfo_mean, A.n_err, pf(ok));
    pass = pass && ok;
end

%% 3b) Trigger-limited sensitivity (expected): the Lab 5 gate (4 x noise peak) needs about 13 dB
% SNR; below that 'practical' loses frames that 'full_search' still finds. Reported, not a failure.
grid = struct('label', {}, 'intf', {}, 'snr_db', {}, 'ch', {});
for s = 1:4
    grid(s).label = sprintf('snr_%d', 8 + 2 * s);
    grid(s).intf = struct('type', 'none', 'sir_db', Inf);
    grid(s).snr_db = 8 + 2 * s;
    grid(s).ch = struct('snr_db', 8 + 2 * s);
end
r3b = eval_run_sim(P4, grid, 20, {'practical', 'full_search'}, 5);
disp(eval_results_table(r3b));

%% 4) Interference module smoke test (no pass/fail on the numbers: they are what we want to study)
bi.tone.f_off = 3 * 15625 + 2e3;                   % Between subcarriers +3 and +4
bi.narrowband.f_off = -100e3; bi.narrowband.bw = 60e3;
bi.ofdm.f_off = 15625 * 10;                        % Same numerology, shifted 10 subcarriers
bi.pulsed.duty = 0.1; bi.pulsed.period = 1000;
g4 = eval_make_grid({'tone', 'narrowband', 'ofdm', 'pulsed', 'awgn'}, [0 20], bi, 30);
r4 = eval_run_sim(P4, g4, 5, {'practical', 'full_search', 'genie_timing'}, 4);
T4 = eval_results_table(r4);
disp(T4(:, {'label', 'rx_mode', 'trigger_fail', 'sync_rate', 'ber', 'fer', 'evm_pct'}));

fprintf('\nSelftest overall: %s\n', pf(pass));
save(fullfile(out_dir, 'sim_selftest.mat'), 'r1', 'r3', 'r3b', 'r4', 'T4', 'pass');

function s = pf(ok)
if ok, s = 'PASS'; else, s = 'FAIL'; end
end

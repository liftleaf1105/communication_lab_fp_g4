%% run_00_sim_selftest: check the receiver and the metrics in software (category SIM)
% Run this before any hardware work. It must pass before results of any category are trusted.
% 1) noiseless loopback  2) AWGN BER vs theory  3) CFO range  4) interference module smoke test
% 5) Sweep / AJ / Random generator checks and SIM + REC (emulated captures) smoke test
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

%% 5) Sweep / AJ / Random (bjpbj_scenarios(P, true)): each property is read in the receiver FFT grid,
% i.e. 64-sample windows after the CP of every 80-sample symbol slot aligned to the frame start.
S5 = bjpbj_scenarios(P4, true);
N5 = 80000; st5 = 12101; Pr5 = 0.05;
w0 = mod(st5 + P4.N_cp - 1, P4.N_sym) + 1;
win = w0 + (0:P4.N_fft - 1)' + (0:floor((N5 - w0 - P4.N_fft + 1) / P4.N_sym) - 1) * P4.N_sym;
j1 = (st5 + 320 + P4.N_cp - w0) / P4.N_sym + 1;   % Window of the first data symbol of the frame
Z5 = cell(1, 3);
for s = 1:3
    I = S5(s).intf; I.sir_db = 10;
    [Z5{s}, info, on] = intf_generate(N5, P4, I, Pr5, RandStream('mt19937ar', 'Seed', 50 + s), st5);
    za = intf_generate(N5, P4, I, Pr5, RandStream('mt19937ar', 'Seed', 50 + s), st5);
    zb = intf_generate(N5, P4, I, Pr5, RandStream('mt19937ar', 'Seed', 60 + s), st5);
    sir = 10 * log10(Pr5 / mean(abs(Z5{s}(on)).^2));
    ok = abs(sir - 10) < 1e-9 && info.on_fraction == 1 && isequal(Z5{s}, za) && ~isequal(Z5{s}, zb);
    fprintf('5a) %-6s in-burst SIR %.6f dB (set 10), on fraction %.2f, same seed -> same output, new seed -> new output -> %s\n', ...
        S5(s).name, sir, info.on_fraction, pf(ok));
    pass = pass && ok;
end

% Sweep: centre moves sweep_bw * N_sym / period = 65 kHz per symbol slot (steps across the sawtooth
% wrap are excluded); every active tone is reached (edge tones +-26 are expected at about half power)
Xs = abs(fftshift(fft(Z5{1}(win)), 1)).^2;
cen = ((-32:31) * P4.fs / P4.N_fft) * Xs ./ sum(Xs, 1);
st_exp = S5(1).intf.sweep_bw * P4.N_sym / S5(1).intf.period;
dc = diff(cen);
step = median(dc(abs(dc) < 3 * st_exp));
cover = mean(Xs(P4.active_subc, :), 2);
ok = abs(step - st_exp) < 5e3 && min(cover) > 0.25 * median(cover);
fprintf('5b) Sweep: centre step %.1f kHz per symbol (expected %.1f), weakest active tone at %.2f of median -> %s\n', ...
    step / 1e3, st_exp / 1e3, min(cover) / median(cover), pf(ok));
fprintf('    example: first data symbol, centre %+.1f kHz, active tones within +-50 kHz: %s\n', cen(j1) / 1e3, ...
    mat2str(intersect(find(abs((-32:31) * P4.fs / P4.N_fft - cen(j1)) <= S5(1).intf.bw / 2) - 33, P4.active_subc - 33)));
pass = pass && ok;

% AJ (Kaplan): ||d||^2 = N rho; d = 1 everywhere is BJ (Sec. 4.3.1); AJ2 puts 2x power on -13..-1
d = S5(2).intf.mask;
Pk = mean(abs(fftshift(fft(Z5{2}(win)), 1)).^2, 2);
pw = [mean(Pk((-26:-14) + 33)), mean(Pk((-13:-1) + 33)), mean(Pk((1:26) + 33))];
za = intf_generate(N5, P4, struct('type', 'arbitrary', 'sir_db', 10), Pr5, RandStream('mt19937ar', 'Seed', 7), st5);
zb = intf_generate(N5, P4, struct('type', 'awgn', 'sir_db', 10), Pr5, RandStream('mt19937ar', 'Seed', 7), st5);
ok = abs(sum(d.^2) - 52 * 0.5) < 1e-12 && max(abs(za - zb)) < 1e-12 * max(abs(zb)) && ...
    abs(pw(2) / pw(1) - 2) < 0.15 && pw(3) < 0.02 * pw(2);
fprintf('5c) AJ: ||d||^2 = %.4f (N rho = 26), d = 1 vs BJ max diff %.1e, power ratio -13..-1 / -26..-14 = %.3f (2), unjammed 1..26 at %.1f dB -> %s\n', ...
    sum(d.^2), max(abs(za - zb)), pw(2) / pw(1), 10 * log10(pw(3) / pw(2)), pf(ok));
pass = pass && ok;

% Random (Yun et al.): only active tones, exact per-symbol subsets, hit fraction = duty, new subset each symbol
Xr = abs(fftshift(fft(Z5{3}(win)), 1)).^2;
hit = Xr > 1e-9 * max(Xr(:));
inact = true(P4.N_fft, 1); inact(P4.active_subc) = false;
frac = mean(mean(hit(P4.active_subc, :)));
chg = mean(any(diff(hit, 1, 2), 1));
ok = ~any(any(hit(inact, :))) && abs(frac - S5(3).intf.duty) < 0.02 && chg > 0.9;
fprintf('5d) Random: %d symbols, hits outside active tones %d, hit fraction %.3f (duty %.2f), subset changes in %.0f%% of symbols -> %s\n', ...
    size(hit, 2), sum(sum(hit(inact, :))), frac, S5(3).intf.duty, 100 * chg, pf(ok));
fprintf('    example: first data symbol, jammed tones %s\n', mat2str(find(hit(:, j1))' - 33));
pass = pass && ok;

% SIM and REC chains with the new scenarios. REC uses emulated clean captures (SIM frames at 25 dB
% SNR treated as recorded IQ). Pass: measured in-burst SIR within 0.5 dB of the set SIR (no pass/fail
% on BER). The jammer is scaled over the whole record but measured over the frame window only, so a
% few frames give a small random offset (committed BJ/PBJ results: up to 0.04 dB at 100-200 frames).
g5 = bjpbj_grid(S5, [0 20], 30, struct('cfo_hz', 1e3));
T5 = eval_results_table(bjpbj_relabel(eval_run_sim(P4, g5, 5, {'practical', 'genie_timing'}, 5)));
refs5 = struct('rx', {}, 'ref_start', {}, 'g', {}, 'tx_bits', {}, 'seed', {}, 'source', {});
for i = 1:3
    T = make_tx_frame(P4, 500 + i);
    [y, info] = ch_apply(T.frame, P4, struct('snr_db', 25, 'cfo_hz', 2e3), 900 + i);
    refs5(i) = struct('rx', y, 'ref_start', info.true_start, 'g', [], 'tx_bits', T.bits, 'seed', 500 + i, 'source', "emulated");
end
T5r = eval_results_table(bjpbj_relabel(eval_run_rec(refs5, P4, bjpbj_grid(S5, [0 20], Inf), {'practical', 'genie_timing'}, 2300)));
cols = {'category', 'label', 'rx_mode', 'sync_rate', 'ber', 'fer', 'measured_in_burst_sir_db', 'jammer_on_fraction'};
disp([T5(:, cols); T5r(:, cols)]);
jm = [T5; T5r];
jm = jm(isfinite(jm.sir_db), :);
ok = all(abs(jm.measured_in_burst_sir_db - jm.sir_db) < 0.5);
fprintf('5e) SIM + REC: %d jammed rows, max |measured - set| in-burst SIR %.3f dB -> %s\n', ...
    height(jm), max(abs(jm.measured_in_burst_sir_db - jm.sir_db)), pf(ok));
pass = pass && ok;

fprintf('\nSelftest overall: %s\n', pf(pass));
save(fullfile(out_dir, 'sim_selftest.mat'), 'r1', 'r3', 'r3b', 'r4', 'T4', 'T5', 'T5r', 'pass');

function s = pf(ok)
if ok, s = 'PASS'; else, s = 'FAIL'; end
end

close all; clc;

fs = 10e6;
dt = 0.1;
fc = 905e6;
sdr = findsdru;
platform = sdr(1).Platform;
address = sdr(1).IPAddress;
masterClk = 100e6;
interp = masterClk / fs;
decim = masterClk / fs;
txGain = 20;
rxGain = 20;
amp = 2;
Ncap = 30000;

tx = comm.SDRuTransmitter('Platform', platform, 'IPAddress', address, 'CenterFrequency', fc, 'Gain', txGain, 'InterpolationFactor', interp);
rx = comm.SDRuReceiver('Platform', platform, 'IPAddress', address, 'CenterFrequency', fc, 'Gain', rxGain, 'DecimationFactor', decim, 'SamplesPerFrame', Ncap, 'OutputDataType', 'double');

%% (1)
F5 = make_frame(5, 4, 1, amp);
sig5 = [zeros(100,1); F5.core; zeros(100,1)];
t5 = (0:numel(sig5)-1) * dt;
idx_sts = 101:260;
idx_lts = 261:420;
idx_data = 421:(numel(sig5)-100);

figure; hold on;
stem(t5(idx_sts), real(sig5(idx_sts)), 'LineWidth', 1);
stem(t5(idx_lts), real(sig5(idx_lts)), 'LineWidth', 1);
stem(t5(idx_data), real(sig5(idx_data)), 'LineWidth', 1);
hold off; grid on;
legend('STS', 'LTS', 'Data');
xlabel('Time (\mus)'); ylabel('Real Part');
title('Transmitted frame (real part)');

%% (2)
[r, s, mfo] = grab(tx, rx, sig5, F5, fs, Ncap);
seg = (s-100):(s+F5.Ncore+99);
tseg = (0:numel(seg)-1) * dt;
idx_zero = [1:100 (numel(seg)-99):numel(seg)];
fprintf('max |r| = %.3f\n', max(abs(r)));

figure; hold on;
stem(tseg(idx_sts), real(r(seg(idx_sts))), 'LineWidth', 1);
stem(tseg(idx_lts), real(r(seg(idx_lts))), 'LineWidth', 1);
stem(tseg(idx_data), real(r(seg(idx_data))), 'LineWidth', 1);
stem(tseg(idx_zero), real(r(seg(idx_zero))), 'LineWidth', 1);
hold off; grid on;
legend('STS', 'LTS', 'Data', 'Padded zeros');
xlabel('Time (\mus)'); ylabel('Real Part');
title('Received frame (real part)');

%% (3)
fprintf('master clock = %.1f MHz, interpolation = %d, decimation = %d, sample rate = %.1f MHz\n', masterClk/1e6, interp, decim, masterClk/interp/1e6);

%% (4)
tm = (0:numel(mfo)-1) * dt;
figure; hold on;
plot(tm, mfo, 'LineWidth', 1);
xline(tm(s+255), '--r');
hold off; grid on;
xlabel('Time (\mus)'); ylabel('Amplitude');
title('LTS matched filter output');
fprintf('first long training symbol starts at index %d (matched filter peak at index %d)\n', s+192, s+255);

%% (5)
[H1, H2] = chan_est(r, s, F5);
plot_chan({H1}, {'LTS 1'}, F5, 'Channel from first LTS');

%% (6)
plot_chan({H1, H2}, {'LTS 1', 'LTS 2'}, F5, 'Channel from both LTS');

%% (7)
scs = fs / 64;
fprintf('subcarrier spacing = %.2f kHz\n', scs/1e3);
fprintf('subcarrier -26: %.4f MHz, subcarrier 0: %.4f MHz, subcarrier 26: %.4f MHz\n', (fc-26*scs)/1e6, fc/1e6, (fc+26*scs)/1e6);

%% (8)
Z = get_sym(r, s, F5);
Zraw = Z(F5.isData, :);
figure;
plot(real(Zraw(:)), imag(Zraw(:)), '.', 'MarkerSize', 12);
grid on; axis equal; xline(0); yline(0);
xlabel('In-Phase'); ylabel('Quadrature');
title('Received constellation before equalization');

%% (9)
Ztx = qammod(F5.data_bits, 4, 'gray', InputType='bit', UnitAveragePower=true);
Zeq1 = Zraw ./ H1(F5.isData);
Zeq2 = Zraw ./ H2(F5.isData);
figure; hold on;
plot(real(Zeq1(:)), imag(Zeq1(:)), '.', 'MarkerSize', 12);
plot(real(Zeq2(:)), imag(Zeq2(:)), '.', 'MarkerSize', 12);
plot(real(Ztx(:)), imag(Ztx(:)), 'k+', 'MarkerSize', 10, 'LineWidth', 1.5);
hold off; grid on; axis equal; xline(0); yline(0);
legend('Equalized with LTS 1', 'Equalized with LTS 2', 'Transmitted');
xlabel('In-Phase'); ylabel('Quadrature');
title('Equalized constellation');

%% (10)
fprintf('SNR = %.2f dB\n', snr_frame(r, s, F5));

release(tx);
release(rx);

function F = make_frame(Nsym, M, dg, amp)
FFT_SIZE = 64;
CP_SIZE = 16;
k = log2(M);

data_bits = randi([0 1], 48*k, Nsym);
pilot_bits = randi([0 1], 4, Nsym);

data_symbols = qammod(data_bits, M, 'gray', InputType='bit', UnitAveragePower=true);
pilot_symbols = 2 * pilot_bits - 1;

Z_TX = zeros(64, Nsym);
f_index = (-FFT_SIZE/2):(FFT_SIZE/2-1);
Z_TX(f_index >= -26 & f_index <= -22, :) = data_symbols(1:5, :);
Z_TX(f_index >= -20 & f_index <= -8, :) = data_symbols(6:18, :);
Z_TX(f_index >= -6 & f_index <= -1, :) = data_symbols(19:24, :);
Z_TX(f_index >= 1 & f_index <= 6, :) = data_symbols(25:30, :);
Z_TX(f_index >= 8 & f_index <= 20, :) = data_symbols(31:43, :);
Z_TX(f_index >= 22 & f_index <= 26, :) = data_symbols(44:48, :);
Z_TX(f_index == -21, :) = pilot_symbols(1, :);
Z_TX(f_index == -7, :) = pilot_symbols(2, :);
Z_TX(f_index == 7, :) = pilot_symbols(3, :);
Z_TX(f_index == 21, :) = pilot_symbols(4, :);

Sig_a = ifft(ifftshift(Z_TX,1));

Sig_b = zeros(FFT_SIZE+CP_SIZE, Nsym);
Sig_b(1:CP_SIZE, :) = Sig_a(FFT_SIZE-CP_SIZE+1:FFT_SIZE, :);
Sig_b(CP_SIZE+1:FFT_SIZE+CP_SIZE, :) = Sig_a(:, :);

STS = zeros(64, 1);
STS(f_index >= -26 & f_index <= 26) = sqrt(13/6) * [0 0 1+1j 0 0 0 -1-1j 0 0 0 1+1j 0 0 0 -1-1j 0 0 0 -1-1j 0 0 0 1+1j 0 0 0 0 0 0 0 -1-1j 0 0 0 -1-1j 0 0 0 1+1j 0 0 0 1+1j 0 0 0 1+1j 0 0 0 1+1j 0 0];
STS_time = ifft(ifftshift(STS));
STS_time = repmat(STS_time, 3, 1);
STS_time = STS_time(1:160);

LTS = zeros(64, 1);
LTS(f_index >= -26 & f_index <= 26) = [1 1 -1 -1 1 1 -1 1 -1 1 1 1 1 1 1 -1 -1 1 1 -1 1 -1 1 1 1 1 0 1 -1 -1 1 1 -1 1 -1 1 -1 -1 -1 -1 -1 1 1 -1 -1 1 -1 1 -1 1 1 1 1];
LTS_time = ifft(ifftshift(LTS));
LTS_time = repmat(LTS_time, 3, 1);
LTS_time = LTS_time(33:192);

F.core = amp * [STS_time; LTS_time; dg * Sig_b(:)];
F.Ncore = numel(F.core);
F.Nsym = Nsym;
F.M = M;
F.dg = dg;
F.data_bits = data_bits;
F.pilot_sym = pilot_symbols;
F.LTS = LTS;
F.LTS_time = LTS_time;
F.f_index = f_index;
F.isData = (f_index >= -26 & f_index <= 26) & (f_index ~= 0) & ~ismember(f_index, [-21 -7 7 21]);
F.isPilot = ismember(f_index, [-21 -7 7 21]);
end

function [s, f1, mfo] = sync_frame(r, fs, h_sym)
W = 96;
L = numel(r);
a = conj(r(1:L-16)) .* r(17:L);
P = movsum(a, [0 W-1]);
E = movsum(abs(r(17:L)).^2, [0 W-1]);
M = abs(P) ./ (E + eps);
Mm = max(M);
s = NaN;
f1 = 0;
mfo = zeros(L, 1);
if Mm < 0.5
    return;
end
idx = find(M > 0.8*Mm);
d = find(diff(idx) > W, 1);
if ~isempty(d)
    idx = idx(1:d);
end
np = round(median(idx));
f1 = angle(P(np)) * fs / (2*pi*16);
r2 = r .* exp(-1j*2*pi*f1*(0:L-1).'/fs);
mfo = abs(filter(conj(flipud(h_sym(:))), 1, r2));
c = np - 24 + 255;
lo = max(c-45, 1);
hi = min(c+45, L-64);
T = mfo(lo:hi) + mfo(lo+64:hi+64);
[pk, im] = max(T);
if pk < 4*median(mfo)
    return;
end
s = lo + im - 1 - 255;
end

function [r, s, mfo] = grab(tx, rx, sig, F, fs, Ncap)
txbuf = repmat(sig, ceil(Ncap/numel(sig)) + 1, 1);
for t = 1:50
    tx(txbuf);
    r = rx();
    r = r(:);
    [s, ~, mfo] = sync_frame(r, fs, F.LTS_time(33:96));
    if ~isnan(s) && s >= 101 && s + F.Ncore + 99 <= numel(r)
        return;
    end
end
error('no complete frame captured');
end

function [H1, H2] = chan_est(r, s, F)
H1 = fftshift(fft(r(s+192:s+255))) .* F.LTS;
H2 = fftshift(fft(r(s+256:s+319))) .* F.LTS;
end

function Z = get_sym(r, s, F)
X = reshape(r(s+320:s+319+80*F.Nsym), 80, F.Nsym);
Z = fftshift(fft(X(17:end, :)), 1);
end

function snr = snr_frame(r, s, F)
sg = r(s+320:s+319+80*F.Nsym);
nz = [r(s-90:s-10); r(s+F.Ncore+10:s+F.Ncore+90)];
Pn = mean(abs(nz - mean(nz)).^2);
Ps = mean(abs(sg).^2);
snr = 10*log10((Ps - Pn) / Pn);
end

function plot_chan(Hs, names, F, ttl)
m = F.f_index >= -26 & F.f_index <= 26;
sc = F.f_index(m);
figure;
subplot(2, 1, 1); hold on;
for i = 1:numel(Hs)
    h = Hs{i}(m);
    h(sc == 0) = NaN;
    plot(sc, abs(h), '-o', 'LineWidth', 1);
end
hold off; grid on;
legend(names);
xlabel('Subcarrier index'); ylabel('Magnitude');
title([ttl ' (magnitude)']);
subplot(2, 1, 2); hold on;
for i = 1:numel(Hs)
    h = Hs{i}(m);
    h(sc == 0) = NaN;
    plot(sc, angle(h), '-o', 'LineWidth', 1);
end
hold off; grid on;
legend(names);
xlabel('Subcarrier index'); ylabel('Phase (rad)');
title([ttl ' (phase)']);
end

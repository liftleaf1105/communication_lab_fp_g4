function P = ofdm_config(varargin)
% OFDM_CONFIG: Lab 5 frame parameters in one struct. The frame structure, STS/LTS,
% subcarrier map and pilots are copied unchanged from the Lab 5 setup block.
%   P = ofdm_config('fs', 1e6, 'M', 16)
ip = inputParser;
addParameter(ip, 'fc', 905e6);                % Carrier frequency (Group 4)
addParameter(ip, 'fs', 1e6);                  % OFDM sample rate (1 MHz: the rate verified stable in Lab 5)
addParameter(ip, 'M', 4);                     % QAM order (4 or 16)
addParameter(ip, 'num_ofdm_sym', 100);        % OFDM data symbols per frame
parse(ip, varargin{:});
o = ip.Results;

P.fc = o.fc;
P.fs = o.fs;
P.Ts = 1 / o.fs;
P.M = o.M;
P.N_fft = 64;
P.N_cp = 16;
P.N_sym = P.N_fft + P.N_cp;
P.num_ofdm_sym = o.num_ofdm_sym;

% Subcarrier indices assignment (802.11a/g)
P.data_idx = [-26:-22, -20:-8, -6:-1, 1:6, 8:20, 22:26] + P.N_fft/2 + 1;   % 48 data tones
P.pilot_idx = [-21, -7, 7, 21] + P.N_fft/2 + 1;                            % 4 pilot tones
P.pilot_seq = [1, 1, 1, -1];                                               % BPSK pilot sequence
P.active_subc = [-26:-1, 1:26] + 33;
P.data_subc = P.data_idx - 33;                                             % Subcarrier numbers of the data tones

% 1. Short Training Sequence (STS) Generation
S = zeros(64, 1);
S([-24 -20 -16 -12 -8 -4 4 8 12 16 20 24] + 33) = ...
    sqrt(13/6) * [1+1i, -1-1i, 1+1i, -1-1i, -1-1i, 1+1i, -1-1i, -1-1i, 1+1i, 1+1i, 1+1i, 1+1i];
sts_t = ifft(ifftshift(S));
sts_t = sts_t(1:16);
STS_time = repmat(sts_t, 10, 1);              % 160 samples

% 2. Long Training Sequence (LTS) Generation
L = zeros(64, 1);
L([-26:-1 1:26] + 33) = [1, 1, -1, -1, 1, 1, -1, 1, -1, 1, 1, 1, 1, 1, 1, -1, -1, 1, 1, -1, 1, -1, 1, 1, 1, 1, ...
                         1, -1, -1, 1, 1, -1, 1, -1, 1, -1, -1, -1, -1, -1, 1, 1, -1, -1, 1, -1, 1, -1, 1, 1, 1, 1];
lts_t = ifft(ifftshift(L));
LTS_time = [lts_t(end-31:end); lts_t; lts_t]; % CP(32) + LTS(64) + LTS(64) = 160 samples

% Power normalization of the preamble parts (as in Lab 5)
P.STS_time = STS_time / sqrt(mean(abs(STS_time).^2));
P.LTS_time = LTS_time / sqrt(mean(abs(LTS_time).^2));
P.L = L;

% Frame layout: 100 zeros + STS(160) + LTS(160) + data + 100 zeros
P.n_pad = 100;
P.n_pre = 320;
P.frame_len = P.n_pre + P.num_ofdm_sym * P.N_sym;   % STS + LTS + data
P.buf_len = P.frame_len + 2 * P.n_pad;             % Length of one transmitted frame incl. zero padding
P.tx_peak = 0.7;
P.bits_per_frame = numel(P.data_idx) * P.num_ofdm_sym * log2(P.M);

% Receiver thresholds (same values as Lab 5 capture_frame_x)
P.sync.ratio_min = 8;                         % LTS two-peak score / median
P.sync.lts_sim_min = 0.9;                     % Similarity of the two LTS symbols
P.sync.quiet_max = 0.1;                       % Power of the zeros before the frame / STS power
P.sync.cp_factor = 0.5;                       % CP check threshold = factor * SNR/(1+SNR)
P.sync.tol = [-8, 2];                         % Timing error accepted as "correct" when the true start is known
P.gate_factor = 4;                            % Gate = 4 x noise peak (Lab 5 calibrate_gate)

P.version = 'lab5-ofdm-v1';
end

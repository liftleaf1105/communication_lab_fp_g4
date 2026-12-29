function IM = im_config(preset, varargin)
% IM_CONFIG: OFDM-IM subblock codebook and power-normalization config (Kaplan et al., ITNAC 2020).
% Presets matched to exact spectral efficiency (bits per data subcarrier) & equal transmit power:
%   'im_4_3_4qam' : n=4, k=3, 4-QAM -> p = 2 + 6 = 8 bits/subblock (2.0 bps/subc == Lab 5 4-QAM OFDM)
%   'im_4_2_8psk' : n=4, k=2, 8-PSK -> p = 2 + 6 = 8 bits/subblock (2.0 bps/subc == Lab 5 4-QAM OFDM, Table I)
%   'im_4_2_bpsk' : n=4, k=2, BPSK  -> p = 2 + 2 = 4 bits/subblock (1.0 bps/subc == Kaplan ITNAC 2020 BPSK)
% Power normalization (Kaplan Sec. II-A):
%   Active subcarriers are scaled by sqrt(n / k) so E{||x_beta||^2} = k * (n / k) = n, matching
%   classical OFDM's E{||x_beta||^2} = n (exact same average power per subcarrier and per bit).
if nargin < 1 || isempty(preset)
    preset = 'im_4_3_4qam';
end
% Optional: im_config(preset, 'Interleave', true) groups subcarriers b, b+g, b+2g, ... into one subblock
% (g = n_subc / n), so a contiguous narrowband jammer touches at most 1-2 tones per subblock.
interleave = false;
for vi = 1:2:numel(varargin)
    if strcmpi(varargin{vi}, 'Interleave'), interleave = logical(varargin{vi + 1}); end
end
switch lower(char(preset))
    case 'im_4_3_4qam'
        n = 4; k = 3; M = 4; mod_type = 'qam';
        idx_lut = [1 2 3; 1 2 4; 1 3 4; 2 3 4];           % All C(4,3)=4 active index patterns
    case 'im_4_2_8psk'
        n = 4; k = 2; M = 8; mod_type = 'psk';
        idx_lut = [1 2; 2 3; 3 4; 1 4];                   % Exact Table I of Kaplan ITNAC 2020
    case 'im_4_2_bpsk'
        n = 4; k = 2; M = 2; mod_type = 'psk';
        idx_lut = [1 2; 2 3; 3 4; 1 4];                   % Exact Table I of Kaplan ITNAC 2020
    otherwise
        error('im_config: unknown preset "%s".', preset);
end

p1 = floor(log2(size(idx_lut, 1)));
p2 = k * log2(M);
p = p1 + p2;
n_idx = 2^p1;
idx_lut = idx_lut(1:n_idx, :);

% Unit-average-power constellation alphabet S (length M), scaled by sqrt(n/k) for equal TX power
const_bits = double(de2bi_msb(0:M-1, log2(M)));
const_unit = zeros(M, 1);
if strcmp(mod_type, 'qam')
    for m_i = 1:M
        const_unit(m_i) = qammod(const_bits(m_i, :)', M, 'InputType', 'bit', 'UnitAveragePower', true);
    end
else
    for m_i = 1:M
        const_unit(m_i) = pskmod(const_bits(m_i, :)', M, 0, 'gray', 'InputType', 'bit');
    end
end
pwr_scale = sqrt(n / k);
const_scaled = const_unit * pwr_scale;

% Precompute all 2^p candidate subblock vectors X_cand (n x 2^p) and bit matrix B_cand (p x 2^p)
n_cand = 2^p;
X_cand = zeros(n, n_cand);
B_cand = false(p, n_cand);
bps = log2(M);
for c = 0:n_cand-1
    b_all = de2bi_msb(c, p);                              % 1 x p logical/double (MSB first)
    B_cand(:, c + 1) = logical(b_all(:));
    i1 = bi2de_msb(b_all(1:p1)) + 1;                      % 1..2^p1
    act = idx_lut(i1, :);
    x_sub = zeros(n, 1);
    for j = 1:k
        bj = b_all(p1 + (j-1)*bps + 1 : p1 + j*bps);
        sym_idx = bi2de_msb(bj) + 1;
        x_sub(act(j)) = const_scaled(sym_idx);
    end
    X_cand(:, c + 1) = x_sub;
end

IM = struct( ...
    'preset', string(preset), ...
    'n', n, 'k', k, 'M', M, 'mod_type', string(mod_type), ...
    'p1', p1, 'p2', p2, 'p', p, ...
    'bps_per_subc', p / n, ...
    'interleave', interleave, ...
    'pwr_scale', pwr_scale, ...
    'idx_lut', idx_lut, ...
    'const_unit', const_unit, ...
    'const_scaled', const_scaled, ...
    'X_cand', X_cand, ...
    'B_cand', B_cand);
end

function B = de2bi_msb(vals, width)
vals = vals(:);
B = false(numel(vals), width);
for w = 1:width
    B(:, w) = bitget(vals, width - w + 1) > 0;
end
end

function d = bi2de_msb(b)
b = double(b(:)');
w = numel(b);
d = sum(b .* (2 .^ (w - 1 : -1 : 0)));
end

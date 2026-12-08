function s1 = rx_first_copy(r, s, P, n_copies)
% RX_FIRST_COPY: Hardware captures contain n_copies identical frames spaced P.buf_len apart
% (Lab 5 sends the frame 3 times). Given any detected start s, return the start of the
% earliest copy that is fully inside r, so that the samples before it are frame-free
% (needed for noise estimates and for the offline trigger).
% A candidate is accepted only if it matches the frame at s (DC-removed correlation > 0.9).
% The LTS check alone is not enough: a receiver DC offset larger than the noise makes two
% noise-only segments look alike (lts_sim close to 1).
r = double(r(:));
s1 = s;
if isnan(s) || s + P.frame_len - 1 > numel(r)
    return;
end
b = r(s : s + P.frame_len - 1);
b = b - mean(b);
for k = n_copies - 1 : -1 : 1
    c = s - k * P.buf_len;
    if c >= 101
        a = r(c : c + P.frame_len - 1);
        a = a - mean(a);
        if abs(a' * b) / (norm(a) * norm(b)) > 0.9
            s1 = c;
            return;
        end
    end
end
end

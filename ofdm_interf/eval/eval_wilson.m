function [lo, hi] = eval_wilson(k, n, z)
% EVAL_WILSON: Wilson score interval for a proportion k/n (default 95%).
% For BER the bits inside one frame are not independent (one bad frame gives many errors),
% so treat the BER interval as optimistic; the FER interval is the more honest one.
if nargin < 3
    z = 1.96;
end
if n == 0
    lo = NaN; hi = NaN;
    return;
end
p = k / n;
den = 1 + z^2 / n;
c = (p + z^2 / (2 * n)) / den;
h = z * sqrt(p * (1 - p) / n + z^2 / (4 * n^2)) / den;
lo = max(0, c - h);
hi = min(1, c + h);
end

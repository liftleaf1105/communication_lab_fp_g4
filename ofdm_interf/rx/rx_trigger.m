function [g, gate] = rx_trigger(r, noise_range, P, gate)
% RX_TRIGGER: Offline version of the Lab 5 amplitude gate, for simulated and recorded-IQ evaluation.
% gate = P.gate_factor x peak of a frame-free segment (same rule as calibrate_gate), unless given.
% g = first sample above the gate ([] if none: the frame would be missed by the hardware trigger).
% Note: calibrate_gate measures the peak over ~5e5 samples, so the hardware gate is slightly
% higher (about 1.4 dB for Gaussian noise) than a gate measured on a shorter segment.
r = double(r(:));
if nargin < 4 || isempty(gate)
    gate = P.gate_factor * max(abs(r(noise_range)));
end
g = find(abs(r) > gate, 1);
if isempty(g)
    g = [];
end
end

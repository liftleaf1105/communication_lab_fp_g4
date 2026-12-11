function hw = acq_default_hw(hw)
% ACQ_DEFAULT_HW: Hardware settings verified in Lab 5 at fs = 1 MHz (TX gain 5, RX gain 10,
% 50,000-sample blocks). Retries are only for hardware errors, never for signal quality.
if nargin < 1 || isempty(hw)
    hw = struct();
end
is_dual = isfield(hw, 'topology') && strcmp(hw.topology, 'dual_tx_2901');
default_tx_gain = 5;
if is_dual
    default_tx_gain = 20;
end
d = struct('ip_2920', '192.168.10.2', 'tx_gain', default_tx_gain, 'rx_gain', 10, 'rx_l', 5e4, ...
    'topology', 'legacy', ...
    'n_copies', 3, 'max_hw_retry', 20, 'max_blocks', 100, 'max_empty', 100, ...
    'retry_no_trigger', false, 'gate_blocks', 10, 'flush_quiet', 2);
fn = fieldnames(d);
for i = 1:numel(fn)
    if ~isfield(hw, fn{i}) || isempty(hw.(fn{i}))
        hw.(fn{i}) = d.(fn{i});
    end
end
end

function acq_confirm_rf(cfg)
% ACQ_CONFIRM_RF: Approval guard in front of every TX-injected (jammed) RF session.
% The operator types YES at the prompt before an injected-interference session.
% Clean-link sessions (cfg.txinj empty) are not blocked.
%   cfg.condition.link        = 'cabled' expected (SMA + attenuator); anything else warns
%   cfg.condition.skip_prompt = true   skips only the typed confirmation (e.g. 2nd session in a run)
if ~isfield(cfg, 'txinj') || isempty(cfg.txinj)
    return;
end
c = cfg.condition;
if ~isfield(c, 'link') || ~strcmpi(c.link, 'cabled')
    warning('acq_confirm_rf:notCabled', ...
        'Session "%s": link is not "cabled". Use SMA cable + attenuator inside the approved setup.', cfg.label);
end
if isfield(c, 'skip_prompt') && isequal(c.skip_prompt, true)
    return;
end
fprintf('\n*** RF TRANSMISSION WITH INJECTED INTERFERENCE ***\n');
fprintf('  session   : %s\n  interferer: %s, SIR %g dB\n', ...
    cfg.label, string(cfg.txinj(1).type), cfg.txinj(1).sir_db);
try
    r = input('Type YES to start transmitting (anything else aborts): ', 's');
catch
    r = '';
end
if ~strcmp(strtrim(r), 'YES')
    error('acq_confirm_rf:aborted', 'Aborted by operator before transmitting.');
end
end

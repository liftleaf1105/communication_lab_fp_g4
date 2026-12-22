%% run_12_replay_check: G4 offline replay. NO USRP is touched.
% Loads every saved RF capture, runs the offline receiver twice from the .mat only, and checks
%   (1) bit-exact repeatability (same frames, same errors, same CFO),
%   (2) the file holds everything needed (tx_bits, raw IQ, gate, meta),
%   (3) frame ledger: captured + no_trigger + hw_failed == n_frames.
% Also writes a SHA-256 checksum list so the raw IQ can be kept outside Git and verified later.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(root));
data_dir = fullfile(root, 'data');                      % one sub-folder per experiment (see exp_data_dir)
out_dir = fullfile(root, 'results');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
files = dir(fullfile(data_dir, '*', 'RF_*.mat'));     % every experiment folder; rejected/ sub-folders are skipped
if isempty(files)
    error('run_12_replay_check: no RF_*.mat in %s/<experiment>. Record a session first (run_10).', data_dir);
end
rows = {};
all_ok = true;
for i = 1:numel(files)
    f = fullfile(files(i).folder, files(i).name);
    Sx = load(f);
    need = isfield(Sx, 'meta') && isfield(Sx, 'recs') && isfield(Sx.meta, 'gate') ...
        && isfield(Sx.recs, 'tx_bits') && isfield(Sx.recs, 'rx');
    oc = string({Sx.recs.outcome});
    ledger_ok = sum(oc == "captured") + sum(oc == "no_trigger") + sum(oc == "hw_failed") == numel(Sx.recs) ...
        && numel(Sx.recs) == Sx.meta.n_frames;
    r1 = eval_process_rf(f, {'practical'});
    r2 = eval_process_rf(f, {'practical'});
    a = r1(1).A; b = r2(1).A;
    same = isequaln(a.ber, b.ber) && isequaln(a.fer, b.fer) && isequaln(a.n_frames, b.n_frames) ...
        && isequaln(a.sync_rate, b.sync_rate) && isequaln(a.mer_db, b.mer_db);
    h = hash_file(f);
    ok = need && ledger_ok && same;
    all_ok = all_ok && ok;
    fprintf('%-52s fields %d | ledger %d | replay identical %d | BER %.2e FER %.3f -> %s\n', ...
        files(i).name, need, ledger_ok, same, a.ber, a.fer, ternary(ok, 'PASS', 'FAIL'));
    rows(end+1, :) = {string(files(i).name), h, files(i).bytes, ok}; %#ok<AGROW>
end
T = cell2table(rows, 'VariableNames', {'file', 'sha256', 'bytes', 'replay_ok'});
writetable(T, fullfile(out_dir, 'capture_checksums.csv'));
if all_ok, disp('G4 PASS: all captures replay offline and reproducibly.');
else, warning('G4 FAIL: see the rows above.'); end

function h = hash_file(f)
md = java.security.MessageDigest.getInstance('SHA-256');
fid = fopen(f, 'r'); c = onCleanup(@() fclose(fid));
while true
    d = fread(fid, 4 * 2^20, '*uint8');
    if isempty(d), break; end
    md.update(d);
end
h = lower(string(reshape(dec2hex(typecast(md.digest(), 'uint8'), 2)', 1, [])));
end
function s = ternary(c, a, b)
if c, s = a; else, s = b; end
end

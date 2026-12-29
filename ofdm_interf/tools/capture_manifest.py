#!/usr/bin/env python3
"""capture_manifest.py - sort raw RF captures (RF_*.mat) into one folder per experiment.

Standard library only. Run it on every machine that holds captures:

    python3 tools/capture_manifest.py              # dry run: print the mapping, change nothing
    python3 tools/capture_manifest.py --apply      # move files and write data/<experiment>/MANIFEST.csv

What it does
  1. Finds every RF_*.mat below data/ (also in the old folders rf_ext, rf_pulse, rf_16qam and in rejected/).
  2. Assigns each file to an experiment with the ordered RULES below (first match wins). A file that
     matches no rule is reported as 'unclassified' and is never moved or guessed.
  3. Computes SHA-256 and compares it with every results/**/capture_checksums*.csv record (by file name).
     A MISMATCH aborts the whole run before anything is moved. 'no_record' means no checksum was
     recorded earlier (for example the 2026-12-12 afternoon BJ/PBJ captures).
  4. With --apply: renames the file into data/<experiment>/ (rejected/ files go to
     data/<experiment>/rejected/), re-hashes it, and merges one row per file into
     data/<experiment>/MANIFEST.csv. The 'archive' column is kept if it is already filled.
Nothing is copied or deleted: a move is a rename inside the same folder tree. Raw .mat files stay out of
Git (.gitignore); the MANIFEST.csv files are small and are committed.
"""
import argparse
import csv
import datetime as dt
import hashlib
import os
import re
import sys

# --- classification ---------------------------------------------------------------------------------
# (experiment, description, predicate(parts, name, stamp)). parts = folder names below data/.
# Order matters. Rules are data about our own campaigns, so extend them when a new campaign is added.
EVENING_RERUN_START = dt.datetime(2026, 12, 12, 19, 0, 0)   # PBJ_narrow 20/25 dB rerun (19:41-19:45)


def _top(parts):
    return parts[0] if parts else ''


RULES = [
    ('sweep_aj_random_4qam', 'old folder rf_ext', lambda p, n, t: _top(p) == 'rf_ext'),
    ('pulse_4qam', 'old folder rf_pulse', lambda p, n, t: _top(p) == 'rf_pulse'),
    ('all_jammers_16qam', 'old folder rf_16qam', lambda p, n, t: _top(p) == 'rf_16qam'),
    ('clean', 'clean baseline captures (run_10)', lambda p, n, t: n.startswith('RF_clean_dual_')),
    ('ofdm_im_4qam', 'OFDM-IM vs Classical 4-QAM OTA (run_53)',
     lambda p, n, t: re.match(r'RF_(ofdm4qam|ofdmim43i)_', n) is not None),
    ('sweep_speed_4qam', 'Sweep-speed phase transition OTA (run_46)',
     lambda p, n, t: re.match(r'RF_(dualtx_Sweep_T\d+us_|ctrl_(pre|mid|post)_sweepspeed_)', n) is not None),
    ('pulse_duty_4qam', 'Pulse equal-average-power duty sweep OTA (run_47)',
     lambda p, n, t: re.match(r'RF_(dualtx_Pulse_d\d+_favg|ctrl_(pre|mid|post)_pulseduty_)', n) is not None),
    ('targeted_4qam', 'Targeted time/pilot/spoofing attacks OTA (run_43)',
     lambda p, n, t: re.match(
         r'RF_(dualtx_(BJ_all|STS_only|LTS_only|Preamble_all|Payload_only|'
         r'PBJ_data_only|PBJ_pilot_hit|Pilot_only|Spoof_STS|Spoof_LTS|Spoof_Preamble)_|'
         r'ctrl_(pre|mid|post)_targeted_)', n) is not None),
    ('all_jammers_16qam', '16-QAM dual-TX session', lambda p, n, t: '_16qam_' in n),
    ('pulse_4qam', 'Pulse dual-TX session', lambda p, n, t: n.startswith('RF_dualtx_Pulse_')),
    ('sweep_aj_random_4qam', 'Sweep/AJ/Random dual-TX session',
     lambda p, n, t: re.match(r'RF_dualtx_(Sweep|AJ|Random)_', n) is not None),
    ('pbj_narrow_rerun_4qam', 'evening rerun of PBJ_narrow 20/25 dB (+ its controls)',
     lambda p, n, t: t is not None and t >= EVENING_RERUN_START and
     re.match(r'RF_(dualtx_PBJ_narrow_|ctrl_)', n) is not None),
    ('bjpbj_4qam', 'BJ/PBJ dual-TX session (run_33) and its controls',
     lambda p, n, t: re.match(r'RF_(dualtx_(BJ|PBJ_narrow|PBJ_half)_|ctrl_)', n) is not None),
]

NAME_RE = re.compile(r'^RF_(?P<label>.+)_(?P<date>\d{8})_(?P<time>\d{6})\.mat$')
JAM_RE = re.compile(r'^dualtx_(?P<jammer>.+?)_sir(?P<sir>[+-]?\d+(?:\.\d+)?)_(?P<m>\d+)qam$')
PULSE_DUTY_RE = re.compile(r'^dualtx_(?P<jammer>Pulse_d\d+)_favg(?P<sir>[+-]?\d+(?:\.\d+)?)_(?P<m>\d+)qam$')
OFDM_IM_RE = re.compile(r'^(?P<scheme>ofdm4qam|ofdmim43i)_(?P<jammer>.+?)_(?:sir(?P<sir>[+-]?\d+(?:\.\d+)?)|(?P<clean>clean))$')
COLUMNS = ['file', 'experiment', 'batch', 'label', 'role', 'jammer', 'sir_db', 'M', 'captured_at',
           'bytes', 'sha256', 'sha_record', 'rejected', 'archive']
GAP = dt.timedelta(minutes=30)       # captures closer than this belong to the same batch


def sha256_of(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for chunk in iter(lambda: f.read(8 << 20), b''):
            h.update(chunk)
    return h.hexdigest()


def parse_name(name):
    m = NAME_RE.match(name)
    if not m:
        return None
    stamp = dt.datetime.strptime(m['date'] + m['time'], '%Y%m%d%H%M%S')
    label = m['label']
    info = {'label': label, 'stamp': stamp, 'role': '', 'jammer': '', 'sir_db': '', 'M': ''}
    j = JAM_RE.match(label)
    pd = PULSE_DUTY_RE.match(label)
    im = OFDM_IM_RE.match(label)
    if j:
        info.update(role='jam', jammer=j['jammer'], sir_db=j['sir'], M=j['m'])
    elif pd:
        info.update(role='jam', jammer=pd['jammer'], sir_db=pd['sir'], M=pd['m'])
    elif im:
        role = 'clean' if im['clean'] else 'jam'
        info.update(role=role, jammer='' if im['clean'] else im['jammer'], sir_db=im['sir'] or '', M='4')
    elif label.startswith('ctrl_'):
        info['role'] = 'ctrl'
        mm = re.search(r'_(\d+)qam$', label)
        info['M'] = mm[1] if mm else ''
    elif label.startswith('clean_dual_'):
        info['role'] = 'clean'
        mm = re.search(r'_(\d+)qam$', label)
        info['M'] = mm[1] if mm else ''
    return info


KNOWN = {exp for exp, _why, _pred in RULES}


def classify(parts, name, stamp):
    if parts and parts[0] in KNOWN:
        return parts[0]                  # already sorted: a second run must not reshuffle files
    for exp, _why, pred in RULES:
        if pred(parts, name, stamp):
            return exp
    return None


def load_records(results_dir):
    rec = {}
    for dp, _dn, fns in os.walk(results_dir):          # results/<experiment>/capture_checksums*.csv
        for fn in sorted(fns):
            if fn.startswith('capture_checksums') and fn.endswith('.csv'):
                with open(os.path.join(dp, fn), newline='', encoding='utf-8') as f:
                    for row in csv.DictReader(f):
                        if row.get('file') and row.get('sha256'):
                            rec.setdefault(os.path.basename(row['file'].replace('\\', '/')), set()).add(
                                row['sha256'].strip().lower())
    return rec


def read_manifest(path):
    if not os.path.isfile(path):
        return {}
    with open(path, newline='', encoding='utf-8') as f:
        return {r['file']: r for r in csv.DictReader(f)}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    ap.add_argument('--data-dir', default=os.path.join(root, 'data'))
    ap.add_argument('--results-dir', default=os.path.join(root, 'results'))
    ap.add_argument('--apply', action='store_true', help='move files and write manifests (default: dry run)')
    args = ap.parse_args()
    data_dir, results_dir = os.path.abspath(args.data_dir), os.path.abspath(args.results_dir)

    items = []
    for dp, dn, fn in os.walk(data_dir):
        for name in sorted(fn):
            if not (name.startswith('RF_') and name.endswith('.mat')):
                continue
            rel = os.path.relpath(dp, data_dir)
            parts = [] if rel == '.' else rel.split(os.sep)
            items.append((os.path.join(dp, name), parts, name))
    if not items:
        print('No RF_*.mat below', data_dir)
        return 0

    records = load_records(results_dir)
    rows, problems = [], 0
    for path, parts, name in items:
        info = parse_name(name)
        stamp = info['stamp'] if info else None
        exp = classify(parts, name, stamp) if info else None
        rejected = 'rejected' in parts
        digest = sha256_of(path)
        known = records.get(name)
        status = 'no_record' if not known else ('match' if digest in known else 'MISMATCH')
        rows.append(dict(path=path, parts=parts, name=name, info=info, exp=exp, rejected=rejected,
                         sha=digest, status=status, size=os.path.getsize(path)))
        if status == 'MISMATCH':
            problems += 1

    # --- report ------------------------------------------------------------------------------------
    by_exp = {}
    for r in rows:
        by_exp.setdefault(r['exp'] or 'UNCLASSIFIED', []).append(r)
    print(f'{len(rows)} captures, {sum(r["size"] for r in rows) / 1e6:.0f} MB under {data_dir}')
    for exp in sorted(by_exp):
        g = by_exp[exp]
        st = {s: sum(1 for r in g if r['status'] == s) for s in ('match', 'no_record', 'MISMATCH')}
        print(f'  {exp:24s} {len(g):3d} files {sum(r["size"] for r in g) / 1e6:6.0f} MB  '
              f'sha: {st["match"]} match, {st["no_record"]} no record, {st["MISMATCH"]} MISMATCH'
              f'{"  (incl. rejected/)" if any(r["rejected"] for r in g) else ""}')
    if 'UNCLASSIFIED' in by_exp:
        for r in by_exp['UNCLASSIFIED']:
            print('  UNCLASSIFIED:', os.path.relpath(r['path'], data_dir))
    if problems:
        print(f'ABORT: {problems} checksum MISMATCH (file differs from the recorded sha256). Nothing moved.')
        for r in rows:
            if r['status'] == 'MISMATCH':
                print('  MISMATCH', os.path.relpath(r['path'], data_dir))
        return 2
    if not args.apply:
        print('Dry run only. Re-run with --apply to move files and write MANIFEST.csv.')
        return 0

    # --- batches: captures of one experiment closer than GAP form one batch --------------------------
    batch_of = {}
    for exp, g in by_exp.items():
        if exp == 'UNCLASSIFIED':
            continue
        g = sorted((r for r in g if r['info']), key=lambda r: r['info']['stamp'])
        start = None
        prev = None
        for r in g:
            t = r['info']['stamp']
            if prev is None or t - prev > GAP:
                start = t
            batch_of[r['path']] = start.strftime('%Y%m%d_%H%M')
            prev = t

    # --- move + manifest -----------------------------------------------------------------------------
    moved = skipped = 0
    new_rows = {}
    for r in rows:
        if not r['exp'] or not r['info']:
            continue
        dest_dir = os.path.join(data_dir, r['exp'], 'rejected' if r['rejected'] else '')
        dest = os.path.join(dest_dir, r['name'])
        if os.path.abspath(r['path']) != os.path.abspath(dest):
            if os.path.exists(dest):
                print('  SKIP (destination exists):', os.path.relpath(dest, data_dir))
                skipped += 1
                continue
            os.makedirs(dest_dir, exist_ok=True)
            os.rename(r['path'], dest)
            if sha256_of(dest) != r['sha']:
                print('  ERROR: hash changed after move:', dest)
                return 3
            moved += 1
        i = r['info']
        new_rows.setdefault(r['exp'], []).append({
            'file': ('rejected/' if r['rejected'] else '') + r['name'], 'experiment': r['exp'],
            'batch': batch_of.get(r['path'], ''), 'label': i['label'], 'role': i['role'],
            'jammer': i['jammer'], 'sir_db': i['sir_db'], 'M': i['M'],
            'captured_at': i['stamp'].isoformat(sep=' '), 'bytes': r['size'], 'sha256': r['sha'],
            'sha_record': r['status'], 'rejected': int(r['rejected']), 'archive': ''})
    for exp, add in new_rows.items():
        mpath = os.path.join(data_dir, exp, 'MANIFEST.csv')
        merged = read_manifest(mpath)
        # Keep rows of captures held on other machines, but drop a row whose file is now sorted elsewhere.
        placed_elsewhere = {row['file'] for e2, rows2 in new_rows.items() if e2 != exp for row in rows2}
        merged = {k: v for k, v in merged.items() if k not in placed_elsewhere}
        for row in add:
            old = merged.get(row['file'], {})
            row['archive'] = old.get('archive', '')
            merged[row['file']] = row
        with open(mpath, 'w', newline='', encoding='utf-8') as f:
            w = csv.DictWriter(f, fieldnames=COLUMNS, lineterminator='\n')
            w.writeheader()
            for row in sorted(merged.values(), key=lambda x: (x['captured_at'], x['file'])):
                w.writerow({c: row.get(c, '') for c in COLUMNS})
        print(f'  wrote {os.path.relpath(mpath, data_dir)} ({len(merged)} rows)')
    print(f'Moved {moved} files, skipped {skipped}.')
    return 0


if __name__ == '__main__':
    sys.exit(main())

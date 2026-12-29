#!/usr/bin/env python3
"""results_md.py - refresh the generated tables and figure galleries in RESULTS.md.

Standard library only. Run from anywhere after new results are committed:

    python3 ofdm_interf/tools/results_md.py            # rewrite the generated blocks of RESULTS.md
    python3 ofdm_interf/tools/results_md.py --check    # exit 1 if RESULTS.md is out of date

RESULTS.md holds hand-written text plus blocks like

    <!-- BEGIN gen:sim4 -->
    ... generated, do not edit by hand ...
    <!-- END gen:sim4 -->

Only the text between BEGIN and END is replaced; everything else in RESULTS.md is left untouched.
Every number comes from ofdm_interf/results/<experiment>/*.csv; every figure from results/<experiment>/figures/.
"""
import argparse
import csv
import math
import os
import re
import statistics
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))   # repository root
RES = os.path.join(ROOT, 'ofdm_interf', 'results')
DATA = os.path.join(ROOT, 'ofdm_interf', 'data')
DOC = os.path.join(ROOT, 'RESULTS.md')
JAM7 = ['BJ', 'PBJ_narrow', 'PBJ_half', 'Sweep', 'AJ', 'Random', 'Pulse']


# ----------------------------------------------------------------------------------------------- helpers
def load(rel):
    p = os.path.join(RES, rel)
    if not os.path.exists(p):
        return []
    with open(p, newline='', encoding='utf-8') as f:
        return list(csv.DictReader(f))


def num(x):
    try:
        return float(x)
    except (TypeError, ValueError):
        return math.nan


def fmt_ber(x):
    v = num(x)
    if math.isnan(v):
        return '—'
    return '0' if v == 0 else f'{v:.1e}'


def fmt_rate(x):
    v = num(x)
    return '—' if math.isnan(v) else f'{v:.2f}'


def sir_key(r):
    s = r.get('sir_db', '')
    return None if s in ('Inf', 'inf', '') else num(s)


def sir_label(s):
    return f'{s:+g}'.replace('+0', '0')


def rec_date(r):
    m = re.search(r'_(\d{4})(\d{2})(\d{2})_\d{6}\.mat', r.get('source', ''))
    return f'{m.group(2)}/{m.group(3)}' if m else ''


def git_last(rel):
    import subprocess
    try:
        out = subprocess.run(['git', 'log', '-1', '--format=%an %ad', '--date=short', '--', os.path.join('ofdm_interf', 'results', rel)],
                             cwd=ROOT, capture_output=True, text=True, timeout=20).stdout.strip()
        return out
    except Exception:
        return ''


def table(header, rows):
    out = ['| ' + ' | '.join(header) + ' |', '|' + '|'.join('---' for _ in header) + '|']
    out += ['| ' + ' | '.join(str(c) for c in r) + ' |' for r in rows]
    return '\n'.join(out)


def link(rel, text=None):
    path = 'ofdm_interf/results/' + rel.replace('\\', '/')       # forward slashes, so links also work when run on Windows
    return f'[`{text or os.path.basename(rel)}`]({path})'


def pivot(rows, mode, value, names, fmt=fmt_ber, extra=None):
    """rows of one result table -> {name: {sir: formatted value}}, sorted SIR list."""
    R = [r for r in rows if r.get('rx_mode') == mode and sir_key(r) is not None]
    sirs = sorted({sir_key(r) for r in R})
    grid = {}
    for n in names:
        cells = {sir_key(r): fmt(r[value]) for r in R if r['intf_type'] == n}
        if cells:
            grid[n] = cells
    return grid, sirs


def grid_rows(grid, sirs, label=lambda n: f'`{n}`', lead=None):
    rows = []
    for n, cells in grid.items():
        rows.append([label(n)] + (lead(n) if lead else []) + [cells.get(s, '·') for s in sirs])
    return rows


# ------------------------------------------------------------------------------------------- blocks
def b_coverage():
    def have(rel, j):
        return any(r['intf_type'] == j for r in load(rel))

    def rf_cell(sources, j):
        parts = []
        for src in sources:
            rel, tag = src[0], src[1]
            day = src[2] if len(src) > 2 else None
            R = [r for r in load(rel) if r['intf_type'] == j and r.get('rx_mode') == 'practical' and (day is None or day in r.get('source', ''))]
            if not R:
                continue
            sirs = sorted({sir_key(r) for r in R})
            ok = all(r.get('valid_run') in ('1', 'true', 'True') for r in R)
            rng = ', '.join(sir_label(s) for s in sirs) if len(sirs) <= 2 else f'{sir_label(sirs[0])}…{sir_label(sirs[-1])}'
            parts.append(f'{"✅" if ok else "⚠️"} {rng} dB{tag}')
        return '<br>'.join(parts) if parts else '—'

    rf4 = [('bjpbj_4qam/rf_bjpbj.csv', ' (12/12 afternoon, see note)'), ('pbj_narrow_rerun_4qam/rf_pbj_narrow_rerun_20261212.csv', ' (12/12 evening re-run)'),
           ('sweep_aj_random_4qam/rf_sweep_aj_random.csv', ' (12/12 evening)'), ('pulse_4qam/rf_pulse.csv', ' (12/13)')]
    sim4 = ['bjpbj_4qam/sim_bjpbj.csv', 'sweep_aj_random_4qam/sim_sweep_aj_random.csv', 'pulse_4qam/sim_pulse.csv']
    rec4 = ['bjpbj_4qam/rec_bjpbj.csv', 'sweep_aj_random_4qam/rec_sweep_aj_random.csv', 'pulse_4qam/rec_pulse.csv']
    rf_im = load('ofdm_im/rf_ofdm_im_vs_lab5.csv')
    def im_rf_cell(j):
        R = [r for r in rf_im if r.get('intf_type') == j and r.get('scheme') == 'OFDM_IM_4_3_interl' and sir_key(r) is not None]
        if not R:
            return '—'
        sirs = sorted({sir_key(r) for r in R})
        rng = ', '.join(sir_label(s) for s in sirs) if len(sirs) <= 2 else f'{sir_label(sirs[0])}…{sir_label(sirs[-1])}'
        return f'✅ {rng} dB (12/22)'

    rows = []
    for j in JAM7:
        rows.append([f'`{j}`',
                     '✅' if any(have(p, j) for p in sim4) else '—',
                     '✅' if any(have(p, j) for p in rec4) else '—',
                     rf_cell(rf4, j),
                     '✅' if have('all_jammers_16qam/sim_16qam.csv', j) else '—',
                     '✅' if have('all_jammers_16qam/rec_16qam.csv', j) else '—',
                     rf_cell([('all_jammers_16qam/rf_16qam.csv', ' (12/13)'),
                              ('all_jammers_16qam/rf_16qam_all7.csv', ' (12/22, see note)', '20261222')], j),
                     '✅' if any(r['intf_type'] == j for r in load('ofdm_im/sim_ofdm_im_vs_lab5.csv')) else '—',
                     im_rf_cell(j)])
    return table(['Jammer', '4-QAM SIM', '4-QAM REC', '4-QAM RF', '16-QAM SIM', '16-QAM REC', '16-QAM RF', 'OFDM-IM SIM', 'OFDM-IM RF'], rows)


def b_sim4():
    srcs = [('bjpbj_4qam/sim_bjpbj.csv', ['BJ', 'PBJ_narrow', 'PBJ_half']),
            ('sweep_aj_random_4qam/sim_sweep_aj_random.csv', ['Sweep', 'AJ', 'Random']),
            ('pulse_4qam/sim_pulse.csv', ['Pulse'])]
    allsirs, parts = set(), []
    for rel, names in srcs:
        R = load(rel)
        g, s = pivot(R, 'genie_timing', 'ber', names)
        snr = num(R[0]['snr_db']) if R else math.nan
        parts.append((rel, g, snr, R[0].get('op_source', '') if R else ''))
        allsirs |= set(s)
    sirs = sorted(allsirs)
    rows = []
    for rel, g, snr, op in parts:
        for n, cells in g.items():
            rows.append([f'`{n}`', f'{snr:.1f} dB ({"default" if "default" in op else "measured baseline"})', link(rel)] + [cells.get(s, '·') for s in sirs])
    return table(['Jammer', 'SNR', 'Data'] + [f'{sir_label(s)} dB' for s in sirs], rows)


def b_sync4():
    srcs = [('bjpbj_4qam/sim_bjpbj.csv', ['BJ', 'PBJ_narrow', 'PBJ_half']),
            ('sweep_aj_random_4qam/sim_sweep_aj_random.csv', ['Sweep', 'AJ', 'Random']), ('pulse_4qam/sim_pulse.csv', ['Pulse'])]
    allsirs, grids = set(), []
    for rel, names in srcs:
        g, s = pivot(load(rel), 'practical', 'sync_rate', names, fmt=fmt_rate)
        grids.append(g); allsirs |= set(s)
    sirs = sorted(allsirs)
    rows = [r for g in grids for r in grid_rows(g, sirs)]
    return table(['Jammer'] + [f'{sir_label(s)} dB' for s in sirs], rows)


def b_rec4():
    srcs = [('bjpbj_4qam/rec_bjpbj.csv', ['BJ', 'PBJ_narrow', 'PBJ_half']),
            ('sweep_aj_random_4qam/rec_sweep_aj_random.csv', ['Sweep', 'AJ', 'Random']), ('pulse_4qam/rec_pulse.csv', ['Pulse'])]
    allsirs, parts = set(), []
    for rel, names in srcs:
        R = load(rel)
        g, s = pivot(R, 'genie_timing', 'ber', names)
        clean = [r for r in R if r['intf_type'] == 'none' and r['rx_mode'] == 'genie_timing']
        mer = f'{num(clean[0]["mer_db"]):.1f} dB' if clean else '—'
        parts.append((rel, g, R[0]['n_frames'] if R else '', mer)); allsirs |= set(s)
    sirs = sorted(allsirs)
    rows = []
    for rel, g, nf, mer in parts:
        for n, cells in g.items():
            rows.append([f'`{n}`', nf, mer, link(rel)] + [cells.get(s, '·') for s in sirs])
    return table(['Jammer', 'Frames', 'Clean MER', 'Data'] + [f'{sir_label(s)} dB' for s in sirs], rows)


RF4 = [('bjpbj_4qam/rf_bjpbj.csv', ['BJ', 'PBJ_narrow', 'PBJ_half'], '12/12 afternoon, run_33 (controls differ)'),
       ('pbj_narrow_rerun_4qam/rf_pbj_narrow_rerun_20261212.csv', ['PBJ_narrow'], '12/12 evening re-run'),
       ('sweep_aj_random_4qam/rf_sweep_aj_random.csv', ['BJ', 'PBJ_half', 'Sweep', 'AJ', 'Random'], '12/12 evening, run_35'),
       ('pulse_4qam/rf_pulse.csv', ['BJ', 'Pulse'], '12/13, run_37')]


def _rf(srcs, value, fmt):
    allsirs, parts = set(), []
    for rel, names, tag in srcs:
        R = load(rel)
        g, s = pivot(R, 'practical', value, names, fmt=fmt)
        ok = all(r.get('valid_run') in ('1', 'true', 'True') for r in R) if R else False
        parts.append((rel, g, tag, ok)); allsirs |= set(s)
    sirs = sorted(allsirs)
    rows = []
    for rel, g, tag, ok in parts:
        for n, cells in g.items():
            rows.append([f'`{n}`', f'{"✅" if ok else "⚠️"} {tag}', link(rel)] + [cells.get(s, '·') for s in sirs])
    return table(['Jammer', 'Session (valid_run)', 'Data'] + [f'{sir_label(s)} dB' for s in sirs], rows)


def b_rf4_ber():
    return _rf(RF4, 'ber', fmt_ber)


def b_rf4_fer():
    return _rf(RF4, 'fer', fmt_rate)


def b_rf4_sync():
    return _rf(RF4, 'sync_rate', fmt_rate)


def _offsets(rels):
    rows = []
    for rel in rels:
        used = {}
        for r in load(rel):
            if r.get('used') in ('1', 'true', 'True') and not math.isnan(num(r.get('offset_db'))):
                used.setdefault(r['scenario'], []).append((num(r['sir_nominal_db']), num(r['offset_db'])))
        for sc, v in used.items():
            off = [o for _, o in v]
            pts = ', '.join(f'{sir_label(s)}: {o:.2f}' for s, o in sorted(v))
            rows.append([f'`{sc}`', f'{statistics.median(off):+.2f} dB', pts, link(rel)])
    return table(['Jammer', 'Median offset', 'Per point (nominal SIR: offset dB)', 'Data'], rows)


def b_offset4():
    return _offsets(['sweep_aj_random_4qam/rf_sweep_aj_random_sir_offset.csv', 'pulse_4qam/rf_pulse_sir_offset.csv'])


def b_offset16():
    rel = 'all_jammers_16qam/rf_16qam_all7_sir_offset.csv'
    return _offsets([rel if load(rel) else 'all_jammers_16qam/rf_16qam_sir_offset.csv'])


def b_controls():
    srcs = [('bjpbj_4qam/rf_bjpbj.csv', '4-QAM BJ/PBJ (12/12 afternoon)'), ('pbj_narrow_rerun_4qam/rf_pbj_narrow_rerun_20261212.csv', '4-QAM PBJ_narrow re-run (12/12 evening)'),
            ('sweep_aj_random_4qam/rf_sweep_aj_random.csv', '4-QAM Sweep/AJ/Random (12/12 evening)'), ('pulse_4qam/rf_pulse.csv', '4-QAM Pulse (12/13)'),
            ('all_jammers_16qam/rf_16qam.csv', '16-QAM (12/13)'), ('all_jammers_16qam/rf_16qam_all7.csv', '16-QAM added later (12/22)', '20261222')]
    rows = []
    for src in srcs:
        rel, tag = src[0], src[1]
        day = src[2] if len(src) > 2 else None
        for r in load(rel):
            if r['intf_type'] == 'none' and r['rx_mode'] == 'practical' and (day is None or day in r.get('source', '')):
                rows.append([tag, f'`{r["label"]}`', fmt_rate(r['sync_rate']), fmt_ber(r['ber']), fmt_rate(r['fer']), f'{num(r["mer_db"]):.2f}',
                             '✅' if r.get('valid_run') in ('1', 'true', 'True') else '⚠️ see note'])
    order = {'ctrl_pre': 0, 'ctrl_mid': 1, 'ctrl_post': 2}
    tags = [src[1] for src in srcs]
    def ctrl_key(label):                                   # ctrl_pre_AJ_16qam -> ('AJ', 0)
        m = re.match(r'ctrl_(pre|mid|post)_?(.*?)_?\d+qam$', label.strip('`'))
        return (m.group(2), order.get('ctrl_' + m.group(1), 9)) if m else ('', 9)
    rows.sort(key=lambda x: (tags.index(x[0]) if x[0] in tags else 9,) + ctrl_key(x[1]))
    return table(['Session', 'Control', 'Sync', 'BER', 'FER', 'MER (dB)', 'Consistency check'], rows)


def b_sim16():
    R = load('all_jammers_16qam/sim_16qam.csv')
    g, s = pivot(R, 'genie_timing', 'ber', JAM7)
    return table(['Jammer'] + [f'{sir_label(x)} dB' for x in s], grid_rows(g, s))


def b_rec16():
    R = load('all_jammers_16qam/rec_16qam.csv')
    g, s = pivot(R, 'genie_timing', 'ber', JAM7)
    return table(['Jammer'] + [f'{sir_label(x)} dB' for x in s], grid_rows(g, s))


def b_rf16():
    rel = 'all_jammers_16qam/rf_16qam_all7.csv' if load('all_jammers_16qam/rf_16qam_all7.csv') else 'all_jammers_16qam/rf_16qam.csv'
    R = load(rel)
    g, s = pivot(R, 'practical', 'ber', JAM7)
    f, _ = pivot(R, 'practical', 'fer', JAM7, fmt=fmt_rate)
    days = {n: ', '.join(sorted({rec_date(r) for r in R if r['intf_type'] == n and r['rx_mode'] == 'practical'})) for n in g}
    rows = [[f'`{n}`', days[n]] + [f'{g[n].get(x, "·")}' + (f'<br>FER {f[n][x]}' if x in f.get(n, {}) else '') for x in s] for n in g]
    return table(['Jammer', 'Recorded'] + [f'{sir_label(x)} dB' for x in s], rows) + f'\n\nData: {link(rel)}'


def b_prepilot():
    R = load('preamble_pilot_4qam/sim_preamble_pilot.csv')
    names = list(dict.fromkeys(r['intf_type'] for r in R if r['intf_type'] != 'none'))
    g, s = pivot(R, 'genie_timing', 'ber', names)
    y, _ = pivot(R, 'practical', 'sync_rate', names, fmt=fmt_rate)
    rows = [[f'`{n}`'] + [f'{g[n].get(x, "·")}<br>sync {y[n].get(x, "·")}' for x in s] for n in g]
    return table(['Attack'] + [f'{sir_label(x)} dB' for x in s], rows)


def b_im_lab5():
    R = load('ofdm_im/sim_ofdm_im_vs_lab5.csv')
    schemes = ['OFDM_4QAM', 'OFDM_IM_4_3_4QAM', 'OFDM_IM_4_2_8PSK']
    out = []
    for ch in dict.fromkeys(r['channel'] for r in R):
        rows = []
        for j in ['none'] + JAM7:
            row = [f'`{j}`']
            for sc in schemes:
                d = {r['sir_db']: r for r in R if r['channel'] == ch and r['scheme'] == sc and r['intf_type'] == j}
                keys = ['Inf'] if j == 'none' else ['10', '20']
                row.append(' / '.join(fmt_ber(d[k]['ber_genie']) if k in d else '·' for k in keys))
            rows.append(row)
        out.append(f'**{ch}** (genie-timing BER; the `none` row has no jammer, other rows show SIR 10 dB / 20 dB)\n\n' + table(['Jammer'] + [f'`{s}`' for s in schemes], rows))
    return '\n\n'.join(out)


def b_im_kaplan():
    R = load('ofdm_im/sim_ofdm_im_kaplan.csv')
    rows = []
    for g in ['Fig3_BJ', 'Fig3_PBJ_half']:
        for r in R:
            if r['exp_group'] == g:
                rows.append([f'`{g}`', r['rho'], r['sjr_db'], fmt_ber(r['ber_ofdm_im']), fmt_ber(r['ber_ofdm_classical'])])
    return table(['Group', 'ρ', 'SJR (dB)', 'OFDM-IM BER', 'Classical OFDM BER'], rows)


def b_gates():
    rows = []
    for rel, when in [('gates/hw_check.csv', f'Latest ({git_last("gates/hw_check.csv") or "see git history"})'), ('gates/hw_check_rerun_20261212.csv', '2026-12-12 evening (liftleaf)')]:
        R = load(rel)
        ok = all(r['ok'] in ('1', 'true', 'True') for r in R)
        rx = next((r['detail'] for r in R if r['item'].startswith('RX streaming')), '')
        rows.append([when, link(rel), '✅ PASS' if ok else '❌', rx])
    t1 = table(['H0 (no transmission)', 'Data', 'Result', 'RX 30 blocks'], rows)
    rows = []
    for rel, what in [('gates/capture_checksums.csv', '12/12 afternoon clean (stc)'), ('gates/capture_checksums_rerun_20261212.csv', '12/12 evening clean (liftleaf)'),
                      ('pbj_narrow_rerun_4qam/capture_checksums_rf_20261212.csv', 'PBJ_narrow re-run'),
                      ('sweep_aj_random_4qam/capture_checksums_rf_20261212.csv', 'Sweep/AJ/Random RF'),
                      ('pulse_4qam/capture_checksums_rf_pulse_20261213.csv', 'Pulse RF'), ('all_jammers_16qam/capture_checksums_rf_16qam_20261213.csv', '16-QAM RF (12/13)'),
                      ('all_jammers_16qam/capture_checksums_rf_16qam_all7_20261222.csv', '16-QAM RF, all 7 (12/13 + 12/22)'),
                      ('cfo_pilot_4vs16/capture_checksums_cfo_pilot_20261226.csv', 'CFO + Pilot_only RF (12/26)'),
                      ('pilot_count_1to4/capture_checksums_pilot_count_20261226.csv', 'Pilot count RF (12/26)')]:
        R = load(rel)
        if not R:
            continue
        rep = sum(r.get('replay_ok') in ('1', 'true', 'True') for r in R) if 'replay_ok' in R[0] else None
        mb = sum(num(r.get('bytes')) for r in R) / 1e6
        rows.append([what, link(rel), len(R), '—' if math.isnan(mb) else f'{mb:.0f} MB', f'{rep}/{len(R)}' if rep is not None else '(SHA-256 only)'])
    return t1 + '\n\n' + table(['G4 checksum list', 'Data', 'Files', 'Size', 'Bit-exact replay'], rows)


def b_data():
    rows = []
    for exp in sorted(os.listdir(DATA)):
        d = os.path.join(DATA, exp)
        if not os.path.isdir(d):
            continue
        man = os.path.join(d, 'MANIFEST.csv')
        logs = sorted(f for f in os.listdir(d) if f.startswith('session_log') and f.endswith('.csv'))
        if os.path.exists(man):
            with open(man, newline='', encoding='utf-8') as f:
                M = list(csv.DictReader(f))
            st = {k: sum(r['sha_record'] == k for r in M) for k in ('match', 'no_record', 'MISMATCH')}
            sha = [f'{st["match"]} match an earlier checksum'] if st['match'] else []
            sha += [f'{st["no_record"]} had no earlier checksum to compare'] if st['no_record'] else []
            sha += [f'**{st["MISMATCH"]} MISMATCH**'] if st['MISMATCH'] else []
            man_txt = (f'[`MANIFEST.csv`](ofdm_interf/data/{exp}/MANIFEST.csv): {len(M)} files, '
                       f'{sum(num(r["bytes"]) for r in M) / 1e6:.0f} MB; SHA-256: ' + ', '.join(sha))
        else:
            man_txt = 'No MANIFEST yet (the captures are on another computer where `capture_manifest.py` has not been run)'
        log_txt = '<br>'.join(f'[`{x}`](ofdm_interf/data/{exp}/{x})' for x in logs) or '—'
        rows.append([f'`data/{exp}/`', man_txt, log_txt])
    return table(['Folder', 'Capture list', 'Session log'], rows)


def gallery(rel_dir):
    d = os.path.join(RES, rel_dir)
    files = sorted(f for f in os.listdir(d) if f.lower().endswith('.png')) if os.path.isdir(d) else []
    if not files:
        return '_(no figures in this folder yet)_'
    lines = [f'<details><summary>{len(files)} figures: <code>results/{rel_dir}/</code> (click to expand)</summary>', '']
    for f in files:
        p = f'ofdm_interf/results/{rel_dir}/{f}'
        lines += [f'**{f}**', '', f'![{f}]({p})', '']
    lines.append('</details>')
    return '\n'.join(lines)


def b_csvlist(exp):
    d = os.path.join(RES, exp)
    files = sorted(f for f in os.listdir(d) if f.endswith('.csv')) if os.path.isdir(d) else []
    return ', '.join(link(f'{exp}/{f}') for f in files) or '—'


def _ctrl_line(ctrls, sync_key, ber_key, mer_key='mer_db', label='Clean controls'):
    """One-line summary of a session's clean controls, computed from the rows (no hard-coded values)."""
    sy = [num(r[sync_key]) for r in ctrls]
    be = [num(r[ber_key]) for r in ctrls]
    me = [num(r[mer_key]) for r in ctrls]
    sync_txt = f'sync {min(sy):.2f}' if min(sy) == max(sy) else f'sync {min(sy):.2f}–{max(sy):.2f}'
    ber_txt = 'BER 0' if max(be) == 0 else f'BER up to {fmt_ber(max(be))}'
    spread = max(me) - min(me)
    return (f'{label} ({len(ctrls)} clean sessions): {sync_txt}, {ber_txt}, '
            f'MER {min(me):.2f}–{max(me):.2f} dB (spread {spread:.2f} dB {"✅" if spread <= 1.0 else "⚠️"}).')


def b_rf_targeted():
    R = load('preamble_pilot_4qam/rf_targeted.csv')
    if not R:
        return '_(no RF targeted-attack data yet)_'
    jam_rows = [r for r in R if r.get('intf_type') != 'none' and sir_key(r) is not None]
    sirs = sorted({sir_key(r) for r in jam_rows})
    order = ['BJ_all', 'STS_only', 'LTS_only', 'Preamble_all', 'Payload_only',
             'PBJ_data_only', 'PBJ_pilot_hit', 'Pilot_only',
             'Spoof_STS', 'Spoof_LTS', 'Spoof_Preamble']
    present = list(dict.fromkeys(r['intf_type'] for r in jam_rows))
    names = [n for n in order if n in present] + [n for n in present if n not in order]
    rows = []
    for n in names:
        by_s = {sir_key(r): r for r in jam_rows if r['intf_type'] == n}
        cells = []
        for s in sirs:
            if s in by_s:
                cells.append(f'{fmt_ber(by_s[s]["ber_practical"])}<br>sync {fmt_rate(by_s[s]["sync_practical"])}')
            else:
                cells.append('·')
        rows.append([f'`{n}`'] + cells)
    ctrls = [r for r in R if r.get('intf_type') == 'none']
    ctrl_note = ''
    if ctrls:
        ctrl_note = '\n\n' + _ctrl_line(ctrls, 'sync_practical', 'ber_practical') + f' Data: {link("preamble_pilot_4qam/rf_targeted.csv")}'
    return table(['Attack (RF, practical)'] + [f'{sir_label(s)} dB' for s in sirs], rows) + ctrl_note


def b_rf_pulse_duty():
    R = load('pulse_4qam/rf_pulse_duty.csv')
    if not R:
        return '_(no RF Pulse duty-cycle data yet)_'
    jam_rows = sorted([r for r in R if num(r.get('duty_cycle')) > 0], key=lambda r: num(r['duty_cycle']))
    rows = []
    for r in jam_rows:
        d = num(r['duty_cycle'])
        rows.append([f'{d * 100:.0f}%', f'{num(r["sir_in_burst_db"]):+.2f} dB',
                     fmt_rate(r['sync_rate']), fmt_ber(r['ber']), fmt_rate(r['fer']), f'{num(r["mer_db"]):.2f} dB'])
    ctrls = [r for r in R if num(r.get('duty_cycle')) == 0]
    ctrl_note = ''
    if ctrls:
        ctrl_note = '\n\n' + _ctrl_line(ctrls, 'sync_rate', 'ber') + f' Data: {link("pulse_4qam/rf_pulse_duty.csv")}'
    return table(['Duty cycle', 'In-burst SIR (frame average fixed at +10 dB)', 'Sync', 'BER', 'FER', 'MER'], rows) + ctrl_note


def b_sweep_speed():
    R = load('sweep_aj_random_4qam/sweep_speed_sim_rec_rf.csv')
    if not R:
        return '_(no sweep-speed data yet)_'
    sw = [r for r in R if r.get('intf_type') == 'Sweep' and not math.isnan(num(r.get('period_us')))]
    periods = sorted({int(round(num(r['period_us']))) for r in sw})
    series = [
        ('SIM', 0.0, 'SIM SIR 0 dB'), ('SIM', 10.0, 'SIM SIR +10 dB'), ('SIM', 15.0, 'SIM SIR +15 dB'),
        ('REC', 0.0, 'REC SIR 0 dB'), ('REC', 10.0, 'REC SIR +10 dB'), ('REC', 15.0, 'REC SIR +15 dB'),
        ('RF', 5.0, 'RF OTA Nominal +5 dB'), ('RF', 10.0, 'RF OTA Nominal +10 dB'),
    ]
    rows = []
    for tier, sir_v, lbl in series:
        by_p = {int(round(num(r['period_us']))): r for r in sw if r['tier'] == tier and num(r['sir_db']) == sir_v}
        if not by_p:
            continue
        cells = []
        for p in periods:
            if p in by_p:
                r = by_p[p]
                if tier == 'RF':
                    cells.append(f'{fmt_ber(r["ber"])}<br>sync {fmt_rate(r["sync_rate"])}')
                else:
                    cells.append(fmt_ber(r['ber']))
            else:
                cells.append('·')
        rows.append([lbl] + cells)
    p_hdr = [f'{p} μs' if p < 1000 else f'{p // 1000} ms' for p in periods]
    ctrls = [r for r in R if r['tier'] == 'RF' and r['intf_type'] == 'Clean']
    ctrl_note = ''
    if ctrls:
        ctrl_note = '\n\n' + _ctrl_line(ctrls, 'sync_rate', 'ber', label='RF clean controls') + f' Data: {link("sweep_aj_random_4qam/sweep_speed_sim_rec_rf.csv")}'
    return table(['Condition (sweep period T_sw)'] + p_hdr, rows) + ctrl_note


def b_rf_ofdm_im():
    R = load('ofdm_im/rf_ofdm_im_vs_lab5.csv')
    if not R:
        return '_(no OFDM-IM over-the-air data yet)_'
    sirs = sorted({sir_key(r) for r in R if sir_key(r) is not None})
    rows = []
    for j in ['BJ', 'PBJ_narrow', 'Pulse']:
        for sc, sc_lbl in [('OFDM_4QAM', 'Classical 4-QAM'), ('OFDM_IM_4_3_interl', 'OFDM-IM (4,3) Interl.')]:
            by_s = {sir_key(r): r for r in R if r['intf_type'] == j and r['scheme'] == sc and sir_key(r) is not None}
            if not by_s:
                continue
            cells = [f'{fmt_ber(by_s[s]["ber"])}<br>FER {fmt_rate(by_s[s]["fer"])}' if s in by_s else '·' for s in sirs]
            rows.append([f'`{j}`', sc_lbl] + cells)
    cleans = [r for r in R if r['intf_type'] == 'Clean']
    clean_note = ''
    if cleans:
        clean_note = (f'\n\nClean reference: Classical 4-QAM and OFDM-IM (4,3) interleaved both have sync 1.00, BER 0, FER 0.00. '
                      f'Data: {link("ofdm_im/rf_ofdm_im_vs_lab5.csv")}')
    return table(['Jammer', 'Modulation (9,600 bits/frame)'] + [f'{sir_label(s)} dB' for s in sirs], rows) + clean_note


def _ctrl_note(ctrls, rel, mer_key, sync_key='sync_rate'):
    """One-line summary of the clean controls of a session; flags a MER spread above 1 dB per modulation."""
    parts = []
    ok_all = True
    for M in sorted({r['M'] for r in ctrls}, key=num):
        C = sorted((r for r in ctrls if r['M'] == M), key=lambda r: 'ctrl_post' in r['file'])   # pre first, then post
        mers = [num(r[mer_key]) for r in C]
        spread = max(mers) - min(mers)
        ok = spread <= 1.0
        ok_all &= ok
        parts.append(f'{M}-QAM: MER {min(mers):.1f}–{max(mers):.1f} dB (spread {spread:.2f} dB {"✅" if ok else "⚠️"}), '
                     f'sync {" / ".join(fmt_rate(r[sync_key]) for r in C)}, BER {" / ".join(fmt_ber(r["ber_std" if "ber_std" in r else "ber_on"]) for r in C)}')
    return f'Clean controls (one before and one after; values listed before / after): ' + '; '.join(parts) + f'. Data: {link(rel)}', ok_all


def b_rf_cfo_pilot():
    rel = 'cfo_pilot_4vs16/cfo_pilot_summary.csv'
    R = load(rel)
    if not R:
        return '_(no CFO + Pilot_only data yet)_'
    t1 = [r for r in R if r['track'] == 'track1']
    fres = sorted({num(r['f_res_hz']) for r in t1})
    rows = []
    for M in ['4', '16']:
        for name, sir, lbl in [('Clean', 'Inf', 'Clean'), ('Pilot_only', '10', '`Pilot_only` +10 dB'), ('Pilot_only', '5', '`Pilot_only` +5 dB')]:
            by_f = {num(r['f_res_hz']): r for r in t1 if r['M'] == M and r['intf_name'] == name and r['sir_db'] == sir}
            if not by_f:
                continue
            cells = [f'{fmt_ber(by_f[f]["ber_on"])}<br>FER {fmt_rate(by_f[f]["fer_on"])}' if f in by_f else '·' for f in fres]
            rows.append([f'{M}-QAM', lbl] + cells)
        by_f = {num(r['f_res_hz']): r for r in t1 if r['M'] == M and r['intf_name'] == 'Clean'}
        rows.append([f'{M}-QAM', 'Clean, **pilot phase tracking off**'] + [fmt_ber(by_f[f]['ber_off']) if f in by_f else '·' for f in fres])
    out = table(['Modulation', 'Scenario (`practical` BER / FER)'] + [f'f_res {f:g} Hz' for f in fres], rows)
    out += '\n\nFor Clean at f_res = 0 Hz, see the controls below. Each cell is 100 frames.'

    t2 = [r for r in R if r['track'] == 'track2']
    cfos = sorted({num(r['rf_cfo_hz']) for r in t2})
    rows = []
    for M in ['4', '16']:
        for name, lbl in [('Clean', 'Clean'), ('Pilot_only', '`Pilot_only` +10 dB')]:
            by_c = {num(r['rf_cfo_hz']): r for r in t2 if r['M'] == M and r['intf_name'] == name}
            if by_c:
                rows.append([f'{M}-QAM', lbl] + [f'{fmt_ber(by_c[c]["ber_on"])}<br>FER {fmt_rate(by_c[c]["fer_on"])}' if c in by_c else '·' for c in cfos])
        by_c = {num(r['rf_cfo_hz']): r for r in t2 if r['M'] == M and r['intf_name'] == 'Clean'}
        rows.append([f'{M}-QAM', 'Estimated CFO'] + [f'{num(by_c[c]["cfo_est_mean_hz"]) / 1e3:+.2f} kHz' if c in by_c else '·' for c in cfos])
    out += '\n\n' + table(['Modulation', 'Scenario (`practical` BER / FER)'] + [f'RX LO offset {c / 1e3:g} kHz' for c in cfos], rows)

    note, _ = _ctrl_note([r for r in R if r['track'].startswith('ctrl')], rel, 'mer_on_db')
    return out + '\n\n' + note


def b_rf_pilot_count():
    rel = 'pilot_count_1to4/pilot_count_summary.csv'
    R = load(rel)
    if not R:
        return '_(no pilot-count data yet)_'
    Ks = sorted({int(num(r['K'])) for r in R if num(r['K']) > 0})
    rows = []
    for grp, glbl in [('eq_total', 'Fixed total jammer power (SIR +10 dB)'), ('eq_per_pilot', 'Fixed power per jammed pilot')]:
        for M in ['4', '16']:
            by_k = {int(num(r['K'])): r for r in R if r['group'] == grp and r['M'] == M}
            if not by_k:
                continue
            for key, rlbl in [('std', 'Standard CPE'), ('trim1', 'Trim-1 CPE'), ('mrc', 'Blind MRC')]:
                rows.append([glbl, f'{M}-QAM', rlbl] + [f'{fmt_ber(by_k[k]["ber_" + key])}<br>FER {fmt_rate(by_k[k]["fer_" + key])}' if k in by_k else '·' for k in Ks])
    sir_pp = {int(num(r['K'])): num(r['sir_db']) for r in R if r['group'] == 'eq_per_pilot'}
    out = table(['Power split', 'Modulation', 'Receiver (same IQ)'] + [f'K = {k}' for k in Ks], rows)
    out += ('\n\nFrame SIR of each K in the "fixed power per jammed pilot" group: ' +
            ', '.join(f'K={k} {sir_pp[k]:+.2f} dB' for k in Ks if k in sir_pp) + '. All at f_res = 150 Hz; each cell is 100 frames.')
    note, ok = _ctrl_note([r for r in R if r['group'].startswith('ctrl')], rel, 'mer_std_db')
    return out + '\n\n' + note


BLOCKS = {
    'coverage': b_coverage, 'sim4': b_sim4, 'sync4': b_sync4, 'rec4': b_rec4,
    'rf4_ber': b_rf4_ber, 'rf4_fer': b_rf4_fer, 'rf4_sync': b_rf4_sync, 'offset4': b_offset4,
    'controls': b_controls, 'sim16': b_sim16, 'rec16': b_rec16, 'rf16': b_rf16, 'offset16': b_offset16,
    'prepilot': b_prepilot, 'rf_targeted': b_rf_targeted, 'rf_pulse_duty': b_rf_pulse_duty,
    'sweep_speed': b_sweep_speed, 'im_lab5': b_im_lab5, 'im_kaplan': b_im_kaplan,
    'rf_ofdm_im': b_rf_ofdm_im, 'rf_cfo_pilot': b_rf_cfo_pilot, 'rf_pilot_count': b_rf_pilot_count,
    'gates': b_gates, 'data': b_data,
}


def render(name):
    if name in BLOCKS:
        return BLOCKS[name]()
    if name.startswith('figs:'):
        return gallery(name[5:])
    if name.startswith('csv:'):
        return b_csvlist(name[4:])
    raise KeyError(name)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--check', action='store_true', help='only report whether RESULTS.md is up to date')
    args = ap.parse_args()
    text = open(DOC, encoding='utf-8').read()
    pat = re.compile(r'(<!-- BEGIN gen:(?P<name>\S+) -->\n)(?P<body>.*?)(<!-- END gen:(?P=name) -->)', re.S)
    names = []

    def sub(m):
        names.append(m['name'])
        return m.group(1) + render(m['name']).rstrip('\n') + '\n' + m.group(4)

    new = pat.sub(sub, text)
    if args.check:
        print('RESULTS.md is', 'up to date' if new == text else 'OUT OF DATE (run without --check)')
        return 0 if new == text else 1
    if new != text:
        open(DOC, 'w', encoding='utf-8').write(new)
    print(f'refreshed {len(names)} generated blocks in RESULTS.md')
    return 0


if __name__ == '__main__':
    sys.exit(main())

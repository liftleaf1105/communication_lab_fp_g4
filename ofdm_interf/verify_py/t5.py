import numpy as np
from mirror import *
P = cfg(4); W = P['buf_len']
def capture(seed, snr=28, cfo=12e3):
    rng = np.random.default_rng(seed)
    x, bits, sym = build_frame(P, rng)
    buf = np.tile(x, 3); lead = 30000
    s = np.concatenate([np.zeros(lead), buf, np.zeros(20000)]).astype(complex)
    n = np.arange(len(s)); s = s*np.exp(1j*2*np.pi*cfo*n/1e6)*0.05*np.exp(1j*rng.random()*6)
    ps = np.mean(abs(s[lead+100:lead+100+P['frame_len']])**2); v = ps/10**(snr/10)
    r = s+np.sqrt(v/2)*(rng.standard_normal(len(s))+1j*rng.standard_normal(len(s))) + 0.002*(1+1j)
    gate = 4*np.max(abs(r[:20000]))
    g = np.nonzero(abs(r) > gate)[0][0]+1
    lo = max(1, g-2*W); hi = min(len(r), g+4*W)
    return dict(rx=r[lo-1:hi], g=g-lo+1, bits=bits, sym=sym, true_hw=lead+101-lo+1)
def first_copy(r, s):
    b = R(r, s, s+P['frame_len']-1); b = b-b.mean()
    for k in [2, 1]:
        c = s-k*W
        if c >= 101:
            a = R(r, c, c+P['frame_len']-1); a = a-a.mean()
            if abs(np.vdot(a, b))/(np.linalg.norm(a)*np.linalg.norm(b)) > 0.9:
                return c
    return s
refs = []
for i in range(20):
    c = capture(i)
    S = rx_sync(c['rx'], c['g'] + (W if i % 3 == 0 else 0), P)
    s1 = first_copy(c['rx'], S['start'])
    C = sync_checks(c['rx'], s1, P)
    ok = S['sync_ok'] and C['sync_ok'] and C['integrity_ok'] and s1 >= 2500
    if i < 3: print('ref', i, S['start'], s1, c['true_hw'], ok, 'snr %.1f' % (10*np.log10(C['snr_lin'])))
    if ok: refs.append((c, s1))
print('kept', len(refs))
def rec_inject(r, s0, I, rng, snr=np.inf):
    pre = np.arange(max(1, s0-2000), s0-200+1)
    Pn = np.mean(abs(r[pre-1]-np.mean(r[pre-1]))**2)
    Ps = np.mean(abs(R(r, s0, s0+P['frame_len']-1))**2)-np.mean(abs(r[pre-1])**2)
    y = r+intf_generate(len(r), P, I, Ps, rng, s0)
    return y, 10*np.log10(Ps/Pn)
for I in [dict(type='none'), dict(type='tone', f_off=48875, sir_db=20), dict(type='awgn', sir_db=15), dict(type='pulsed', duty=0.1, period=1000, sir_db=5)]:
    res = {m: [] for m in ['practical', 'full_search', 'genie_timing']}
    for j, (c, s1) in enumerate(refs):
        rng = np.random.default_rng(500+j)
        y, snrc = rec_inject(c['rx'], s1, I, rng)
        g = rx_trigger(y, np.arange(1, s1-300+1), P)
        rec = dict(rx=y, g=g, bits=c['bits'], sym=c['sym'], true_start=s1, copy_spacing=W)
        for m in res: res[m].append(process(rec, P, m))
    print(I['type'], I.get('sir_db'), 'capSNR %.1f' % snrc, {m: (a['trig_fail'], round(a['sync'], 2), a['sync_corr'], round(a['fer'], 2), '%.1e' % a['ber']) for m, a in ((m, agg(v)) for m, v in res.items())})

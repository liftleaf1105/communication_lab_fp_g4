import numpy as np, sys
from mirror import *
def run_sim(P, C, nf, modes, seed):
    out = {m: [] for m in modes}
    for f in range(nf):
        rng = np.random.default_rng(seed*1000+f)
        x, bits, sym = build_frame(P, rng)
        y, ts, nr = ch_apply(x, P, C, rng)
        g = rx_trigger(y, nr, P)
        rec = dict(rx=y, g=g, bits=bits, sym=sym, true_start=ts)
        for m in modes:
            out[m].append(process(rec, P, m))
    return {m: agg(v) for m, v in out.items()}
if __name__ == "__main__":
    P4 = cfg(4)
    a = run_sim(P4, {}, 3, ['practical', 'genie_timing'], 1)
    print('loopback', a)
    for M in [4, 16]:
        P = cfg(M)
        for snr in [4, 8, 12, 16, 20]:
            a = run_sim(P, dict(snr_db=snr, cfo_hz=1e3), 10, ['genie_timing', 'practical'], snr)
            es = snr+10*np.log10(64/52); k = np.log2(M)
            th = ser_ber_theory(es-10*np.log10(k), M); thce = ser_ber_theory(es-10*np.log10(1.5)-10*np.log10(k), M)
            print(M, snr, 'genie ber %.2e' % a['genie_timing']['ber'], 'th %.2e thLS %.2e' % (th, thce), 'pract sync %.2f fer %.2f ber %.2e' % (a['practical']['sync'], a['practical']['fer'], a['practical']['ber']))
    for cfo in [-30e3, -10e3, 0, 10e3, 30e3]:
        a = run_sim(P4, dict(snr_db=30, cfo_hz=cfo), 3, ['practical'], 7)['practical']
        print('cfo', cfo, round(a['cfo'], 1), a['ber'], a['sync'])

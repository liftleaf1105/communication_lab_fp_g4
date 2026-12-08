import numpy as np
from mirror import *
from t1 import run_sim
P4 = cfg(4)
for snr in [10, 12, 14, 16]:
    a = run_sim(P4, dict(snr_db=snr), 20, ['practical', 'full_search', 'genie_timing'], 50+snr)
    print(snr, {m: (v['trig_fail'], round(v['sync'], 2), round(v['fer'], 2)) for m, v in a.items()})
for M, snr in [(16, 18), (16, 20), (16, 22)]:
    a = run_sim(cfg(M), dict(snr_db=snr), 40, ['genie_timing'], 90+snr)['genie_timing']
    es = snr+10*np.log10(64/52); k = np.log2(M)
    print(M, snr, '%.2e' % a['ber'], 'thLS %.2e' % ser_ber_theory(es-10*np.log10(1.5)-10*np.log10(k), M))

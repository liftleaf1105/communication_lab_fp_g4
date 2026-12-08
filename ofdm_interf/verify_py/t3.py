import numpy as np
from mirror import *
from t1 import run_sim
for M in [4, 16]:
    P = cfg(M); k = np.log2(M)
    for snr in range(0, 25, 2):
        a = run_sim(P, dict(snr_db=snr, cfo_hz=1e3), 30, ['genie_timing'], 1000*M+snr)['genie_timing']
        es = snr+10*np.log10(64/52)
        lo = ser_ber_theory(es-10*np.log10(k), M); hi = ser_ber_theory(es-3-10*np.log10(k), M)
        b = a['ber']
        if 1e-4 < b < 0.2:
            print(M, snr, '%.2e in [%.2e, %.2e] %s' % (b, lo, hi, lo <= b <= hi))

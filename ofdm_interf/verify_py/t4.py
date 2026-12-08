import numpy as np
from mirror import *
from t1 import run_sim
P4 = cfg(4)
I = dict(tone=dict(type='tone', f_off=3*15625+2e3), narrowband=dict(type='narrowband', f_off=-100e3, bw=60e3),
         ofdm=dict(type='ofdm', f_off=15625*10), pulsed=dict(type='pulsed', duty=0.1, period=1000), awgn=dict(type='awgn'))
for t, base in I.items():
    for sir in [-10, 0, 10, 20, 30]:
        C = dict(snr_db=30, intf=dict(base, sir_db=sir))
        a = run_sim(P4, C, 10, ['practical', 'full_search', 'genie_timing'], 100+sir)
        print('%-10s %+3d ' % (t, sir) + ' | '.join('%s tf%2d sync%.1f corr%.1f fer%.1f ber%.1e evm%.0f%%' % (m[:4], v['trig_fail'], v['sync'], v['sync_corr'], v['fer'], v['ber'], 100*v['evm']) for m, v in a.items()))

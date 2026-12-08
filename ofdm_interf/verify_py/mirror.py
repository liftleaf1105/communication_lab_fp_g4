import numpy as np
from scipy.special import erfc

def cfg(M=4, fs=1e6, num_ofdm_sym=100):
    P = dict(M=M, fs=fs, Ts=1/fs, N_fft=64, N_cp=16, N_sym=80, num_ofdm_sym=num_ofdm_sym)
    P['data_idx'] = np.array(list(range(-26,-21))+list(range(-20,-7))+list(range(-6,0))+list(range(1,7))+list(range(8,21))+list(range(22,27))) + 33
    P['pilot_idx'] = np.array([-21,-7,7,21]) + 33
    P['pilot_seq'] = np.array([1,1,1,-1])
    P['active_subc'] = np.array(list(range(-26,0))+list(range(1,27))) + 33
    S = np.zeros(64, complex)
    S[np.array([-24,-20,-16,-12,-8,-4,4,8,12,16,20,24])+33-1] = np.sqrt(13/6)*np.array([1+1j,-1-1j,1+1j,-1-1j,-1-1j,1+1j,-1-1j,-1-1j,1+1j,1+1j,1+1j,1+1j])
    sts = np.fft.ifft(np.fft.ifftshift(S))[:16]
    STS = np.tile(sts, 10)
    L = np.zeros(64, complex)
    L[P['active_subc']-1] = [1,1,-1,-1,1,1,-1,1,-1,1,1,1,1,1,1,-1,-1,1,1,-1,1,-1,1,1,1,1,1,-1,-1,1,1,-1,1,-1,1,-1,-1,-1,-1,-1,1,1,-1,-1,1,-1,1,-1,1,1,1,1]
    lts = np.fft.ifft(np.fft.ifftshift(L))
    LTS = np.concatenate([lts[-32:], lts, lts])
    P['STS'] = STS/np.sqrt(np.mean(abs(STS)**2)); P['LTS'] = LTS/np.sqrt(np.mean(abs(LTS)**2)); P['L'] = L
    P['n_pad'] = 100; P['frame_len'] = 320 + num_ofdm_sym*80; P['buf_len'] = P['frame_len'] + 200
    P['ratio_min'] = 8; P['lts_sim_min'] = 0.9; P['quiet_max'] = 0.1; P['cp_factor'] = 0.5; P['tol'] = (-8, 2)
    return P

def gray_qam(M):
    k = int(np.log2(M)); m = int(np.sqrt(M))
    lev = np.arange(-(m-1), m, 2)
    g = [i ^ (i >> 1) for i in range(m)]
    tab = np.zeros(M, complex)
    for i in range(m):
        for q in range(m):
            tab[(g[i] << (k//2)) | g[q]] = lev[i] + 1j*lev[q]
    return tab/np.sqrt(np.mean(abs(tab)**2))

def qammod(bits, M):
    k = int(np.log2(M)); b = bits.reshape(-1, k)
    idx = b.dot(1 << np.arange(k-1, -1, -1))
    return gray_qam(M)[idx]

def qamdemod(sym, M):
    tab = gray_qam(M); k = int(np.log2(M))
    idx = np.argmin(abs(sym[:, None]-tab[None, :]), axis=1)
    return ((idx[:, None] >> np.arange(k-1, -1, -1)) & 1).astype(bool).ravel()

def build_frame(P, rng):
    M = P['M']; ns = P['num_ofdm_sym']
    bits = rng.integers(0, 2, len(P['data_idx'])*ns*int(np.log2(M)))
    sym = qammod(bits, M).reshape(ns, len(P['data_idx'])).T
    w = np.zeros(ns*80, complex)
    for k in range(ns):
        X = np.zeros(64, complex); X[P['data_idx']-1] = sym[:, k]; X[P['pilot_idx']-1] = P['pilot_seq']
        x = np.fft.ifft(np.fft.ifftshift(X)); w[k*80:(k+1)*80] = np.concatenate([x[-16:], x])
    w = w/np.sqrt(np.mean(abs(w)**2))
    f = np.concatenate([np.zeros(100), P['STS'], P['LTS'], w, np.zeros(100)])
    return f*(0.7/np.max(abs(f))), bits.astype(bool), sym

def R(r, a, b):
    return r[a-1:b]

def intf_generate(N, P, I, P_ref, rng, frame_start):
    t = I.get('type', 'none'); fs = P['fs']; n = np.arange(N)
    if t == 'none':
        return np.zeros(N, complex)
    on = np.ones(N, bool)
    if t == 'awgn':
        z = (rng.standard_normal(N)+1j*rng.standard_normal(N))/np.sqrt(2)
    elif t == 'tone':
        z = np.exp(1j*(2*np.pi*I['f_off']*n/fs + 2*np.pi*rng.random()))
    elif t == 'narrowband':
        w = (rng.standard_normal(N)+1j*rng.standard_normal(N))/np.sqrt(2)
        f = np.arange(N)*fs/N; f[f >= fs/2] -= fs
        z = np.fft.ifft(np.fft.fft(w)*(abs(f-I['f_off']) <= I['bw']/2))
    elif t == 'ofdm':
        K = int(np.ceil(N/80))+2
        q = ((2*rng.integers(0, 2, (52, K))-1)+1j*(2*rng.integers(0, 2, (52, K))-1))/np.sqrt(2)
        Xf = np.zeros((64, K), complex); Xf[P['active_subc']-1, :] = q
        xt = np.fft.ifft(np.fft.ifftshift(Xf, axes=0), axis=0)
        xt = np.vstack([xt[-16:, :], xt]); z = xt.T.ravel()
        off = rng.integers(1, 81)
        z = z[off-1:off-1+N]*np.exp(1j*2*np.pi*I['f_off']*n/fs)
    elif t == 'pulsed':
        z = (rng.standard_normal(N)+1j*rng.standard_normal(N))/np.sqrt(2)
        ph = rng.integers(1, I['period']+1)-1
        on = np.mod(n+ph, I['period']) < round(I['duty']*I['period']); z = z*on
    P_on = np.mean(abs(z[on])**2)
    return z*np.sqrt(P_ref/10**(I['sir_db']/10)/P_on)

def ch_apply(x, P, C, rng):
    lead = 12000; s = np.concatenate([np.zeros(lead), x, np.zeros(3000)]).astype(complex)
    N = len(s); n = np.arange(N); ts = lead+P['n_pad']+1
    fad = C.get('fading', 'none')
    if fad == 'rayleigh_flat':
        s = s*(rng.standard_normal()+1j*rng.standard_normal())/np.sqrt(2)
    elif fad == 'tdl':
        d = [0, 1, 2]; p = 10**(np.array([0, -3, -6])/10); p = p/p.sum()
        h = np.zeros(3, complex)
        for k in range(3):
            h[d[k]] += np.sqrt(p[k])*(rng.standard_normal()+1j*rng.standard_normal())/np.sqrt(2)
        s = np.convolve(s, h)[:N]
    s = s*np.exp(1j*2*np.pi*C.get('cfo_hz', 0)*n/P['fs'])
    P_sig = np.mean(abs(R(s, ts, ts+P['frame_len']-1))**2)
    y = s + intf_generate(N, P, C.get('intf', {'type': 'none'}), P_sig, rng, ts)
    snr = C.get('snr_db', np.inf)
    if np.isfinite(snr):
        v = P_sig/10**(snr/10); y = y+np.sqrt(v/2)*(rng.standard_normal(N)+1j*rng.standard_normal(N))
    return y, ts, np.arange(1, lead-200+1)

def rx_trigger(r, noise_range, P):
    gate = 4*np.max(abs(r[noise_range-1]))
    idx = np.nonzero(abs(r) > gate)[0]
    return (idx[0]+1) if len(idx) else None

def sync_checks(r, s, P):
    N = len(r); ns = P['num_ofdm_sym']
    S = dict(start=s, lts_sim=0, quiet=np.inf, cp_min=0, cp_thr=1, snr_lin=np.nan, in_buffer=False, sync_ok=False, integrity_ok=False, peak_ratio=np.nan)
    if s is None or np.isnan(s):
        return S
    s = int(s); de = s+320+ns*80-1
    if s >= 101 and de+100 <= N:
        S['in_buffer'] = True
        a1 = R(r, s+192, s+255); a2 = R(r, s+256, s+319)
        S['lts_sim'] = abs(np.vdot(a1, a2))/(np.linalg.norm(a1)*np.linalg.norm(a2))
        nz = R(r, s-90, s-10); P_sts = np.mean(abs(R(r, s+16, s+159))**2)
        S['quiet'] = np.mean(abs(nz)**2)/P_sts
        dc = np.mean(nz); P_n = np.mean(abs(nz-dc)**2)
        P_s = np.mean(abs(R(r, s+320, de)-dc)**2)-P_n
        S['snr_lin'] = P_s/max(P_n, 1e-300)
        X = R(r, s+320, de).reshape(ns, 80).T
        cp = X[:16, :]; tl = X[64:80, :]
        cs = abs(np.sum(np.conj(cp)*tl, 0))/(np.linalg.norm(cp, axis=0)*np.linalg.norm(tl, axis=0))
        cs[np.isnan(cs)] = 0
        S['cp_min'] = cs.min(); sl = max(S['snr_lin'], 0); S['cp_thr'] = P['cp_factor']*sl/(1+sl)
    S['sync_ok'] = S['in_buffer'] and S['lts_sim'] > P['lts_sim_min']
    S['integrity_ok'] = S['in_buffer'] and S['quiet'] < P['quiet_max'] and S['snr_lin'] > 1 and S['cp_min'] > S['cp_thr']
    return S

def rx_sync(r, g, P):
    N = len(r); fs = P['fs']; ns = P['num_ofdm_sym']
    h = np.conj(P['LTS'][32:96][::-1])
    if g is None:
        lo, hi = 1, N-16-127
    else:
        lo = max(1, g-(320+ns*80+200)); hi = min(N-16-127, g+400)
    if hi < lo:
        S = sync_checks(r, None, P); S['peak_ratio'] = 0; return S
    a = np.conj(R(r, lo, hi+127))*R(r, lo+16, hi+127+16)
    c = np.concatenate([[0], np.cumsum(a)])
    Pc = c[128:128+hi-lo+1]-c[0:hi-lo+1]
    ip = np.argmax(abs(Pc)); f1 = np.angle(Pc[ip])*fs/(2*np.pi*16)
    n = np.arange(N); best = -1
    for m in range(-2, 3):
        ft = f1+m*fs/16
        mfo = abs(np.convolve(r*np.exp(-1j*2*np.pi*ft*n/fs), h)[:N])
        T = mfo[:-64]+mfo[64:]
        k = np.argmax(T)
        if T[k] > best:
            best = T[k]; npk = k+1; Tb = T
    s = npk-255
    S = sync_checks(r, s, P)
    S['peak_ratio'] = best/np.median(Tb)
    S['sync_ok'] = S['in_buffer'] and S['peak_ratio'] > P['ratio_min'] and S['lts_sim'] > P['lts_sim_min']
    return S

def demod(rf, s, P):
    ns = P['num_ofdm_sym']; Ts = P['Ts']
    rx = R(rf, s-100, s+320+ns*80-1+100).copy(); n = np.arange(len(rx))
    rx = rx-np.mean(R(rx, 11, 90))
    st = 101; ls = st+160; ds = ls+160
    x = R(rx, st+16, st+143); y = R(rx, st+32, st+159)
    cc = np.angle(np.sum(np.conj(x)*y))/(2*np.pi*16*Ts)
    rc = rx*np.exp(-1j*2*np.pi*cc*n*Ts)
    l1 = R(rc, ls+32, ls+95); l2 = R(rc, ls+96, ls+159)
    ce = cc+np.angle(np.sum(np.conj(l1)*l2))/(2*np.pi*64*Ts)
    rcf = rx*np.exp(-1j*2*np.pi*ce*n*Ts)
    a = P['active_subc']-1
    L1 = np.fft.fftshift(np.fft.fft(R(rcf, ls+32, ls+95))); L2 = np.fft.fftshift(np.fft.fft(R(rcf, ls+96, ls+159)))
    H = np.zeros(64, complex); H[a] = (L1[a]+L2[a])/P['L'][a]/2
    di = P['data_idx']-1; pi_ = P['pilot_idx']-1
    pt = np.zeros((48, ns), complex)
    for k in range(ns):
        ss = ds+k*80
        Y = np.fft.fftshift(np.fft.fft(R(rcf, ss+16, ss+79)))
        eq = Y[di]/H[di]; cpe = np.angle(np.sum(Y[pi_]/H[pi_]*P['pilot_seq']))
        pt[:, k] = eq*np.exp(-1j*cpe)
    return qamdemod(pt.T.ravel(), P['M']), pt, ce

def process(rec, P, mode):
    r = rec['rx']; trig = True
    if mode == 'practical':
        if rec['g'] is None:
            trig = False; S = sync_checks(r, None, P)
        else:
            S = rx_sync(r, rec['g'], P)
    elif mode == 'full_search':
        S = rx_sync(r, None, P)
    else:
        S = sync_checks(r, rec['true_start'], P); S['sync_ok'] = S['in_buffer']
    F = dict(trigger_ok=trig, sync_ok=S['sync_ok'], decoded=False, n_err=0, n_bits=0, evm=np.nan, cfo=np.nan, sync_correct=np.nan, te=np.nan, snr_db=10*np.log10(S['snr_lin']) if S['snr_lin'] == S['snr_lin'] and S['snr_lin'] > 0 else np.nan)
    if rec.get('true_start') is not None and S['start'] is not None:
        te = S['start']-rec['true_start']
        sp = rec.get('copy_spacing', 0)
        if sp > 0:
            te = (te+sp/2) % sp-sp/2
        F['te'] = te; F['sync_correct'] = float(P['tol'][0] <= te <= P['tol'][1])
    if S['sync_ok']:
        b, pt, ce = demod(r, S['start'], P)
        F['decoded'] = True; F['n_bits'] = len(b); F['n_err'] = int(np.sum(b != rec['bits']))
        e = pt-rec['sym']; F['evm'] = np.sqrt(np.mean(abs(e)**2)/np.mean(abs(rec['sym'])**2)); F['cfo'] = ce
    F['frame_err'] = (not F['decoded']) or F['n_err'] > 0
    return F

def agg(Fs):
    n = len(Fs); nb = sum(f['n_bits'] for f in Fs); ne = sum(f['n_err'] for f in Fs)
    dec = [f for f in Fs if f['decoded']]
    return dict(n=n, trig_fail=sum(not f['trigger_ok'] for f in Fs), sync=np.mean([f['sync_ok'] for f in Fs]),
                sync_corr=np.nanmean([f['sync_correct'] for f in Fs]) if any(f['sync_correct'] == f['sync_correct'] for f in Fs) else np.nan,
                ber=ne/nb if nb else np.nan, fer=np.mean([f['frame_err'] for f in Fs]),
                evm=np.sqrt(np.mean([f['evm']**2 for f in dec])) if dec else np.nan,
                cfo=np.mean([f['cfo'] for f in dec]) if dec else np.nan,
                snr=np.nanmedian([f['snr_db'] for f in Fs]))

def ser_ber_theory(ebn0_db, M):
    k = np.log2(M); ebn0 = 10**(np.asarray(ebn0_db)/10)
    if M == 4:
        return 0.5*erfc(np.sqrt(ebn0))
    m = np.sqrt(M)
    return (4/k)*(1-1/m)*0.5*erfc(np.sqrt(3*k*ebn0/(M-1)/2))*1.0

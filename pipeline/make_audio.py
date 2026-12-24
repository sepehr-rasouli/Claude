"""All game audio is synthesised here; no recordings are used."""
import numpy as np, wave, os, subprocess
from scipy.signal import lfilter, butter, iirpeak, fftconvolve
from config import HERE
O = os.path.join(HERE, "..", "game", "audio"); SR = 22050; r = np.random.default_rng(3)
def save(n, x, g=.8): x = x / (np.abs(x).max() + 1e-9) * g; w = wave.open(f"{O}/{n}.wav", "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes()); w.close()
def loop(x, f=2000): t = np.linspace(0, 1, f); x = x.copy(); y = x[:-f]; y[:f] = y[:f] * np.sqrt(t) + x[-f:] * np.sqrt(1 - t); return y
def bp(x, lo, hi, o=2): b, a = butter(o, [lo / (SR / 2), min(hi / (SR / 2), .98)], "band"); return lfilter(b, a, x)
def lp(x, f, o=2): b, a = butter(o, f / (SR / 2)); return lfilter(b, a, x)
def res(x, fs): return sum(lfilter(*iirpeak(f / (SR / 2), q), x) * g for f, q, g in fs)
def engine(rpm, char, load):
    """4-cylinder firing train through exhaust/intake resonances with cycle-to-cycle irregularity."""
    cyc = int(round(SR * 120 / rpm)); n = 48; x = np.zeros(cyc * n); jit = [.10, .05, .03][char]; amp = 1 + r.normal(0, jit, (n, 4)); cylb = 1 + r.normal(0, [.16, .09, .05][char], 4)
    for c in range(n):
        for k in range(4):
            i = int((c + (k + r.normal(0, .004)) / 4) * cyc) % len(x); L = int(cyc * .22); t = np.arange(L) / L; p = np.exp(-t * (5 if load else 8)) * np.sin(np.pi * np.minimum(t * 5, 1)) * amp[c, k] * cylb[k]; idx = (i + np.arange(L)) % len(x); x[idx] += p + r.normal(0, .10 + .08 * load, L) * p
    y = np.tile(x - x.mean(), 3); f = [(118, 4, 1.), (236, 5, .8), (410, 5, .5), (900, 3, .28), (2100, 2, .13)] if char == 0 else [(92, 4, 1.), (185, 5, .9), (330, 5, .55), (720, 3, .25), (1600, 2, .10)] if char == 1 else [(74, 4, 1.1), (150, 5, .9), (290, 5, .5), (600, 3, .22), (1300, 2, .07)]
    y = res(y, f) + .16 * lp(y, 1800 if load else 900); t = np.arange(len(y)) / SR; y += .035 * np.std(y) * bp(r.normal(size=len(y)), 1800, 5200) * (1 + np.sin(2 * np.pi * rpm / 60 * 2 * t)); return y[len(x):2 * len(x)]
def ks(f, dur, bright=.5, dec=.996):
    n = int(SR / f); b = r.uniform(-1, 1, n); b = lp(b, 2500 + 4000 * bright); out = np.zeros(int(SR * dur)); buf = b.copy(); fr = SR / f - n
    a = np.zeros(1); den = np.zeros(n + 2); den[0] = 1; den[n] = -dec * (1 - .5 * (1 - bright) - fr * .3); den[n + 1] = -dec * (.5 * (1 - bright) + fr * .3); x = np.zeros(len(out)); x[:n] = b; return lfilter([1.], den, x)
def radio():
    """Original miniature in the spirit of dastgah-e Shur (neutral second), santur-like double courses."""
    D = 146.83; cents = [0, 150, 300, 500, 700, 800, 1000, 1200, 1350, 1500, 1700]; f = lambda d: D * 2 * 2 ** (cents[d] / 1200); bpm = 104; q = 60 / bpm / 2; L = 46.; out = np.zeros(int(SR * (L + 3))); m = 0.; motif = [[3, 2, 1, 0], [3, 4, 3, 2, 1, 2, 1, 0], [4, 5, 4, 3, 2, 3], [7, 6, 5, 4, 3, 4], [7, 8, 7, 6, 5, 4, 3, 2, 1, 0], [3, 3, 4, 3, 2, 1], [0, 2, 1, 0]]
    order = [0, 1, 2, 5, 1, 6, 2, 3, 4, 6, 3, 3, 4, 1, 5, 6]; i = 0
    def put(t, x, g): a = min(int(max(t, 0) * SR), len(out)); e = min(len(out), a + len(x)); out[a:e] += x[:e - a] * g
    while m < L - 1:
        for d in motif[order[i % len(order)]]:
            ln = [1, 1, 2, 1, .5, .5][r.integers(6)]; g = r.uniform(.6, 1.)
            for det in (.9985, 1.0015): put(m + r.normal(0, .006), ks(f(d) * det, 2.2, .75), g * .5)
            if ln >= 2:
                for k in range(1, 8): put(m + k * q / 4, ks(f(d), .8, .6), g * .22)
            m += ln * q
        put(m, ks(D, 2.8, .4), .7); m += q * 2; i += 1
    for b in np.arange(4 * q, L - .5, q):      # tombak-like pulse 6/8
        k = int(round(b / q)) % 6; t = np.arange(int(.18 * SR)) / SR
        if k in (0, 3): put(b, np.sin(2 * np.pi * (92 - 60 * t) * t) * np.exp(-t * 22), .8 if k == 0 else .5)
        elif r.random() < .8: put(b, bp(r.normal(size=len(t)), 900, 2600) * np.exp(-t * 60), .35)
    ir = r.normal(size=int(SR * 1.4)) * np.exp(-np.arange(int(SR * 1.4)) / SR * 4.2); wet = fftconvolve(out, lp(ir, 4200))[:len(out)]; out = out / np.abs(out).max() + .22 * wet / np.abs(wet).max(); save("_radio", out[:int(SR * L)], .85); subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", f"{O}/_radio.wav", "-c:a", "libvorbis", "-q:a", "3", f"{O}/radio.ogg"], check=True); os.remove(f"{O}/_radio.wav")
def main():
    os.makedirs(O, exist_ok=True)
    for c in range(3):
        for i, rpm in enumerate((900, 2000, 3500, 5200)): save(f"eng{c}_{i}", engine(rpm, c, True), .75)
    w = r.normal(size=SR * 5); t = np.arange(SR * 5) / SR; save("tyre", loop(lp(w, 420) + .25 * bp(w, 700, 1500)), .7); save("wind", loop(bp(w, 250, 1100) * (1 + .3 * np.sin(2 * np.pi * .4 * t) * np.sin(2 * np.pi * 1.1 * t))), .7)
    sk = bp(w, 850, 1250, 3) + .7 * res(w, [(980, 18, 1), (1430, 20, .7)]); save("skid", loop(sk), .7); drops = np.zeros(SR * 5)
    for i in r.integers(0, SR * 5 - 400, 2600): k = np.arange(300) / SR; drops[i:i+300] += np.exp(-k * r.uniform(300, 900)) * np.sin(2 * np.pi * r.uniform(900, 3600) * k) * r.uniform(.1, 1)
    save("rain", loop(drops * .8 + bp(w, 1500, 7000) * .12), .7); t = np.arange(int(SR * 1.0)) / SR
    for n, fs in (("horn0", (415, 520)), ("horn1", (350, 440)), ("horn2", (470, 588))): x = sum(np.tanh(3 * np.sin(2 * np.pi * np.round(f) * t)) for f in fs); save(n, lp(res(x, [(600, 2, .6), (1400, 2, .8), (2600, 3, .5)]) + .3 * x, 5000), .8)
    k = np.arange(int(.05 * SR)) / SR; save("tick", np.exp(-k * 260) * np.sin(2 * np.pi * 2300 * k) + .5 * np.exp(-k * 120) * np.sin(2 * np.pi * 700 * k), .6); k = np.arange(int(.5 * SR)) / SR; save("crash", (r.normal(size=len(k)) * np.exp(-k * 13) + 1.5 * np.sin(2 * np.pi * 75 * k) * np.exp(-k * 11) + bp(r.normal(size=len(k)), 1500, 4500) * np.exp(-k * 7) * .5), .9)
    n = SR * 12; w = r.normal(size=n); t = np.arange(n) / SR; am = lp(w, 260) * 1.2 + bp(r.normal(size=n), 300, 900) * .22 * (1 + .5 * np.sin(2 * np.pi * .13 * t))
    for _ in range(9): i = r.integers(SR, n - SR); L = int(r.uniform(.12, .5) * SR); h = np.arange(L) / SR; f = r.uniform(380, 520); am[i:i+L] += .10 * np.std(am) * lp(np.tanh(2 * np.sin(2 * np.pi * f * h)) + np.tanh(2 * np.sin(2 * np.pi * f * 1.25 * h)), 1500) * np.hanning(L) ** .3 * r.uniform(.5, 1.6)
    save("city", loop(am, 8000), .7); wp = np.zeros(int(SR * .95)); L = len(wp); k = np.arange(L) / SR; wp = bp(r.normal(size=L), 200, 900) * np.sin(np.pi * k / .95) ** 2; save("wiper", wp, .4); radio()
main()

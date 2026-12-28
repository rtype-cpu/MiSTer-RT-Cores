"""compare_sound.py core.s16 mame.wav [out.png]: the same POKEY writes at the same clock in both (test_replay.sh).
One gain for the whole run is fitted, then loudness over time and the spectrum are compared."""
import sys, wave, numpy as np
a = np.fromfile(sys.argv[1], np.int16).astype(float)
w = wave.open(sys.argv[2]); b = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels())[:, 0].astype(float); R = w.getframerate()
print('core: samples', len(a), 'peak', abs(a).max(), ' MAME: rate', R, 'samples', len(b), 'peak', abs(b).max())
n = min(len(a), len(b)); W = R // 20
env = lambda x: np.sqrt(np.array([((q := x[i:i + W]) - q.mean()) @ (q - q.mean()) / W for i in range(0, len(x) - W, W)]))
ea, eb = env(a), env(b); best = max(range(-10, 11), key=lambda s: np.corrcoef(*((ea[max(0, s):], eb[max(0, -s):]) if len(ea[max(0, s):]) == len(eb[max(0, -s):]) else (lambda p, q: (p[:min(len(p), len(q))], q[:min(len(p), len(q))]))(ea[max(0, s):], eb[max(0, -s):])))[0, 1])
if best > 0: a = a[best * W:]
else: b = b[-best * W:]
# fine shift with the loudest second
n = min(len(a), len(b)); k = int(np.argmax(env(a[:n])[:-40])) * W; k = min(max(k, R), n - 2 * R); f = lambda x: np.fft.rfft(x - x.mean(), 2 * R)
c = np.fft.irfft(f(a[k:k + R]) * np.conj(f(b[k:k + R]))); s = int(np.argmax(abs(c))); s = s - 2 * R if s > R else s
print('coarse shift', best * W / R * 1000, 'ms, fine', s, 'samples, correlation there', round(float(c[s] / np.sqrt(((a[k:k + R] - a[k:k + R].mean()) ** 2).sum() * ((b[k:k + R] - b[k:k + R].mean()) ** 2).sum())), 3))
a, b = (a[s:], b) if s > 0 else (a, b[-s:]); n = min(len(a), len(b)); a, b = a[:n], b[:n]
ea, eb = env(a), env(b); on = eb > eb.max() * 0.02; g = np.exp(np.mean(np.log(np.maximum(ea[on], 1) / eb[on]))); db = 20 * np.log10(np.maximum(ea[on], 1) / eb[on] / g)
print('seconds', round(n / R, 1), 'parts of 50 ms with sound', int(on.sum()), 'gain core/MAME', round(20 * np.log10(g), 2), 'dB; loudness: correlation', round(np.corrcoef(ea, eb)[0, 1], 4), 'difference median', round(float(np.median(abs(db))), 2), 'dB, 95% within', round(float(np.percentile(abs(db), 95)), 2), 'dB; silent in one only', int(((ea / g > eb.max() * .02) != on).sum()))
N = 4096; h = np.hanning(N); P = lambda x: np.mean([abs(np.fft.rfft(h * x[i:i + N])) ** 2 for i in range(0, n - N, N // 2)], 0); pa, pb = P(a), P(b); fr = np.arange(N // 2 + 1) * R / N
e = [40, 80, 160, 315, 630, 1250, 2500, 5000, 10000, 20000]
for lo, hi in zip(e, e[1:]): m = (fr >= lo) & (fr < hi); print('  %5d-%5d Hz: core %6.1f dB, MAME %6.1f dB of its total, difference %+.1f' % (lo, hi, *(10 * np.log10(p[m].sum() / p[fr >= 40].sum()) for p in (pa, pb)), 10 * np.log10(pa[m].sum() / pa[fr >= 40].sum() / (pb[m].sum() / pb[fr >= 40].sum()))))
T = [i for i in range(0, n - N, N) if eb[min(i // W, len(eb) - 1)] > eb.max() * .05]; hit = tot = 0
for i in T:
    x, y = (abs(np.fft.rfft(h * (z[i:i + N] - z[i:i + N].mean())))[4:] for z in (a, b)); tot += 1; hit += abs(int(x.argmax()) - int(y.argmax())) <= 1
print('strongest tone the same (within 12 Hz) in', hit, 'of', tot, 'parts of 85 ms')

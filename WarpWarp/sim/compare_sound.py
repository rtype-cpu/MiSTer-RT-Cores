#!/usr/bin/env python3
"""Compares the sound of tb (.s16, 48 kHz) with a MAME -wavwrite recording.

    compare_sound.py <tb.s16> <mame.wav> [first second, default 0] [seconds, default all]

Finds the time offset, then prints how well the waveforms agree (1 = same shape),
and for each separate sound its length, main frequency and decay time in both.
The music counter of the colour boards never restarts, so the same note can have
another phase in the two recordings: "spectrum" compares without the phase.
Needs numpy.
"""
import sys, wave
import numpy as np
R = 48000
AC = lambda x: x - np.convolve(np.pad(x, (480, 480), 'edge'), np.ones(961) / 961, 'valid')


def corr(a, b):
    d = np.sqrt((a * a).sum() * (b * b).sum())
    return (a * b).sum() / d if d else float('nan')


def pitch(x):
    s = np.abs(np.fft.rfft(x * np.hanning(len(x)), 1 << 18)); s[:200] = 0
    return np.argmax(s) * R / (1 << 18)


def spectrum(a, b):
    """agreement of the loudness per frequency band, 85 ms blocks"""
    def f(x):
        x = np.pad(x, (0, -len(x) % 4096)).reshape(-1, 4096) * np.hanning(4096)
        s = np.abs(np.fft.rfft(x))[:, 2:1024]
        return s + np.roll(s, 1, 1) + np.roll(s, -1, 1)
    return corr(f(a), f(b))


def decay(x):
    """time constant in ms from the level of 10 ms blocks"""
    n = len(x) // 480; e = np.sqrt((x[:n * 480].reshape(n, 480) ** 2).mean(1)); k = e > e.max() * 0.08
    if k.sum() < 4: return float('nan')
    s = np.polyfit(np.arange(n)[k] * 10, np.log(e[k]), 1)[0]
    return -1 / s if s < 0 else float('inf')


def main():
    a = np.fromfile(sys.argv[1], '<i2').astype(float)
    w = wave.open(sys.argv[2]); assert w.getframerate() == R and w.getsampwidth() == 2
    b = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
    t = float(sys.argv[3]) if len(sys.argv) > 3 else 0
    n = int(float(sys.argv[4]) * R) if len(sys.argv) > 4 else 10 ** 9
    a, b = a[int(t * R):int(t * R) + n], b[int(t * R):int(t * R) + n]
    n = min(len(a), len(b)); a, b = AC(a[:n]), AC(b[:n])
    if a.std() < 1 or b.std() < 1: print(f'silent: level tb {a.std():.1f}, mame {b.std():.1f}'); return
    N = 1 << (2 * n - 1).bit_length()
    c = np.fft.irfft(np.fft.rfft(b, N) * np.conj(np.fft.rfft(a, N)), N); c = np.concatenate([c[-9600:], c[:9600]])
    off = int(np.argmax(c)) - 9600
    x, y = (a[:n - off], b[off:]) if off >= 0 else (a[-off:], b[:n + off])
    print(f'{n / R:.1f} s, offset {off} samples, agreement {corr(x, y):.4f}, spectrum {spectrum(x, y):.4f}, level mame/tb {y.std() / x.std():.3f}')
    # separate sounds: louder than 3% after silence, or a jump in level
    m = len(x) // 480; e = np.sqrt((y[:m * 480].reshape(m, 480) ** 2).mean(1)); lim = e.max() * 0.06
    st = [i for i in range(1, m) if e[i] > lim and e[i] > 1.6 * e[i - 1] and (i < 3 or e[i - 1] < e.max())]
    st = [s for k, s in enumerate(st) if k == 0 or s - st[k - 1] > 3]
    print('  at s   length  Hz tb   Hz mame  decay ms tb / mame  agreement  spectrum')
    for k, s in enumerate(st):
        end = st[k + 1] if k + 1 < len(st) else m
        q = [i for i in range(s, end) if e[i] < e[s:end].max() * 0.03]; end = min(end, q[0] if q else end, s + 200)
        if end - s < 8: continue
        u, v = x[s * 480:end * 480], y[s * 480:end * 480]
        print(f'  {t + s / 100:6.2f} {(end - s) * 10:5d} ms {pitch(u):7.1f} {pitch(v):7.1f}   {decay(u):7.1f} / {decay(v):7.1f}   {corr(u, v):8.4f} {spectrum(u, v):8.4f}')


main()

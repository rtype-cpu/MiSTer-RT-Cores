"""Works out the colour circuit of sheet 8 and prints the tables of rtl/video_out.sv.

Shade (4 bits): open collector drivers with 1K to 5 V, 4.7K/10K/22K/39K into the
base of Q6 with 39K to ground. Q6 (PNP) holds VINT 0.65 V above it. VINT comes
from 5 V through 47 ohm, and every colour bit that is low takes current from it
through 1K. Each colour does the same with VINT instead of 5 V, and an NPN
follower takes 0.65 V off. White at full shade is 255."""
R = [39e3, 22e3, 10e3, 4.7e3]
VBE = 0.65
def ratio(n):
    g = sum(1 / (R[i] + 1e3) if n >> i & 1 else 1 / R[i] for i in range(4)) + 1 / 39e3
    return sum(1 / (R[i] + 1e3) for i in range(4) if n >> i & 1) / g
def vint(shade, low): return min(5 * ratio(shade) + VBE, 5 / (1 + 47 * low / 1e3))
TOP = vint(15, 0) * ratio(15) - VBE
def level(shade, low, n): return max(0, (vint(shade, low) * ratio(n) - VBE) / TOP * 255)
# Fixed point: level = (vint * ratio >> 12) - offset, both 10 bits
S = 255 / TOP
KV = 200                                  # vint 5 V = 1000
KR = S / KV * 4096                        # times ratio
if __name__ == '__main__':
    worst = 0
    for s in range(16):
        for l in range(13):
            for n in range(16):
                a = max(0, (round(vint(s, l) * KV) * round(ratio(n) * KR) - round(VBE * S * 4096) + 2048) >> 12)
                worst = max(worst, abs(min(a, 255) - level(s, l, n)))
    print('// largest error', round(worst, 2))
    print('ratio', ', '.join(f"11'd{round(ratio(n) * KR)}" for n in range(16)))
    print('offset', round(VBE * S * 4096) - 2048)
    for s in range(16):
        # vint = the smaller one of these
        print(f"shade {s}: {round((5 * ratio(s) + VBE) * KV)}")
    print('limit', ', '.join(f"10'd{round(5 / (1 + 47 * l / 1e3) * KV)}" for l in range(13)))

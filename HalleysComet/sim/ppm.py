"""ppm.py out.png columns a.ppm ...: pictures side by side, turned as on the monitor"""
import sys
from PIL import Image
f = sys.argv[3:]; c = int(sys.argv[2]); s = Image.new('RGB', (c * 246, (len(f) + c - 1) // c * 262))
for i, x in enumerate(f): s.paste(Image.open(x).rotate(-90, expand=True), (i % c * 246, i // c * 262))
s.save(sys.argv[1])

import numpy as np,sys,glob,os
R=sys.argv[1]; suf=sys.argv[2] if len(sys.argv)>2 else ''
f=lambda n:np.fromfile(f'work/{R}/{n}{suf}/run.ram',np.uint8).reshape(-1,0x8406)[:,4:0x404]
for s in ('speakres','stratvox','spacecho'):
    for d in (0x20,0x24,0x28,0x2C):
        a=f(f'y_{s}_{d:02X}'); print(s,f'attackers {d:02X}: 4124 at waves 2,3,4 =',[int(a[fr//20-1,0x124]) for fr in (920,1200,1500)],'wave',[int(a[fr//20-1,0x23]) for fr in (920,1200,1500)])
for d in (0x20,0x30):
    a=f(f'b_speakres_{d:02X}'); print('bonus',f'{d:02X} (4021 score, 4028 given, 4029 lives)',[(fr,hex(a[fr//20-1,0x21]),hex(a[fr//20-1,0x28]),int(a[fr//20-1,0x29])) for fr in (640,1080,1200,1500)])

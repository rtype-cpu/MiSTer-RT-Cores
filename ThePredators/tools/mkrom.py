# mkrom.py <folder with the unzipped set> <image>: the same layout as the .mra file
import sys
d=sys.argv[1]; R=lambda n:open(f'{d}/{n}','rb').read()
def il(*p): return bytes(b for t in zip(*p) for b in t)
o=il(R('u218.bin'),R('u219.bin'))+il(R('u220.bin'),R('u237.bin'))
o+=il(R('u201.bin'),R('u202.bin'),R('u221.bin'),R('u222.bin'))+il(R('u203.bin'),R('u204.bin'),R('u223.bin'),R('u224.bin'))
o+=R('u240.bin')+R('hawk_u84.bin')+R('hawk_u83.bin')+R('io_slave')+R('hawk_u4.bin')+R('hawk_u77.bin')+R('hawk_u78.bin')+bytes(0x1C0)
o+=R('u280.bin')+R('u281.bin')+R('u282.bin')+R('u283.bin')
assert len(o)==0x79C00
open(sys.argv[2],'wb').write(o)

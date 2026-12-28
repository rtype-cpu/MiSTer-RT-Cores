# mkrom_full.py mgolf.zip out.bin : the ROMs in the order of the MRA file
import sys,zipfile
z=zipfile.ZipFile(sys.argv[1])
open(sys.argv[2],'wb').write(b''.join(z.read(n) for n in '33496-01.e1 33497-01.j1 33498-01.c2 33499-01.k1 33500-01.e2 33501-01.m2 33502-01.j2 33503-01.k2 33524-01.h8 33525-01.f8 33526-01.f5 33527-01.e5'.split()))

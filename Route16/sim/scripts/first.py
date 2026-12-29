# first.py run: first access by time that differs, both processors, MAME time + 0.8 us = core time
import sys
i=sys.argv[1]
def L(f): return [(l.split()[0],l.split()[1],l.split()[2],float(l.split()[3])) for l in open(f) if len(l.split())==4 and l.split()[1][1] not in '26']
M,S=L(f'work/m/{i}/trace.log'),L(f'work/s/{i}/trace.log')
for c in 'AB':
    m=[x for x in M if x[0]==c]; s=[x for x in S if x[0]==c]; t0=max(m[0][3],s[0][3]-8e-7)+1e-5
    m=[x for x in m if x[3]>=t0]; s=[x for x in s if x[3]-8e-7>=t0-1e-7]
    for k,(x,y) in enumerate(zip(m,s)):
        if x[1:3]!=y[1:3] or abs(y[3]-x[3]-8e-7)>1e-7:
            print(c,'first difference after',k)
            for j in range(max(0,k-8),k+5): print('   ',m[j],s[j],'%.2f'%((s[j][3]-m[j][3])/4e-7))
            print('  others MAME',[z for z in M if z[0]!=c and abs(z[3]-x[3])<6e-6]); print('  others core',[z for z in S if z[0]!=c and abs(z[3]-y[3])<6e-6]); break
    else: print(c,'all equal',len(m),len(s))

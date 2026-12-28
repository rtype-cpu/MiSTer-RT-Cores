# resets.py <out> : every reset run: wrong program words, and does the game come up? (version picture, then 20 pictures with sprites, no halt, no watchdog)
import sys,glob,os,re
V={'gcpinbal':None,'pwrflip':None}; T={}
for d in sorted(glob.glob(sys.argv[1]+'/*/')):
    n=os.path.basename(d[:-1]); g,k,s=n.split('_'); L=[l.split() for l in open(d+'frames.txt')]; log=open(d[:-1]+'.log').read()
    r=re.search(r'reset frame (\d+).*length (\d+) program read under way (\d+)',open(d+'reset.txt').read()); f=int(r[1])
    m=re.search(r'program words (\d+), wrong (\d+)',log); A=[x for x in L if int(x[0])>f+1]
    run=best=0; still=None
    for i,x in enumerate(A):                               # the longest unchanging picture that isn't black = the version text
        run=run+1 if i and x[2]==A[i-1][2] and x[2]!='00000000' else 1
        if run>best: best=run; still=int(x[0]); crc=x[2]
    sp=sum(int(x[4])>0 for x in A if int(x[0])>still); bad=sum(x[10]!='0' or x[12]!='0' for x in L); late=sum(x[6]!='0' for x in L)
    up=best>=60 and sp>=20 and not bad and log.rstrip().endswith('ok')
    t=T.setdefault((g,k),[0]*7); t[0]+=1; t[1]+=up; t[2]+=int(m[1]); t[3]+=int(m[2]); t[4]+=f<205; t[5]+=int(r[3])>0; t[6]+=late>0
    print(n,'reset at',f,'length',r[2],'read under way',r[3],'| version text',best,'pictures',crc,'| then',sp,'with sprites |','up' if up else 'NOT UP','| words',m[1],'wrong',m[2],'| late',late)
for k,t in T.items(): print(*k,': resets %d, game came up %d, program words %d, wrong %d, resets in the start-up %d, with a program read under way %d, runs with a late picture fetch %d'%tuple(t))

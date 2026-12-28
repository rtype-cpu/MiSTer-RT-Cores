# every course drawn in every run: course number, the program's random byte for it (00DB), the picture without ball, block and texts
import gzip,sys,glob,os,collections,hashlib
maps=collections.defaultdict(collections.Counter); tot=collections.Counter(); first={}; seq={}; ex={}
for f in sorted(glob.glob(sys.argv[1]+'/*ram.gz')):
    n=os.path.basename(f); who='MAME' if 'mame_ram' in n else 'core'; b=gzip.open(f).read(); N=len(b)//1024; old=None; i=0; L=[]
    while i<N-12:
        r=b[i*1024:i*1024+1024]; k=(r[0x3d8],r[0x3db])
        if k!=old:
            r=b[(i+10)*1024:(i+10)*1024+1024]
            if (r[0x3d8],r[0x3db])!=k or i<20: i+=1; continue
            old=k; m=bytearray(r[:0x380])
            for x in range(len(m)):
                if (x&31)<2 or (x&31)>29: m[x]=0            # text columns
                if 0x90<=(m[x]&0x7f|0x80)<=0x9f and m[x]&0x80: m[x]=0x98
            L.append((i,)+k); ex.setdefault((k[0],k[1]&3),[]).append((n,i,bytes(m))); maps[(k[0],k[1]&3)][(who,hashlib.md5(m).hexdigest()[:6])]+=1; tot[who]+=1
        i+=1
    seq[n]=L
print('courses drawn',dict(tot))
for c in range(16):
    print('course %2d '%(c+1),' | '.join('%d: %s'%(z,' '.join('%s %s x%d'%(w,h,q) for (w,h),q in sorted(maps[(c,z)].items()))) for z in range(4)))
import pickle; pickle.dump((ex,seq),open('ana.pkl','wb'))
for n in sorted(seq):
    if 'demo' in n or 'f_l' in n: print(n,[(i,c+1,'%02x'%d) for i,c,d in seq[n][:6]])

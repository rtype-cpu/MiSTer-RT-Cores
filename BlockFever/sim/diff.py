import sys
R=1040;a=open(sys.argv[1],'rb').read();b=open(sys.argv[2],'rb').read()
for n in range(int(sys.argv[3]),int(sys.argv[4])):
    x=a[n*R:n*R+R];y=b[n*R:n*R+R]
    d=[i for i in range(8,R) if x[i]!=y[i]]
    print(n,'in',x[:5].hex(),y[:5].hex(),len(d),' '.join('%04x:%02x/%02x'%((0x8000+i-8) if i<16 else 0x1000+i-16 if i<528 else 0x2000+i-528,x[i],y[i]) for i in d[:12]))

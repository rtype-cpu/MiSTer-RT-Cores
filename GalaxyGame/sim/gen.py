import random,sys
# gen.py <seed> <passes>: inputs per pass
seed,N=int(sys.argv[1]),int(sys.argv[2]); r=random.Random(seed)
SW=[0x8000,0x4000,0x0080,0x0040]
sw=sum(b for i,b in enumerate(SW) if (seed>>i)&1)
p=0; coin=0; sr=sw; out={}
def put(): out[p]=(sr,coin)
put(); p=5
while p<N:
    # coins: both sides, or one side only
    for k in range(r.randint(1,4)):
        coin=r.choice([1,2,0x100,0x200,0x101,0x202,3]); put(); p+=r.choice([1,6,30,120]); coin=0; put(); p+=r.randint(1,9)
    if r.random()<.3: # turn the switches in the setup menu
        for k in range(3): sw^=r.choice(SW); sr=sw; put(); p+=r.randint(1,9)
    sr=sw|r.choice([1,2,8,0x10,0x20,0x100,0x200,0x800,0x1000,0x2000]); put(); p+=r.randint(1,4); sr=sw; put()
    if r.random()<.15: p+=r.randint(5,60); sw^=r.choice(SW); sr=sw; put(); p+=5; continue   # cancels the countdown
    end=p+r.randint(1500,3500)
    a=b=0
    while p<end:
        if r.random()<.5: a=r.choice([0,1,2,8,8,9,10,0x20,0x28,0x29,0x2a,0x10 if r.random()<.3 else 0,0x18 if r.random()<.3 else 1])
        else: b=r.choice([0,1,2,8,8,9,10,0x20,0x28,0x29,0x2a,0x10 if r.random()<.3 else 0,0x1b if r.random()<.2 else 2])
        if r.random()<.05: coin=r.choice([1,2,0x100,0x200])
        sr=sw|a<<8|b; put(); p+=r.randint(1,40); coin=0
        if r.random()<.004: sw^=r.choice(SW)
    sr=sw; put(); p+=r.randint(1,40)
for k in sorted(out): print(k,*out[k])

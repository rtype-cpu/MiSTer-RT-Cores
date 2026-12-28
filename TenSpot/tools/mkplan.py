"""makes the cab input script: play/plan.txt for the simulation (pictures) and out/plan_script.txt for PLAN.txt (seconds)"""
B=dict(Right=1,Left=2,Down=4,Up=8,Fire=16,Start1=64,Coin1=256,Coin2=512,Next=1024)
E=[]  # start, length, button
for i in range(9): E.append((10+6*i,.2,'Next'))
E+=[(64,.1,'Coin1'),(66,.5,'Coin2'),(68.5,2,'Coin1'),(74,.2,'Start1')]
E+=[(77,.8,'Right'),(78,.1,'Fire'),(79,.1,'Fire'),(80,.8,'Left'),(81,.1,'Fire'),(83,.1,'Fire'),(85,.1,'Fire')]
E+=[(125,.2,'Next'),(131,.2,'Next'),(138,.2,'Start1')]
t=146
while t<196:
    E+=[(t,.7,'Right'),(t+.3,.1,'Fire'),(t+1,.1,'Fire'),(t+1.6,1.3,'Left'),(t+2,.1,'Fire'),(t+2.8,.1,'Fire'),(t+3.3,.6,'Right'),(t+4,.1,'Fire')]; t+=5
ev=[]
for s,l,b in E: ev+=[(s,B[b]),(s+l,-B[b])]
ev.sort(); j=0; o=[]
for s,d in ev: j+=d; o.append(f'{round(s*60.606)} joy {j:#x}')
open('play/plan.txt','w').write('\n'.join(o)+'\n')
with open('out/plan_script.txt','w') as f:
    for s,l,b in E: f.write(f'  {s:6.1f}  {b:6s} {l:.1f} s\n')
print(len(E),ev[-1])

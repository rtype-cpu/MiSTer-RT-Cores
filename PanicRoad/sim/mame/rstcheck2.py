"""rstcheck2.py : the order of the values of d80a without repeats after each reset, against a start from switching on (runs bdem and brst of extra.sh)"""
def seg(n):
    o=[[]]
    for l in open("out/x/%s.log"%n):
        q=l.split()
        if len(q)<4: continue
        if q[1]=="reset": o.append([])
        elif q[1]=="reg" and q[2]=="d80a":
            if not o[-1] or o[-1][-1]!=q[3]: o[-1].append(q[3])
    return o
R=seg("bdem")[0]; S=seg("brst")[1:]
print("resets",len(S),"with the same order",sum(s==R[:len(s)] or s[:len(R)]==R for s in S))

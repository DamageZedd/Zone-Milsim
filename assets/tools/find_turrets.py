# Measures where the turrets sit on every weapon scope and prints the rows of zm_f05_turret_data.script
# python find_turrets.py C:/GAMMA "profile name"   (needs numpy; reads models only)
# minimal OGF reader: bones+bind (from IK data), submeshes with verts (bind pose model space)
import struct
import numpy as np
def chunks(d,b=0,e=None):
    e=len(d) if e is None else e; r=[]
    while b+8<=e:
        t,s=struct.unpack_from("<II",d,b); b+=8
        if t&0x80000000: raise ValueError("compressed")
        r.append((t,b,b+s)); b+=s
    return r
def zs(d,i): e=d.index(b"\0",i); return d[i:e].decode("latin1"),e+1
def load(p):
    d=open(p,"rb").read(); o={"bones":[],"meshes":[]}
    for t,a,b in chunks(d):
        if t==13:
            n,=struct.unpack_from("<I",d,a); j=a+4
            for _ in range(n):
                nm,j=zs(d,j); pa,j=zs(d,j); j+=60; o["bones"].append((nm.lower(),pa.lower()))
        if t==9:
            for _,x,y in chunks(d,a,b):
                m={}
                for t2,x2,y2 in chunks(d,x,y):
                    if t2==2: m["tex"],q=zs(d,x2); m["sh"],q=zs(d,q)
                    if t2==3:
                        f,n=struct.unpack_from("<II",d,x2); q=x2+8; V=[]
                        st={0x12071980:60,1:60,0x240e3300:64,2:64,3:70,4:76}[f]
                        raw=np.frombuffer(d,np.uint8,n*st,q).reshape(n,st); po=0 if st==60 else {64:4,70:6,76:8}[st]
                        V=np.zeros((n,4)); V[:,:3]=raw[:,po:po+12].copy().view("<f4"); V[:,3]=raw[:,56:60].copy().view("<u4")[:,0] if st==60 else raw[:,0:2].copy().view("<u2")[:,0]
                        m["v"]=V
                    if t2==4:
                        n,=struct.unpack_from("<I",d,x2); m["i"]=struct.unpack_from("<%dH"%n,d,x2+4)
                o["meshes"].append(m)
    return o
import os,struct,json,sys,collections,math
import numpy as np
GAMMA=sys.argv[1] if len(sys.argv)>1 else "C:/GAMMA"; PROFILE=sys.argv[2] if len(sys.argv)>2 else "G.A.M.M.A"
base=GAMMA+"/mods"; ml=[l.strip()[1:] for l in open(GAMMA+"/profiles/"+PROFILE+"/modlist.txt",encoding="utf-8",errors="ignore") if l.startswith("+")]
def index():
    ix={}
    for m in ml:
        r=os.path.join(base,m,"gamedata","meshes")
        for root,_,fs in os.walk(r):
            for f in fs:
                if f.lower().endswith("_hud.ogf"): ix.setdefault(os.path.relpath(os.path.join(root,f),r).lower().replace("/","\\"),os.path.join(root,f))
    return ix
def binds(p,bones):
    d=open(p,"rb").read(); out=[]
    for t,a,b in chunks(d):
        if t==16:
            j=a
            for _ in bones:
                ver,=struct.unpack_from("<I",d,j); j+=4; _,j=zs(d,j); j+=112; j+=4+48+8+4+8+(4 if ver>0 else 0)
                out.append(struct.unpack_from("<6f",d,j)); j+=24+16
    return out
def mat(r,t):  # xray setXYZi
    x,y,z=r; ch,sh,cp,sp,cb,sb=math.cos(-y),math.sin(-y),math.cos(-x),math.sin(-x),math.cos(-z),math.sin(-z)
    cc,cs,sc,ss=ch*cb,ch*sb,sh*cb,sh*sb
    M=np.eye(4); M[0,:3]=[cc-sp*ss,-cp*sb,sp*cs+sc]; M[1,:3]=[sp*sc+cs,cp*cb,ss-sp*cc]; M[2,:3]=[-cp*sh,sp,cp*ch]; M[3,:3]=t
    return M   # row vectors
def world(bones,b):
    ix={n:i for i,(n,_) in enumerate(bones)}; W=[None]*len(bones)
    def g(i):
        if W[i] is None:
            m=mat(b[i][:3],b[i][3:]); pa=bones[i][1]; W[i]=m@g(ix[pa]) if pa in ix else m
        return W[i]
    for i in range(len(bones)): g(i)
    return W
def sample(P,I):
    T=P[np.array(I).reshape(-1,3)]; a,b,c=T[:,0],T[:,1],T[:,2]; out=[P]
    L=np.maximum(np.linalg.norm(b-a,axis=1),np.linalg.norm(c-a,axis=1)); n=np.clip(np.ceil(L/0.002),1,12).astype(int)
    for k in range(2,13):
        s=n==k
        if not s.any(): continue
        for u in range(k+1):
            for v in range(k+1-u): out.append(a[s]+(b-a)[s]*u/k+(c-a)[s]*v/k)
    return np.concatenate(out)
def close(a,n=8):
    p=np.pad(a,n); d=np.array([p[max(0,i-n//2):i+n//2+1].max() for i in range(len(p))]); e=np.array([d[max(0,i-n//2):i+n//2+1].min() for i in range(len(d))]); return e[n:-n]
def runs(a,z,z0):  # every protrusion, plain and with small gaps closed
    out=[]
    for A in (np.maximum(a,0),close(np.maximum(a,0))):
        for thr in (.003,.006):
            i=0
            while i<len(A):
                if A[i]>thr:
                    j=i
                    while j+1<len(A) and A[j+1]>thr: j+=1
                    w=z[j]-z[i]+0.002
                    if 0.010<w<0.042 and z[i]>z0+0.02: out.append((A[i:j+1].max(),(z[i]+z[j])/2,w))
                    i=j+1
                else: i+=1
    return out
def find(p):
    o=load(p); bones=o["bones"]; W=world(bones,binds(p,bones)); names=[b[0] for b in bones]
    ret=[m for m in o["meshes"] if "v" in m and "reticle" in m["tex"]]
    if ret: v=ret[0]["v"][:,:3]; c=(v.min(0)+v.max(0))/2; bi=0
    elif "lens" in names: c=W[names.index("lens")][3,:3]; bi=names.index("lens")
    else: return "nolens",None
    pts=[]
    par=None; cnt=collections.Counter()
    for m in o["meshes"]:
        if "v" not in m or "i" not in m or "reticle" in m["tex"] or m["tex"].lower() in("none","") or "lens" in m["tex"].lower(): continue
        P=m["v"][:,:3]
        near=(abs(P[:,0]-c[0])<.045)&(abs(P[:,1]-c[1])<.05)&(P[:,2]>c[2]-.05)&(P[:,2]<c[2]+.3)
        if near.sum()<30 or (P[:,1].max()-c[1])<0.008: continue
        for q in m["v"][near,3].astype(int): cnt[int(q)]+=1
        I=np.array(m["i"]).reshape(-1,3); I=I[near[I].any(1)]; S=sample(P,I); pts.append(S[(abs(S[:,0]-c[0])<.05)&(S[:,1]>c[1]-.03)&(S[:,1]<c[1]+.06)&(S[:,2]>c[2]-.01)&(S[:,2]<c[2]+.3)])
    if not pts: return "nomesh",None
    S=np.concatenate(pts)-c; z=np.arange(0,.3,.002); bi=np.clip((S[:,2]/.002).astype(int),0,149); k=len(z)
    def prof(sel,val):
        a=np.zeros(k); np.maximum.at(a,bi[sel],val[sel]); return a
    x,y=S[:,0],S[:,1]
    d1,d2=(x+y)*.7071,(y-x)*.7071
    n=.007
    top=prof(abs(x)<n,y); rt=prof(abs(y)<n,x); lf=prof(abs(y)<n,-x); q1=prof(abs(d2)<n,d1); q2=prof(abs(d1)<n,d2)
    r=np.minimum(q1,q2); r[r==0]=np.median(r[r>0]) if (r>0).any() else .015
    tube=np.median(r)
    lim=np.minimum(r,tube*1.6); E=runs(np.where(r<.06,top-lim,0),z,0); Rr=runs(rt-lim,z,0); Ll=runs(lf-lim,z,0)
    e=None; side={}
    best=0
    for q in E:
        for k_,lst in (("w",Rr),("l",Ll)):
            for s_ in lst:
                if abs(s_[1]-q[1])<.010:
                    sc=min(q[0],.025)+min(s_[0],.025)+(.004 if k_=="w" else 0)-abs(q[2]-s_[2])*.3-abs(s_[1]-q[1])*.3
                    if sc>best: best=sc; e=q; side={k_:s_}
    res={}
    bone=cnt.most_common(1)[0][0]; inv=np.linalg.inv(W[bone])
    def put(key,b,ax,prof_):
        h,zc,w=b; s=abs(z-zc)<=w/2; H=prof_[s].max(); base_=tube
        a=np.array([0,0,zc]); a=a+np.array(ax)*base_; res["c"]=[round(float(t),4) for t in (np.append(c,1)@inv)[:3]]; res["t"]=round(float(tube),4); res[key]=dict(p=[round(float(t),4) for t in ((np.append(a+c,1)@inv)[:3])],r=round(w/2,4),h=round(float(H-base_),4))
    if e: put("e",e,(0,1,0),top)
    for key,pf,ax in(("w",rt,(1,0,0)),("l",lf,(-1,0,0))):
        if key in side: put(key,side[key],ax,pf)
    return names[bone],res

def job(a):
    try: return a[0],find(a[1])
    except Exception: return a[0],None
if __name__=="__main__":
    from multiprocessing import Pool
    with Pool(5) as p: R=p.map(job,sorted(index().items()),chunksize=16)
    for k,v in R:
        if not v or not v[1] or "e" not in v[1]: continue
        b,r=v; s="w" if "w" in r else "l" if "l" in r else None
        if not s: continue
        e,w=r["e"],r[s]
        if not all(.003<=q["h"]<=.045 and .005<=q["r"]<=.022 for q in(e,w)): continue
        d=[x-y for x,y in zip(e["p"],w["p"])]; q=-1 if s=="w" else 1
        if d[1]<.008 or d[0]*q<.008 or abs(abs(d[0])-abs(d[1]))>.002: continue   # bone axes are not the model's
        n=[*e["p"],e["r"],e["h"],*w["p"],w["r"],w["h"]]
        print('\t["%s"] = "%s %s %s",'%(k[:-8].replace("\\","/"),b,"R" if s=="w" else "L"," ".join("%g"%round(float(x),4) for x in n)))

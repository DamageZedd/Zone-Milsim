"""Walk map, spawn file and small files of the Boot Camp level. Run in the work folder after camp.py: python pack.py
The work folder needs, unpacked from the player's own game: fs/levels/fake_start, sp/spawns/all.spawn.
Test only for now: the player's entry is taken from that all.spawn, so its output must not be shipped until it is written here."""
import struct,os,uuid,math


def ch(d,a=0,b=None):
    b=len(d) if b is None else b
    while a+8<=b:
        t,n=struct.unpack_from("<II",d,a); yield t,a+8,n; a+=8+n


def rd(f): return open(f,"rb").read()


C=.7; NONE=(1<<23)-1
def dec(b): v=int.from_bytes(b[:12],"little"); return [v>>23*i&NONE for i in range(4)],b[12:18].hex(),int.from_bytes(b[18:21],"little"),struct.unpack_from("<H",b,21)[0]
def test():
    d=rd("fs/levels/fake_start/level.ai"); n=struct.unpack_from("<I",d,4)[0]; box=struct.unpack_from("<6f",d,16); N=[dec(d[56+23*i:79+23*i]) for i in range(n)]
    row=int((box[5]-box[2])/C+1.5); X=[q[2] for q in N]; print("row",row,"sorted",X==sorted(X),"max",max(X)); from collections import Counter
    print("link steps",[Counter(N[l[k]][2]-x for l,_,x,_ in N if l[k]<n).most_common(2) for k in range(4)],"cover/plane",Counter(q[1] for q in N).most_common(3), "light bits",set(int.from_bytes(d[56+23*i:68+23*i],"little")>>92 for i in range(n)))
def node(links,x,y,plane=b"\x7b\x00"): return (sum(l<<23*i for i,l in enumerate(links))|15<<92).to_bytes(12,"little")+b"\xff"*4+plane+x.to_bytes(3,"little")+struct.pack("<H",y)
def walk(rects,blocks,box):
    """rects = walkable areas x0,z0,x1,z1 ; blocks = holes. Flat ground at 0."""
    row=int((box[5]-box[2])/C+1.5); P={}; H=set()
    for a,b,c,e in blocks:
        for i in range(math.ceil((a-.35-box[0])/C),int((c+.35-box[0])/C)+1):
            for j in range(math.ceil((b-.35-box[2])/C),int((e+.35-box[2])/C)+1): H.add((i,j))
    for x0,z0,x1,z1 in rects:
        for i in range(math.ceil((x0-box[0])/C),int((x1-box[0])/C)+1):
            for j in range(math.ceil((z0-box[2])/C),int((z1-box[2])/C)+1):
                x,z=box[0]+i*C,box[2]+j*C
                if (i,j) not in H: P[(i,j)]=0
    K=sorted(P,key=lambda q:q[0]*row+q[1]); I={k:n for n,k in enumerate(K)}; cy=1.0
    y=round((0-box[1])/cy*65535); b=b"".join(node([I.get(q,NONE) for q in ((i-1,j),(i,j+1),(i+1,j),(i,j-1))],i*row+j,y) for i,j in K)
    g=uuid.uuid4().bytes; return struct.pack("<IIff6f",10,len(K),C,cy,*box)+g+b,g,I
chunk=lambda t,b: struct.pack("<II",t,len(b))+b
def spawn(name,sec,lid,gv,I,box,guid,start,ang):
    near=lambda x,z: I[min(I,key=lambda q:(box[0]+q[0]*C-x)**2+(box[2]+q[1]*C-z)**2)]
    off=(5000.,0.,5000.); gg=uuid.uuid4().bytes; V=E=D=b""; n=len(gv); eo=n*42; do=eo+n*2*6
    for k,(x,z) in enumerate(gv):
        V+=struct.pack("<6fI4BIIBB",x,0,z,x+off[0],0,z+off[2],lid|near(x,z)<<8,0,0,0,0,eo+k*12,do+k*20,2,1)
        for m in ((k-1)%n,(k+1)%n): E+=struct.pack("<Hf",m,math.dist(gv[k],gv[m]))
        D+=struct.pack("<3fIf",x,0,z,near(x,z),0)
    inv={v:k for k,v in I.items()}; X=b""
    for v in range(len(I)):
        i,j=inv[v]; p=(box[0]+i*C,box[2]+j*C); q=min(range(n),key=lambda q:math.dist(gv[q],p)); X+=struct.pack("<Hf",q,math.dist(gv[q],p))
    cross=struct.pack("<III",10,len(I),n)+guid+gg+X
    G=struct.pack("<BHII",10,n,n*2,n)+gg+b"\x01"+name.encode()+b"\0"+struct.pack("<3fB",*off,lid)+sec.encode()+b"\0"+guid+V+E+D+struct.pack("<I",len(cross)+4)+cross
    d=rd("sp/spawns/all.spawn"); a,m=[(a,m) for t,a,m in ch(d) if t==1][0]; i=d.index(b"\x01\x00actor\x00fake_actor\x00",a)-2; L=struct.unpack_from("<H",d,i)[0]; A=bytearray(d[i+2:i+2+L]); u=i+2+L+8; U=d[u:u+struct.unpack_from("<I",d,u-4)[0]]
    p=len(b"\x01\x00actor\x00fake_actor\x00")+2; struct.pack_into("<6f",A,p,*start,0,ang,0)
    q=A.index(struct.pack("<HfII",5303,0,1,315)); struct.pack_into("<HfII",A,q,min(range(n),key=lambda k:math.dist(gv[k],(start[0],start[2]))),0,1,near(start[0],start[2])); struct.pack_into("<H",A,q-4,0)
    ent=chunk(0,chunk(0,struct.pack("<H",0))+chunk(1,chunk(0,struct.pack("<H",len(A))+A)+chunk(1,U)))
    return chunk(0,struct.pack("<I",10)+uuid.uuid4().bytes+gg+struct.pack("<II",1,1))+chunk(1,chunk(0,struct.pack("<I",1))+chunk(1,ent)+chunk(2,b""))+chunk(2,struct.pack("<I",0))+chunk(3,chunk(0,struct.pack("<I",0))+chunk(1,b""))+chunk(4,G)
if __name__=="__main__":
    test(); O="out/zm_bootcamp/"; W=lambda f,b: open(O+f,"wb").write(b); box=(-200.,-.5,-150.,1100.,20.,150.)
    B=[tuple(map(float,l.split())) for l in open("blocked.txt")]; ai,guid,I=walk([(-178,-116,-15,116),(-15,-80,30,80)],B,box); W("level.ai",ai)
    W("level.game",chunk(0x1000,b"")+chunk(0x2000,b"")); W("level.env_mod",chunk(0,b"\x16\0\0\0") if 0 else rd("fs/levels/fake_start/level.env_mod")); W("level.fog_vol",b"\3\0\0\0\0\0")
    W("level.ltx",b"[map_usage]\r\nver = 1.0\r\n\r\n[level_map]\r\nbound_rect = -420.0,-330.0,1280.0,330.0\r\ntexture = map\\map_fake_start\r\n\r\n[sub_level_map]\r\n")
    s=spawn("zm_bootcamp","zm_bootcamp",80,[(-80,-20),(-20,-60),(-20,60),(-80,70),(-150,0)],I,box,guid,(-66,.1,20),-math.pi/2); open("out/zm_bootcamp.spawn","wb").write(s)
    print("nodes",len(I),{f:os.path.getsize(O+f) for f in os.listdir(O)},"spawn",len(s))

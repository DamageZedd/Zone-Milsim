"""Walk map, spawn file and small files of the Boot Camp level. Run in the work folder after camp.py: python pack.py
Everything is written here; nothing is taken from the game's own files."""
import struct,os,uuid,math


def ch(d,a=0,b=None):
    b=len(d) if b is None else b
    while a+8<=b:
        t,n=struct.unpack_from("<II",d,a); yield t,a+8,n; a+=8+n


def rd(f): return open(f,"rb").read()


C=.7; NONE=(1<<23)-1
def dec(b): v=int.from_bytes(b[:12],"little"); return [v>>23*i&NONE for i in range(4)],b[12:18].hex(),int.from_bytes(b[18:21],"little"),struct.unpack_from("<H",b,21)[0]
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
def player(pos,yaw,gvid,lvid):
    """The player's entry and its first update, field by field in the order the engine reads them (the game's utils_stpk.script names them)."""
    z=lambda t: t.encode()+b"\0"; P=struct.pack; UNSET=-0x7fffffff
    state=P("<HfiiI",gvid,0,1,lvid,0xffffffbf)+z("\n[game_info]")+P("<ii",-1,-1)         # graph vertex, distance, control, walk map node, flags, logic, story ids
    state+=z("actors\\stalker_hero\\stalker_hero_1")+b"\0"                              # model
    state+=P("<3BfIIHQ",0,0,0,1.0,0,0,0xffff,0)                                         # team, squad, group, health, restrictors out and in, killer, time of death
    state+=P("<I",0)+z("")+P("<I",0)+z("actor")+P("<iii",-1,UNSET,UNSET)+z("")+b"\1\0"   # money, character, flags, profile, community, rank, reputation, name, body can be taken and is closed
    state+=z("$editor")+P("<BH",0,0xffff)+P("<H",0xffff)+P("<BH",0,1)                   # skeleton, holder, start position used, script marker
    entry=P("<H",1)+z("actor")+z("fake_actor")+P("<BB",0,0xfe)+P("<6f",*pos,0,yaw,0)+P("<4H",0,0xffff,0xffff,0xffff)
    entry+=P("<HHHHHHH",0x29,128,0xffff,12,0,0,len(state)+2)+state                      # flags, version, game type, script version, nothing more, spawn id, size
    first=P("<HfIB3f4f3B",0,1.0,0x43247ffe,0xc8,*pos,yaw,yaw,0,0,0,0,0)                  # health, time, flags, place, headings, team, squad, group
    first+=P("<HHfHffBH",0,0,0,0,0,0,0xfc,0)                                            # standing, speeding up, moving, radiation, no weapon in hand, nothing carried
    return entry,P("<H",len(first))+first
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
    k=min(range(n),key=lambda k:math.dist(gv[k],(start[0],start[2]))); A,U=player(start,ang,k,near(start[0],start[2]))
    ent=chunk(0,chunk(0,struct.pack("<H",0))+chunk(1,chunk(0,struct.pack("<H",len(A))+A)+chunk(1,U)))
    return chunk(0,struct.pack("<I",10)+uuid.uuid4().bytes+gg+struct.pack("<II",1,1))+chunk(1,chunk(0,struct.pack("<I",1))+chunk(1,ent)+chunk(2,b""))+chunk(2,struct.pack("<I",0))+chunk(3,chunk(0,struct.pack("<I",0))+chunk(1,b""))+chunk(4,G)
if __name__=="__main__":
    O="out/zm_bootcamp/"; W=lambda f,b: open(O+f,"wb").write(b); box=(-200.,-.5,-150.,1100.,20.,150.)
    B=[tuple(map(float,l.split())) for l in open("blocked.txt")]; ai,guid,I=walk([(-178,-116,-15,116),(-15,-80,30,80)],B,box); W("level.ai",ai)
    W("level.game",chunk(0x1000,b"")+chunk(0x2000,b"")); W("level.env_mod",chunk(0,b"\x17\0\0\0")); W("level.fog_vol",b"\3\0\0\0\0\0")
    W("level.ltx",b"[map_usage]\r\nver = 1.0\r\n\r\n[level_map]\r\nbound_rect = -420.0,-330.0,1280.0,330.0\r\ntexture = map\\map_fake_start\r\n\r\n[sub_level_map]\r\n")
    s=spawn("zm_bootcamp","zm_bootcamp",80,[(-80,-20),(-20,-60),(-20,60),(-80,70),(-150,0)],I,box,guid,(-66,.1,20),-math.pi/2); open("out/zm_bootcamp.spawn","wb").write(s)
    print("nodes",len(I),{f:os.path.getsize(O+f) for f in os.listdir(O)},"spawn",len(s))

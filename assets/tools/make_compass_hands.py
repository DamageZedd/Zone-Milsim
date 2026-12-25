# The hand that holds the compass of F31, and its motions. In two steps:
#   python assets/tools/make_compass_hands.py grip.json                                        (numpy, scipy: solves the grip)
#   blender -b --factory-startup -P assets/tools/make_compass_hands.py -- grip.json hands.ogf   (needs the add-on io_scene_xray)
# hands.ogf: any first-person hands of the game, only for the skeleton; nothing of it is kept.
# Grip after FM 3-25.26: thumb through the loop, index finger along the side, the others a base under the plate. The same
# in every motion; only the arm moves. Millimetres in the compass' frame: x right, y ahead, z up. The view is at the origin.
# Prints position and rotation of the compass in the hand for zm_f11_carry.DATA.zm_compass.
import json, os, sys
if "bpy" not in sys.modules:
    import numpy as np
    from scipy.optimize import least_squares
    def Rx(a): c,s=np.cos(a),np.sin(a); return np.array([(1,0,0),(0,c,-s),(0,s,c)])
    def Ry(a): c,s=np.cos(a),np.sin(a); return np.array([(c,0,s),(0,1,0),(-s,0,c)])
    def Rz(a): c,s=np.cos(a),np.sin(a); return np.array([(c,-s,0),(s,c,0),(0,0,1)])
    d=np.radians
    B=np.array([(0,1,0),(-1,0,0),(0,0,1)],float)
    base={'t':(-6,-17,12),'i':(-72,-18,5),'m':(-70,1,-2),'r':(-65,20,-1),'p':(-54,38,3)}
    L={'t':(45,28,27),'i':(37,24,24),'m':(42,28,25),'r':(39,28,25),'p':(36,17,22)}        # last: joint to the tip of the finger
    RAD={'t':(12,10,8.5),'i':(9.5,8.5,7.5),'m':(9.5,8.5,7.5),'r':(9,8,7.5),'p':(8.5,7.5,7)}
    T0=np.array([(.71,.33,-.62),(.7,-.35,.62),(-.01,-.88,-.48)]).T; u,_,v=np.linalg.svd(T0); T0=u@v
    def fk(x):
        O=x[:3]*10; R=Rx(x[3])@Rz(x[4])@Ry(0)@B@Rx(x[5]); out={}
        k=6
        for f in 'timrp':
            if f=='t': r=R@T0@Rx(x[k])@Ry(x[k+1])@Rz(x[k+2]); fl=x[k+3:k+5]; k+=5
            else: r=R@Rz(x[k])@Ry(x[k+1]); fl=x[k+2:k+4]; k+=4
            p=O+R@np.array(base[f],float); J=[p]; F=[r]
            for n in range(3):
                if n: r=r@Ry(fl[n-1]); F.append(r)
                p=p-r[:,0]*L[f][n]; J.append(p)
            out[f]=(J,F)
        return O,R,out
    def box(p,lo,hi):
        c=(np.array(lo)+hi)/2; h=(np.array(hi)-lo)/2; q=abs(p-c)-h; return np.linalg.norm(np.maximum(q,0))+min(q.max(),0)
    SOLID=[((-31,-31,0),(27,33,11)),((-13,-37,0),(13,-26,13)),((-31,33,-1),(27,92,12)),((-31,30,0),(27,48,70)),((-11,-56,12),(11,-33,42))]
    LOOP=[np.array(q,float) for q in ((13.6,-41,3),(14,-50,1.6),(12,-58.5,0),(5.6,-62.8,-1),(0,-63.4,-1.4),(-5.6,-62.8,-1),(-12,-58.5,0),(-14,-50,1.6),(-13.6,-41,3))]
    N=6+5+16
    def res(x):
        O,R,F=fk(x); r=[]
        for f,(J,fr) in F.items():
            for n in range(3):
                for t in (.15,.4,.65,.9) if n<2 else (.15,.4,.68):
                    p=J[n]+(J[n+1]-J[n])*t
                    for lo,hi in SOLID: r.append(3*max(0,RAD[f][n]-.7-box(p,lo,hi)))
                    if f=='t':
                        for q in LOOP: r.append(2*max(0,RAD[f][n]+.6-np.linalg.norm(p-q)))
        def pad(f,n=2,t=.6): J,fr=F[f]; return J[n]+(J[n+1]-J[n])*t+fr[n][:,2]*RAD[f][n]
        # palm must stay out of the case
        for h in ((-55,-10,20),(-55,10,18),(-50,30,18),(-20,-20,24),(-25,10,22),(-58,-25,14)):
            p=O+R@np.array(h,float)
            for lo,hi in SOLID[:3]: r.append(3*max(0,2-box(p,lo,hi)))
        # thumb: through the loop, its end on the rear block
        J,fr=F['t']; mid=J[2]+(J[3]-J[2])*.35; r+=list(1.0*(mid-np.array((0,-51,1)))); r+=list(.8*(J[3]-np.array((4,-45,17))))
        # index along the left side
        J,_=F['i']; r+=[.8*(J[1][0]+40),.8*(J[3][0]+40),.8*(J[2][2]-4),.8*(J[3][2]-6)]
        # the others carry the plate with their pads
        for f,(px,py) in {'m':(-10,24),'r':(9,20),'p':(24,8)}.items(): r+=list(np.array((.35,.35,1.2))*(pad(f)-np.array((px,py,0))))
        # limits and ease
        r+=list(.6*(x[3:6]-np.array((.35,0,0)))/.2); k=6; r+=list(x[k:k+3]/.35); r+=[3*max(0,-x[9]-.15),3*max(0,-x[10]-.2),6*max(0,x[9]-.9),6*max(0,x[10]-1.2)]; r+=[.4*(x[9]-x[10])]; k=11
        for f in 'imrp':
            ab,fl,a,b=x[k:k+4]; r+=[ab/.12,8*max(0,-fl-.35),8*max(0,-a+.05),8*max(0,-b+.05),8*max(0,fl-1.4),8*max(0,a-1.7),8*max(0,b-1.1),1.2*(b-.6*a)]; k+=4
        return np.array(r)
    x = np.zeros(N); x[:6] = (-2, -9, -4.5, .2, 0, 0); x[9:11] = .3; x[11:] = np.tile((0, .2, .5, .3), 4); best = least_squares(res, x, max_nfev=300)
    O, R, F = fk(best.x); print("cost", round(best.cost, 1), "(46 is good)"); json.dump({"O": O.tolist(), "R": R.tolist(), "F": {f: [m.tolist() for m in v[1]] for f, v in F.items()}}, open(sys.argv[1], "w")); sys.exit()

GRIP, HANDS = [os.path.abspath(a) for a in sys.argv[sys.argv.index("--") + 1:]]
import bpy
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.preferences.addon_enable(module="io_scene_xray")
R = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "00_Core", "gamedata", "meshes")).replace("\\", "/") + "/"
bpy.ops.xray_import.ogf(directory=os.path.dirname(HANDS), files=[{"name": os.path.basename(HANDS)}], import_motions=False)
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE"); bpy.context.view_layer.objects.active = arm; arm.select_set(True)
bpy.ops.xray_import.omf(directory=R + "anomaly_weapons/hud_hands_animation/", files=[{"name": "zm_hud_hands_kestrel.omf"}], import_motions=True, import_bone_parts=True)      # the right arm and the settings of the motions
import math
from mathutils import Matrix,Vector as V
import io_scene_xray.formats.motions.const as K
S=Matrix(((1,0,0,0),(0,0,1,0),(0,1,0,0),(0,0,0,1)))
def xr(h,p,b,pos):       # X-Ray HPB, degrees, metres -> matrix in Blender axes
    h,p,b=[math.radians(x) for x in (h,p,b)]; ch,sh,cp,sp,cb,sb=math.cos(h),math.sin(h),math.cos(p),math.sin(p),math.cos(b),math.sin(b)
    r=[[ch*cb-sp*sh*sb,-cp*sb,sp*ch*sb+sh*cb],[sp*sh*cb+ch*sb,cp*cb,sh*sb-sp*ch*cb],[-cp*sh,sp,cp*ch]]
    m=Matrix([[r[0][0],r[1][0],r[2][0],pos[0]],[r[0][1],r[1][1],r[2][1],pos[1]],[r[0][2],r[1][2],r[2][2],pos[2]],[0,0,0,1]]); return S@m@S
def bone(n): return arm.matrix_world@arm.pose.bones[n].matrix@K.MATRIX_BONE_INVERTED
def act(n,f=0):
    if not arm.animation_data: arm.animation_data_create()
    a=bpy.data.actions[n]; arm.animation_data.action=a
    if a.slots: arm.animation_data.action_slot=a.slots[0]
    bpy.context.scene.frame_set(f); bpy.context.view_layer.update()
g=json.load(open(GRIP)); act("zm_kestrel_prog"); pb=arm.pose.bones; MB=K.MATRIX_BONE_INVERTED.inverted()
rel={n:(bone(pb[n].parent.name).inverted()@bone(n)) for n in ("l_upperarm","l_forearm","l_forearm_twist","l_hand")}
FN={'t':("l_finger0","l_finger01","l_finger02"),**{f:tuple("bip01_l_finger%s%s"%(i+1,e) for e in ("","1","2")) for i,f in enumerate("imrp")}}
loc={n:(bone(pb[n].parent.name).inverted()@bone(n)).translation.copy() for f in FN.values() for n in f}
arm.animation_data.action=None; bpy.context.view_layer.update()
H=Matrix.Translation(V(g['O'])/1000)@Matrix(g['R']).to_4x4()                 # the hand in the compass
def setb(n,X): pb[n].matrix=arm.matrix_world.inverted()@X@MB; bpy.context.view_layer.update()
def pose(T,down):            # T: compass in the view; the forearm goes on from the hand, bent towards "down"
    h=T@H; x=(h.to_3x3().col[0].normalized()*.72+V(down).normalized()*.45).normalized()
    fr=h@rel["l_hand"].inverted(); q=fr.to_3x3().col[0].normalized().rotation_difference(x); r3=(q.to_matrix()@fr.to_3x3())
    fo=r3.to_4x4(); fo.translation=h.translation-r3@rel["l_hand"].translation
    up=fo@rel["l_forearm"].inverted(); cl=up@rel["l_upperarm"].inverted()
    setb("l_clavicle",cl); setb("l_upperarm",up); setb("l_forearm",fo); setb("l_forearm_twist",fo@rel["l_forearm_twist"]); setb("l_hand",h)
    for f,ns in FN.items():
        for i,n in enumerate(ns):
            m=T.to_3x3()@Matrix(g['F'][f][i]); X=m.to_4x4(); X.translation=(bone(pb[n].parent.name)@Matrix.Translation(loc[n])).translation; setb(n,X)
def tm(pos,tip,yaw=0,roll=0): return Matrix.Translation(V(pos)/1000)@Matrix.Rotation(math.radians(yaw),4,"Z")@Matrix.Rotation(math.radians(tip),4,"X")@Matrix.Rotation(math.radians(roll),4,"Y")
CHEST=(tm((-40,160,-43),46,0),(-.6,-.3,-.7),0,125); EYE=(tm((0,121,-36),1),(-.5,-.3,-.8),86,116)
OUT=R+"anomaly_weapons/hud_hands_animation/zm_hud_hands_compass.omf"
src=bpy.data.actions["zm_kestrel_prog"]; act("zm_kestrel_prog"); OTHER={b.name:b.matrix_basis.copy() for b in pb}; arm.animation_data.action=None
LEFT=[b.name for b in pb if b.name.startswith("l_") or "_l_" in b.name]
D={"chest":CHEST[0],"eye":EYE[0],"low":tm((-95,130,-330),80,12),"run":tm((-70,150,-120),60,14)}; DN=V((-.55,-.3,-.75))
def mix(a,b,k):
    qa,qb=a.to_quaternion(),b.to_quaternion(); m=qa.slerp(qb,k).to_matrix().to_4x4(); m.translation=a.translation.lerp(b.translation,k); return m
ease=lambda k:k*k*(3-2*k); out=lambda k:1-(1-k)**3; sn=lambda k:math.sin(2*math.pi*k)
def off(T,d,tip=0,roll=0): return Matrix.Translation(V(d)/1000)@T@Matrix.Rotation(math.radians(tip),4,"X")@Matrix.Rotation(math.radians(roll),4,"Y")
c,e,lo,ru=D["chest"],D["eye"],D["low"],D["run"]
M={"zm_compass_show":(26,"zm_kestrel_show",lambda k:mix(lo,c,out(k))),"zm_compass_hide":(20,"zm_kestrel_hide",lambda k:mix(c,lo,k*k)),
 "zm_compass_idle":(90,"zm_kestrel_idle",lambda k:off(c,(.4*sn(k),0,1.1*sn(k+.25)-1.1),.25*sn(k))),
 "zm_compass_walk":(32,"zm_kestrel_walk",lambda k:off(c,(3*sn(k),0,-2.5*abs(sn(k))),.8*sn(2*k),1.0*sn(k))),
 "zm_compass_sprint":(24,"zm_kestrel_sprint",lambda k:off(ru,(9*sn(k),6*sn(k+.25)-6,-9*abs(sn(k))),2*sn(2*k),4*sn(k))),
 "zm_compass_eye_in":(16,"zm_kestrel_zoom_in",lambda k:mix(c,e,ease(k))),"zm_compass_eye_out":(16,"zm_kestrel_zoom_out",lambda k:mix(e,c,ease(k))),
 "zm_compass_eye":(90,"zm_kestrel_zoom_idle",lambda k:off(e,(.25*sn(k),0,.3*sn(2*k)),.06*sn(k)))}
sc=bpy.context.scene; made=[]
for n,(N,tpl,f) in M.items():
    a=bpy.data.actions.new(n); t=bpy.data.actions[tpl]; a.use_fake_user=True
    for p in ("fps","flags","speed","accrue","falloff","power","bonestart_name","bonepart_name"):
        if hasattr(t.xray,p):
            try: setattr(a.xray,p,getattr(t.xray,p))
            except Exception as x: print("prop",p,x)
    for b in pb: b.rotation_mode="ZXY"
    poses=[]
    for i in range(N+1):
        arm.animation_data.action=None
        for b in pb:
            if b.name not in LEFT: b.matrix_basis=OTHER[b.name]
        pose(f(i/N),DN); poses.append({b.name:b.matrix_basis.copy() for b in pb})
    arm.animation_data.action=a
    for i,P in enumerate(poses):
        for b in pb: b.matrix_basis=P[b.name]; b.keyframe_insert("location",frame=i); b.keyframe_insert("rotation_euler",frame=i)
    print("MOTION",n,tuple(a.frame_range),"fps",a.xray.fps,"flags",a.xray.flags,"speed",a.xray.speed,a.xray.accrue,a.xray.falloff); made.append(a)
mc=arm.xray.motions_collection
while len(mc): mc.remove(0)
for a in made: mc.add().name=a.name
for x in list(bpy.data.actions):
    if x not in made: bpy.data.actions.remove(x)
print(bpy.ops.xray_export.omf_file(filepath=OUT,fmt_ver="cscop",export_mode="OVERWRITE",export_motions=True,export_bone_parts=True,high_quality=True),os.path.getsize(OUT))
g_=H.inverted(); s=S@g_@S; r=[[s[j][i] for j in range(3)] for i in range(3)]
print("GRIP pos",[round(s[i][3],6) for i in range(3)],"hpb",[round(math.degrees(x),3) for x in (math.atan2(-r[2][0],r[2][2]),math.asin(r[2][1]),math.atan2(-r[0][1],r[1][1]))])

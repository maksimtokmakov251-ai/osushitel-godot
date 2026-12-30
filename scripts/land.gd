extends Node3D
# Static scenery grouped by material and shape, including buildings and dock.
var groups := {}
var rng := RandomNumberGenerator.new()
const WOOD="905438"
const PALE="e5ba7b"
const BLUE="166789"
const RED="db5335"
const DARK="183747"
const GLASS="62d8db"
const GOLD="ffb632"
const WHITE="e7efec"
var visitors=[]
var birds=[]
var wheel:Node3D
var motor:Node3D

func piece(kind:String,col:String,p:Vector3,s:Vector3,rot:=Vector3.ZERO):
    var k=kind+col
    if not groups.has(k): groups[k]=[]
    groups[k].append(Transform3D(Basis.from_euler(rot)*Basis.from_scale(s),p))

func box(c,p,s,r:=Vector3.ZERO):
    piece("b",c,p,s,r)

func shape(k):
    if k=="b": return BoxMesh.new()
    if k=="s":
        var sphere=SphereMesh.new()
        sphere.radial_segments=8
        sphere.rings=4
        return sphere
    var m=CylinderMesh.new()
    m.height=1
    m.radial_segments=9
    m.bottom_radius=0.5
    m.top_radius=0.0 if k=="p" else 0.5
    return m

func material(c):
    var m=StandardMaterial3D.new()
    m.albedo_color=Color(c)
    m.roughness=0.86
    if c==GLASS or c==GOLD or c==WHITE:
        m.emission_enabled=true
        m.emission=m.albedo_color
        m.emission_energy_multiplier=0.13
    return m

func model(parent,kind,c,p,s):
    var obj=MeshInstance3D.new()
    obj.mesh=shape(kind)
    obj.material_override=material(c)
    parent.add_child(obj)
    obj.position=p
    obj.scale=s
    return obj

func flush():
    for k in groups:
        var mm=MultiMesh.new()
        mm.transform_format=MultiMesh.TRANSFORM_3D
        mm.mesh=shape(k[0])
        mm.instance_count=groups[k].size()
        for i in mm.instance_count: mm.set_instance_transform(i,groups[k][i])
        var layer=MultiMeshInstance3D.new()
        layer.multimesh=mm
        layer.material_override=material(k.substr(1))
        if k[0]=="s": layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(layer)
    groups.clear()

func signboard(p,caption,c=WHITE):
    var l=Label3D.new()
    l.font=preload("res://DejaVuSans.ttf")
    l.text=caption
    l.font_size=50
    l.outline_size=9
    l.pixel_size=0.008
    l.modulate=Color(c)
    l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
    l.position=p
    add_child(l)
    return l

func cabin(p,c,s):
    box(PALE,p+Vector3(0,1.35,0)*s,Vector3(4,2.7,3.8)*s)
    for side in [-1,1]:
        box(c,p+Vector3(side*1.1,3.22,0)*s,Vector3(2.64,0.22,4.6)*s,Vector3(0,0,-0.5*side))
        for d in [-1,1]:
            box(DARK,p+Vector3(side*1.19,1.54,d*1.93)*s,Vector3(0.94,1.12,0.08)*s)
            box(GLASS,p+Vector3(side*1.19,1.54,d*1.98)*s,Vector3(0.77,0.92,0.04)*s)
    box(WOOD,p+Vector3(0,1,0)*s,Vector3(0.92,2,3.93)*s)
    box(WOOD,p+Vector3(1.37,3.3,1)*s,Vector3(0.53,1.95,0.58)*s)
    for i in 5: box(PALE,p+Vector3(0,2.8+0.2*i,0)*s,Vector3(3.9-0.77*i,0.21,3.8)*s)

func build(zone:int,levels:Array,stage=0):
    rng.seed=500+zone
    var grass=["529439","438943","ad7648","8b9442","44877a"][zone%5]
    var pine=["206343","186751","59694a","a65a25","235765"][zone%5]
    var cliff=["537f87","467184","a45639","836658","49597b"][zone%5]
    # Shoreline, mountains and staggered tree silhouettes.
    for i in 46:
        var a=i*TAU/46
        var p=Vector3(cos(a)*77,-3,-19+sin(a)*66)
        var h=rng.randf_range(12,37)
        piece("p",cliff,p+Vector3.UP*h/2,Vector3(36,h,36))
        if h>26: piece("p",WHITE,p+Vector3.UP*h*0.89,Vector3(8.15,h*0.23,8.15))
    for i in 195:
        var a=rng.randf_range(0,TAU)
        var t=rng.randf_range(1.12,1.5)
        var p=Vector3(40*cos(a)*t,0,-19+25*sin(a)*t)
        if p.z>0 and (absf(p.x)<22 or absf(p.z-12)<4): continue
        var h=rng.randf_range(2,8)
        if zone==2:
            piece("c",cliff,p+Vector3.UP*h*0.45,Vector3(7,h,7))
            piece("c",PALE,p+Vector3.UP*h*0.77,Vector3(7.05,h*0.07,7.05))
        else:
            piece("c",WOOD,p+Vector3.UP*h*0.29,Vector3(0.4,h*0.58,0.4))
            for j in 3:
                var w=h*(0.62-0.105*j)
                piece("p",pine if j!=2 else grass,p+Vector3.UP*h*(0.42+0.18*j),Vector3(w,h*0.49,w))
    for i in 13:
        var p=Vector3(rng.randf_range(-80,80),rng.randf_range(11,23),rng.randf_range(-83,-49))
        for j in 3: piece("s",WHITE,p+Vector3(j*4,-abs(j-1)*1.3,0),Vector3(11,2.4,5))
    for i in 440:
        var p=Vector3(rng.randf_range(-39,39),0.02,rng.randf_range(5.5,26))
        if absf(p.x)<11 or absf(p.z-12)<2:continue
        piece("p",grass,p,Vector3(0.27,rng.randf_range(0.27,0.86),0.25),Vector3(0,0,rng.randf_range(-0.45,0.45)))
        if i%4==0:piece("s",GOLD if i%8 else WHITE,p+Vector3.UP*0.25,Vector3.ONE*0.18)
    box(grass,Vector3(0,-0.16,27),Vector3(114,0.41,42))
    box("c9a677",Vector3(0,0.053,12),Vector3(104,0.03,4))
    for i in 9:
        if (zone==0 and i in [2,3]) or zone in [2,4] or (zone==1 and i!=5):continue
        cabin(Vector3(-24+6*i,0,-46-abs(i-4)),[RED,BLUE,WOOD][i%3],0.7+0.19*(i%3))
    # A different skyline and partly submerged structures for each contract.
    if zone==0:
        var p=Vector3(-9,0,-43)
        piece("c",PALE,p+Vector3.UP*4,Vector3(4.5,8,4.5))
        piece("p",RED,p+Vector3.UP*9,Vector3(6,3,6))
        wheel=Node3D.new()
        add_child(wheel)
        wheel.position=p+Vector3(0,6,2.5)
        for i in 4:
            var a=i*PI/2
            model(wheel,"b",WHITE,Vector3(0,2.4,0).rotated(Vector3.BACK,a),Vector3(0.72,4.8,0.12)).rotation.z=a
    elif zone==1:
        for i in 4: piece("c",WOOD,Vector3(8+i%2*3,5,-44+i/2*3),Vector3(0.36,10,0.36))
        cabin(Vector3(9.5,9.3,-42.5),RED,1.2)
    elif zone==2:
        box(GOLD,Vector3(6,7,-40),Vector3(1,16,1))
        box(GOLD,Vector3(0,15,-40),Vector3(22,0.68,0.8))
        box(DARK,Vector3(-9,10,-40),Vector3(0.13,10,0.13))
        box(RED,Vector3(-9,5,-40),Vector3(3,2,2))
    elif zone==3:
        for i in (5 if stage==0 else 0): cabin(Vector3(-14+i*6,-3.6,-26-(i%2)*6),RED,1.25)
    elif zone==5:
        for x in [-12,12]:
            for dx in [-3,3]:box(WOOD,Vector3(x+dx,6,-41),Vector3(0.65,13,0.65))
            for y in [4,8,12]:box(RED,Vector3(x,y,-41),Vector3(7,0.48,1))
            for y in [2,6,10]:box(PALE,Vector3(x,y,-41),Vector3(7.1,0.29,0.41),Vector3(0,0,0.57))
            piece("c",DARK,Vector3(x,13,-41),Vector3(3.2,0.35,3.2),Vector3(PI/2,0,0))
        box(DARK,Vector3(0,13,-41),Vector3(25,0.12,0.12))
    elif zone==6:
        for j in 9:
            var h=14+cos(j*3.1)*7
            piece("p","6a8498",Vector3(j*10-40,h,-52),Vector3(22,h*2.5,23))
            piece("p",WHITE,Vector3(j*10-40,h*1.94,-52),Vector3(6,h*0.69,6.6))
    elif zone==7:
        piece("c","698b97",Vector3(-9,7,-42),Vector3(3,14,3))
        piece("c",GLASS,Vector3(-9,14,-42),Vector3(7,3,7))
        piece("c",WHITE,Vector3(-9,16,-42),Vector3(7.5,1,7.5))
        for i in 3:
            box("8aa2ac",Vector3(4+i*8,2,-44),Vector3(7,5,7))
            box(DARK,Vector3(4+i*8,2,-40.4),Vector3(6,4.2,0.2))
    elif zone==8:
        for j in 14:
            var h=rng.randf_range(8,29)
            var p=Vector3(j*5-33,0,-45-j%2*4)
            box("415570",p+Vector3.UP*h/2,Vector3(4.5,h,5))
            for n in range(2,int(h),3):
                for x in [-1,1]:box(GLASS if n%2 else GOLD,p+Vector3(x,n,2.52),Vector3(1.3,1.3,0.1))
    elif zone==9:
        for x in [-19,0,19]:
            for y in range(1,13,2):piece("c",RED if y%4==1 else WHITE,Vector3(x,y,-44),Vector3(0.64,2,0.64))
            piece("s",WHITE,Vector3(x,13,-44),Vector3(5,5,1.6),Vector3(-0.49,0.5,0))
            box("54614a",Vector3(x,2,-43),Vector3(14,4,6))
    elif zone==10:
        for i in 21:
            var p=Vector3(i*3-30,rng.randf_range(5,10),-44+rng.randf_range(-2,1))
            piece("c",WOOD,p-Vector3.UP*5,Vector3(0.54,10,0.54))
            for j in 7:
                var a=j*TAU/7
                piece("s","4eaf55",p+Vector3(1.75,0,0).rotated(Vector3.UP,a),Vector3(5,0.53,1.19),Vector3(0,a,-0.23))
    elif zone==11:
        for i in 4:
            var x=i*14-21
            box("8e3833",Vector3(x,1.8,-44),Vector3(12,3,5))
            box(WHITE,Vector3(x+3,4,-44),Vector3(4,4,4))
            box(BLUE,Vector3(x+3,5,-41.9),Vector3(3.8,0.8,0.3))
            piece("c",WOOD,Vector3(x,6,-44),Vector3(0.27,12,0.27))
            box(RED,Vector3(x+1.6,11,-44),Vector3(3.2,1.5,0.2))
    else:
        for i in 15:
            var p=Vector3(-35+i*5,4,-43)
            box("8796a3",p,Vector3(5,9,4))
            box(DARK,p+Vector3(0,0,2),Vector3(0.5,11,1))
            if i%3==0:box(GOLD,p+Vector3.UP*5,Vector3(2,0.45,1))
    # Beacon with red and cream bands.
    for i in 6: piece("c",RED if i%2 else WHITE,Vector3(22,1+i*2,-41),Vector3(3.8-i*0.25,2,3.8-i*0.25))
    piece("c",DARK,Vector3(22,12,-41),Vector3(4,0.5,4))
    piece("c",GOLD,Vector3(22,13,-41),Vector3(2,1.7,2))
    piece("p",RED,Vector3(22,14.4,-41),Vector3(3.6,1.5,3.6))
    # The last plank ends at z=-18.45. No invisible collection zone.
    for i in 48:
        var z=-18.2+i*0.5
        box([WOOD,"a9673d","b37949"][i%3],Vector3(0,0,z),Vector3(3.0,0.19,0.49))
        for x in [-1.24,1.24]: piece("c",DARK,Vector3(x,0.10,z),Vector3(0.06,0.012,0.06))
    for x in [-1.42,1.42]:
        for i in 9:
            var p=Vector3(x,0,-18.27+i*2.85)
            piece("c",WOOD,p+Vector3.DOWN*2.52,Vector3(0.22,6.65,0.22))
            piece("c",PALE,p+Vector3.UP*0.73,Vector3(0.25,0.16,0.25))
            if i!=8: box(PALE,p+Vector3(0,0.59,1.425),Vector3(0.055,0.055,2.85))
        box(GOLD,Vector3(x*0.53,0.104,-18.29),Vector3(1.32,0.012,0.15))
    for x in [-7,7]:
        var c=BLUE if x<0 else RED
        cabin(Vector3(x,0,9),c,1.0)
        box(c,Vector3(x,0.55,5.9),Vector3(4,1.1,0.7))
        for i in 9:box(c if i%2 else WHITE,Vector3(x-1.92+0.48*i,2.56,6.2),Vector3(0.48,0.15,2.1),Vector3(-0.17,0,0))
        signboard(Vector3(x,3.38,6.3),"ПРИЁМ ВОДЫ" if x<0 else "МАСТЕРСКАЯ")
        var man=Node3D.new()
        add_child(man)
        man.position=Vector3(x,0,6.65)
        visitors.append(man)
        model(man,"c",c,Vector3(0,1.1,0),Vector3(0.69,0.85,0.6))
        model(man,"s","eda36f",Vector3(0,1.79,0),Vector3(0.56,0.64,0.55))
        model(man,"c",GOLD,Vector3(0,2.04,0),Vector3(0.68,0.21,0.68))
        for side in [-1,1]:
            model(man,"b",DARK,Vector3(side*0.104,1.82,-0.255),Vector3(0.045,0.067,0.03))
            model(man,"c","eda36f",Vector3(side*0.38,1.26,-0.18),Vector3(0.16,0.54,0.16)).rotation.x=-0.8
    # Water plant and pipeline.
    if levels[2]>0:
        box(BLUE,Vector3(2.35,0.64,6),Vector3(1.55,1.18,1.55))
        motor=Node3D.new()
        add_child(motor)
        motor.position=Vector3(2.35,1.3,6)
        model(motor,"b",GOLD,Vector3.ZERO,Vector3(1.22,0.13,0.18))
        piece("c",DARK,Vector3(1.55,0.22,-6.5),Vector3(0.19,25,0.19),Vector3(PI/2,0,0))
        piece("c",DARK,Vector3(1.55,-2.36,-19),Vector3(0.19,5.3,0.19))
        box(DARK,Vector3(0.78,-5.01,-19),Vector3(1.6,0.11,0.14))
    if levels[3]>0:
        box(GLASS,Vector3(-2.2,0.22,6),Vector3(9,0.25,0.24))
        for i in levels[3]:
            piece("c",BLUE,Vector3(4+i*2,1.8,15),Vector3(1.95,3.6,1.95))
            piece("c",WHITE,Vector3(4+i*2,3.3,15),Vector3(2,0.42,2))
    if levels[4]>0:
        cabin(Vector3(0,0,18),BLUE,1.25)
        signboard(Vector3(0,4.6,15),"БАЗА  •  "+str(levels[4]))
        for i in levels[4]:
            box(BLUE,Vector3(-5-i*3,1,17),Vector3(2.7,0.13,3),Vector3(0.45,0,0))
            box(DARK,Vector3(-5-i*3,0.5,17),Vector3(0.2,1.5,0.22))
    # Wrecks and a rock arch on the newly exposed bed.
    box(RED,Vector3(-9,-4.13,-13),Vector3(3.8,0.82,1.75))
    box(BLUE,Vector3(-9,-3.44,-13),Vector3(2.2,0.65,1.59))
    for x in [-10.2,-7.8]:
        for z in [-12.1,-13.9]:piece("c",DARK,Vector3(x,-4.35,z),Vector3(0.85,0.26,0.85),Vector3(PI/2,0,0))
    for x in [9,13]:piece("s",cliff,Vector3(x,-3.7,-23),Vector3(2.55,5,4))
    piece("s",cliff,Vector3(11,-1.38,-23),Vector3(6,1.7,4.8))
    box(WOOD,Vector3(-13,-3.35,-29),Vector3(4,0.25,1.8))
    for z in [-29.87,-28.13]:box(RED,Vector3(-13,-3.04,z),Vector3(4.2,0.65,0.18))
    for i in 6:
        var bird=Node3D.new()
        add_child(bird)
        for side in [-1,1]: model(bird,"b",WHITE,Vector3(side*0.36,0,0),Vector3(0.78,0.07,0.25)).rotation.z=side*0.34
        birds.append(bird)
    # Stone grotto above the fourth cache. Its entrance faces the south beach.
    for i in 7:
        var a=PI*i/6.0
        piece("s",cliff,Vector3(11+cos(a)*2.12,-4.1+sin(a)*2.83,-23.25),Vector3(1.95,2.1,4.7))
    piece("s",cliff,Vector3(11,-3.3,-25.8),Vector3(5,4,2.1))
    for x in [9.6,12.4]:
        piece("p",GLASS,Vector3(x,-3.7,-21.6),Vector3(0.39,1.3,0.42))
    # Jetty beside the reeds, with a fisherman and his creel.
    box(WOOD,Vector3(-17,0.23,1.5),Vector3(2.5,0.3,9))
    for z in [-2.7,1,5]:
        for x in [-18,-16]:
            piece("c",WOOD,Vector3(x,-2.14,z),Vector3(0.28,5.25,0.28))
    piece("c",RED,Vector3(-17,1.18,-2.22),Vector3(0.7,0.91,0.62))
    piece("s",PALE,Vector3(-17,1.95,-2.22),Vector3(0.68,0.73,0.65))
    piece("c",GOLD,Vector3(-17,2.21,-2.22),Vector3(1.2,0.12,1.2))
    piece("c",GOLD,Vector3(-17,2.37,-2.22),Vector3(0.64,0.31,0.64))
    piece("c",DARK,Vector3(-17,0.65,-2.23),Vector3(0.62,0.59,0.59))
    box(WOOD,Vector3(-16.58,2.27,-4.32),Vector3(0.065,0.065,5.12),Vector3(0.43,0,0))
    box(WHITE,Vector3(-16.58,0.62,-6.61),Vector3(0.018,5.54,0.018))
    flush()

func animate(t:float,working:bool):
    if wheel: wheel.rotation.z=t*0.64
    if motor and working: motor.rotation.y=t*8
    for v in visitors:
        v.position.y=0.055*sin(t*2+v.position.x)
        v.rotation.y=0.22*sin(t*1.7)
    for i in birds.size():
        var a=t*0.13+i*0.34
        birds[i].position=Vector3(17*cos(a),6+sin(i+t),-22+13*sin(a))
        birds[i].rotation.y=-a
        birds[i].rotation.z=sin(t*3+i)*0.22

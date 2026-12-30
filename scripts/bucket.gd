extends Node3D
const STEEL := "b4d6db"
const NAVY := "123649"
const GLOVE := "ec9238"
var fill: MeshInstance3D
var pour := 0.0
var motion := 0.0
var step := 0.0
var drops: Array[MeshInstance3D] = []

func part(shape: Mesh, p: Vector3, color: String) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(color)
    mat.roughness = 0.52
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    mat.emission_enabled = true
    mat.emission = mat.albedo_color
    mat.emission_energy_multiplier = 0.10
    node.material_override = mat
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.mesh = shape
    node.position = p
    add_child(node)
    return node

func tube(p: Vector3, top: float, bottom: float, h: float, color: String, cap := true) -> MeshInstance3D:
    var m := CylinderMesh.new()
    m.radial_segments = 24
    m.top_radius = top
    m.bottom_radius = bottom
    m.height = h
    m.cap_top = cap
    m.cap_bottom = cap
    return part(m,p,color)

func oval(p: Vector3, size: Vector3, color: String) -> MeshInstance3D:
    var m := SphereMesh.new()
    m.radial_segments = 10
    m.rings = 5
    var node := part(m,p,color)
    node.scale = size
    return node

func _ready() -> void:
    tube(Vector3(0,-0.09,0),0.158,0.12,0.18,"197a8d",false)
    tube(Vector3(0,-0.169,0),0.122,0.12,0.012,NAVY)
    tube(Vector3(0,-0.058,0),0.152,0.145,0.033,"f1bc49",false)
    tube(Vector3(0,-0.006,0),0.164,0.164,0.015,STEEL,false)
    var rim := TorusMesh.new()
    rim.inner_radius = 0.149
    rim.outer_radius = 0.165
    rim.rings = 32
    rim.ring_segments = 8
    part(rim,Vector3.ZERO,STEEL)
    fill = tube(Vector3.ZERO,0.15,0.15,0.006,"31dfea")
    for side in [-1.0,1.0]:
        var grip := Vector3(0.189*side,-0.05,0)
        tube(grip,0.023,0.023,0.106,NAVY).rotation.z = PI/2
        var wrist := grip + Vector3(0.046*side,-0.026,0.068)
        var elbow := Vector3(0.38*side,-0.17,0.41)
        var sleeve := tube((elbow+wrist)*0.5,0.047,0.084,wrist.distance_to(elbow),"194662")
        sleeve.quaternion = Quaternion(Vector3.UP,(wrist-elbow).normalized())
        var cuff := tube(wrist,0.055,0.056,0.044,"edb337")
        cuff.quaternion = sleeve.quaternion
        oval(grip,Vector3(0.1,0.1,0.142),GLOVE)
        for i in 4:
            oval(grip+Vector3(-0.027*side,0.024,(i-1.5)*0.025),Vector3(0.065,0.054,0.029),"ffaf47")
        oval(grip+Vector3(-0.024*side,0.017,0.051),Vector3(0.055,0.052,0.082),GLOVE)
    for i in 10:
        drops.append(oval(Vector3.ZERO,Vector3(0.014,0.025,0.014),"60e3f6"))
    update_pose(0,0,0)

func update_pose(delta: float, ratio: float, speed: float) -> void:
    step += delta * speed * 2.45
    motion = maxf(0,motion-delta)
    var t := maxf(0,1.0-motion/0.55)
    var dip := sin(t*PI)
    position = Vector3(sin(step*0.5)*0.013,-0.236+0.009*sin(step)-0.115*dip,-0.63-0.09*dip)
    rotation.x = -0.07-0.36*dip
    rotation.z = 0.025*sin(step*0.5)
    fill.visible = ratio>0
    fill.position.y = lerpf(-0.155,-0.022,ratio)
    var radius := lerpf(0.802,0.99,ratio)
    fill.scale = Vector3(radius,1,radius)
    var u := clampf((t-0.34)/0.66,0,1)
    for i in drops.size():
        var a := TAU*i/10
        drops[i].visible = u>0 and motion>0
        drops[i].position = Vector3(cos(a)*(0.08+0.11*u),(0.65+0.1*(i%3))*u*(1-u),sin(a)*0.105)
    if pour>0:
        pour=maxf(0,pour-delta)
        var v=1.0-pour/0.72
        var swing=sin(v*PI)
        rotation.x=-0.08-1.42*swing
        position.y+=0.18*swing
        fill.visible=v<0.7
        fill.position.y=lerpf(-0.02,-0.17,v)
        for i in drops.size():
            var h=fmod(v*3+i*0.1,1.0)
            drops[i].visible=v>0.17 and v<0.87
            drops[i].position=Vector3(sin(i)*0.024,h*0.48,-0.16+h*0.05)

extends Node3D

const CENTER := Vector3(0,0,-19)
const DEPTH := 5.0
const WATER := """
shader_type spatial;
render_mode cull_disabled;
uniform float height;
uniform vec2 impact;
uniform float age=10.0;
varying vec2 point;
void vertex(){
    point = VERTEX.xz;
    VERTEX.y += 0.024*sin(point.x*2.7 + TIME*1.6)*cos(point.y*3.1 + TIME);
}
void fragment(){
    vec2 p = point / vec2(39.0,23.5);
    float d = height + 5.0*(1.0-dot(p,p));
    float wave = sin(point.y*8.0+TIME*1.75+sin(point.x*2.0+TIME)) +
        cos(point.x*2.4-point.y*4.0+TIME*1.2);
    vec3 blue = mix(vec3(0.06,0.65,0.54),vec3(0.009,0.19,0.33),smoothstep(0.0,3.8,d));
    blue += vec3(0.28,0.45,0.45)*smoothstep(1.82,1.98,wave);
    ALBEDO = mix(vec3(0.68,0.94,0.87),blue,smoothstep(0.03,0.16,d+wave*0.035));
    float fresnel = pow(1.0-max(0.0,dot(NORMAL,VIEW)),3.0);
    ALBEDO = mix(ALBEDO, vec3(0.29,0.64,0.74),fresnel*0.55);
    float r=distance(point,impact);
    float wavelet=abs(r-age*1.35);
    float foam=(1.0-smoothstep(0.008,0.06,wavelet))*(1.0-smoothstep(0.05,1.2,age));
    ALBEDO=mix(ALBEDO,vec3(0.81,1.0,0.98),foam);
    vec3 reflected=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,normalize(NORMAL+vec3(wave*0.07,0.0,sin(point.x+TIME)*0.04)));
    ALBEDO=mix(ALBEDO,mix(vec3(0.74,0.89,0.99),vec3(0.13,0.51,0.85),clamp(reflected.y,0.0,1.0)),0.13+0.35*fresnel);
    ALPHA=0.32+0.57*smoothstep(0.0,2.4,d)+0.1*fresnel;
    ROUGHNESS = 0.24;
    SPECULAR = 0.42;
}
"""
var surface := MeshInstance3D.new()
var water := ShaderMaterial.new()
var rng := RandomNumberGenerator.new()
var batches := {}

func _ready() -> void:
    rng.seed = 140
    _basin()
    var plane := PlaneMesh.new()
    plane.size = Vector2(80,48)
    plane.subdivide_width = 88
    plane.subdivide_depth = 58
    surface.mesh = plane
    var shader := Shader.new()
    shader.code = WATER
    water.shader = shader
    surface.material_override = water
    surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    surface.position = CENTER
    add_child(surface)
    _shore()

func sync(fraction: float) -> void:
    # Усиливаем первые сантиметры снижения, сохраняя точный объём в игре.
    var drop := 0.25 * log(1.0 + 999999.0 * (1.0-fraction))/log(1000000.0) + 0.75 * (1.0-sqrt(fraction))
    surface.position.y = -0.07 - DEPTH * drop
    water.set_shader_parameter("height", -DEPTH * drop)
    surface.visible = fraction > 0.0

func _basin() -> void:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for k in range(34):
        var r := k / 32.0
        var y := -0.07 + DEPTH * (r*r-1.0)
        if k == 33:
            r = 3.8
            y = 0.045
        for j in range(97):
            var a := TAU*j/96.0
            var point := CENTER + Vector3(39*r*cos(a),y,23.5*r*sin(a))
            var sand := Color("886341").lerp(Color("e6c789"),r*r if k<33 else 1.0)
            st.set_color(sand.darkened(rng.randf_range(0,0.09)))
            st.add_vertex(point)
            if k>0 and j>0:
                var n := k*97+j
                for index in [n-98,n-1,n,n-98,n,n-97]:
                    st.add_index(index)
    st.generate_normals()
    var floor_mesh := MeshInstance3D.new()
    floor_mesh.mesh = st.commit()
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    floor_mesh.material_override = mat
    add_child(floor_mesh)

func _piece(kind: String, p: Vector3, size: Vector3, angle: float) -> void:
    if not batches.has(kind):
        batches[kind] = []
    batches[kind].append(Transform3D(Basis(Vector3.FORWARD,angle) * Basis.from_scale(size),p))

func _shore() -> void:
    # Группируем одинаковые камни и растения для мобильного рендера.
    for i in 200:
        var a := rng.randf_range(0,TAU)
        var r := rng.randf_range(0.14,1.0)
        var h := rng.randf_range(0.14,0.86)
        var p := CENTER + Vector3(39*r*cos(a),-0.07+DEPTH*(r*r-1),23.5*r*sin(a))
        if absf(p.x)>2.6:
            _piece("stone",p,Vector3(1.5,0.9,1.2)*h,a)
    for i in 94:
        var a := rng.randf_range(0,TAU)
        var p := CENTER + Vector3(39*cos(a),-0.15,23.5*sin(a))
        if absf(p.x)<3.15:
            continue
        for j in 9:
            var h := rng.randf_range(0.4,1.35)
            var lean := rng.randf_range(-0.4,0.4)
            var base := p + Vector3(rng.randf_range(-0.6,0.6),-0.12,rng.randf_range(-0.35,0.35))
            var stem := Vector3(sin(lean),cos(lean),0)*h
            _piece("leaf" if j%2 else "reed",base+stem*0.5,Vector3(0.052,h,0.052),lean)
            if j%4==0:
                _piece("tip",base+stem,Vector3(0.09,0.21,0.09),lean)
    var colors := {"stone":"7f807b","leaf":"9fab39","reed":"487439","tip":"a35120"}
    for kind in batches:
        var mm := MultiMesh.new()
        mm.transform_format = MultiMesh.TRANSFORM_3D
        if kind=="stone":
            var rock := SphereMesh.new()
            rock.radial_segments = 7
            rock.rings = 3
            mm.mesh = rock
        else:
            mm.mesh = BoxMesh.new()
        mm.instance_count = batches[kind].size()
        for i in mm.instance_count:
            mm.set_instance_transform(i,batches[kind][i])
        var layer := MultiMeshInstance3D.new()
        layer.multimesh = mm
        var mat := StandardMaterial3D.new()
        mat.albedo_color = Color(colors[kind])
        layer.material_override = mat
        add_child(layer)

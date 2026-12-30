extends Node3D

# Осушитель 1.2. Сцена и окружение собираются из встроенных примитивов,
# поэтому проект не зависит от отсутствующих моделей и текстур.

const SAVE_PATH := "user://savegame_v1.json"
const START_LAKE := 1_000_000.0
const CAPACITIES := [0.25, 1.0, 5.0, 20.0, 100.0, 500.0, 2000.0, 10000.0, 50000.0]
const CAP_COSTS := [0, 6, 48, 240, 1200, 6000, 30000, 150000, 750000]
const FILTER_COSTS := [0, 50, 250, 1000, 5000, 20000]
const PUMP_COSTS := [0, 90, 300, 1200]
const PUMP_RATES := [0.0, 0.5, 2.0, 7.0]
const BASE_PRICE_PER_LITER := 12.0
const WATER_SHADER_CODE := """
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform vec3 deep_color : source_color = vec3(0.015, 0.17, 0.25);
uniform vec3 shallow_color : source_color = vec3(0.055, 0.39, 0.48);
uniform float lake_ratio = 1.0;

void vertex() {
    float a = sin(VERTEX.x * 0.10 + TIME * 0.85) * 0.035;
    float b = cos(VERTEX.z * 0.13 + TIME * 0.63) * 0.025;
    VERTEX.y += a + b;
}

void fragment() {
    float ripple = sin(UV.x * 115.0 + TIME * 1.2) * cos(UV.y * 85.0 - TIME * 0.8);
    float blend_value = clamp(0.45 + ripple * 0.10, 0.0, 1.0);
    vec3 water_color = mix(deep_color, shallow_color, blend_value);
    vec3 exposed_silt = vec3(0.30, 0.25, 0.16);
    ALBEDO = mix(exposed_silt, water_color, clamp(lake_ratio, 0.0, 1.0));
    ROUGHNESS = 0.19;
    METALLIC = 0.12;
    SPECULAR = 0.82;
}
"""

var lake: float = START_LAKE
var tank: float = 0.0
var cash: float = 0.0
var cap_index: int = 0
var filter_level: int = 0
var pump_level: int = 0
var collected: float = 0.0
var sold: float = 0.0
var days: int = 1
var rain_timer: float = 45.0
var rain_left: float = 0.0
var raining: bool = false
var day_clock: float = 45.0
var sun_light: DirectionalLight3D
var active_environment: Environment
var lake_water_material: ShaderMaterial
var save_clock: float = 0.0
var ui_clock: float = 0.0

var player: CharacterBody3D
var camera_pivot: Node3D
var camera: Camera3D
var joystick_vector := Vector2.ZERO
var joystick_touch := -1
var look_touch := -1
var last_look := Vector2.ZERO
var mouse_look := false
var yaw := 0.0
var pitch := -0.21

var guide: Label
var stats_label: Label
var message_label: Label
var shop_panel: PanelContainer
var shop_overlay: ColorRect
var shop_content: VBoxContainer
var joystick_base: Panel
var joystick_knob: Panel
var action_buttons: VBoxContainer


func _ready() -> void:
    print("OSUSHITEL 1.3: _ready() started")
    randomize()
    get_tree().quit_on_go_back = false
    _setup_input_map()
    _build_world()
    print("OSUSHITEL 1.3: world created")
    _build_player()
    print("OSUSHITEL 1.3: player and camera created")
    _build_ui()
    print("OSUSHITEL 1.3: interface created")
    _load_game()
    _refresh_ui()
    _notify("Слева — движение, справа — обзор")
    call_deferred("_verify_camera_activation")
    print("OSUSHITEL 1.3: _ready() completed")


func _process(delta: float) -> void:
    _update_weather(delta)
    _update_day(delta)
    _update_pump(delta)

    save_clock += delta
    if save_clock >= 15.0:
        save_clock = 0.0
        _save_game()

    if is_instance_valid(lake_water_material):
        lake_water_material.set_shader_parameter("lake_ratio", clampf(lake / START_LAKE, 0.0, 1.0))

    ui_clock += delta
    if ui_clock >= 0.25:
        ui_clock = 0.0
        _refresh_ui()


func _physics_process(delta: float) -> void:
    if not is_instance_valid(player) or not is_instance_valid(camera_pivot):
        return

    # Пока открыт магазин, персонаж не должен продолжать движение по инерции.
    if is_instance_valid(shop_panel) and shop_panel.visible:
        player.velocity.x = 0.0
        player.velocity.z = 0.0
        if not player.is_on_floor():
            player.velocity.y -= 18.0 * delta
        elif player.velocity.y < 0.0:
            player.velocity.y = 0.0
        player.move_and_slide()
        return

    var keyboard_input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    var move_input := joystick_vector if joystick_vector.length() > 0.05 else keyboard_input
    if move_input.length() > 1.0:
        move_input = move_input.normalized()

    var forward := -camera_pivot.global_basis.z
    var right := camera_pivot.global_basis.x
    forward.y = 0.0
    right.y = 0.0
    forward = forward.normalized()
    right = right.normalized()

    var direction := (right * move_input.x + forward * -move_input.y).normalized()
    var speed := 6.0 if Input.is_action_pressed("sprint") else 4.3
    player.velocity.x = direction.x * speed
    player.velocity.z = direction.z * speed

    if not player.is_on_floor():
        player.velocity.y -= 18.0 * delta
    elif player.velocity.y < 0.0:
        player.velocity.y = 0.0

    player.move_and_slide()

    # Ограничиваем игровую зону, но не телепортируем персонажа по высоте:
    # высоту теперь корректно определяет физика CharacterBody3D.
    player.global_position.x = clampf(player.global_position.x, -38.0, 38.0)
    player.global_position.z = clampf(player.global_position.z, -10.0, 28.0)

    camera_pivot.rotation = Vector3(pitch, yaw, 0.0)


func _unhandled_input(event: InputEvent) -> void:
    if shop_panel.visible and not event is InputEventKey:
        return
    var viewport_size := get_viewport().get_visible_rect().size

    if event is InputEventScreenTouch:
        if event.pressed:
            if event.position.x <= viewport_size.x * 0.40 and joystick_touch == -1:
                joystick_touch = event.index
                _update_joystick(event.position)
            elif event.position.x >= viewport_size.x * 0.43 and look_touch == -1:
                look_touch = event.index
                last_look = event.position
        else:
            if event.index == joystick_touch:
                joystick_touch = -1
                joystick_vector = Vector2.ZERO
                _move_joystick_knob()
            if event.index == look_touch:
                look_touch = -1

    elif event is InputEventScreenDrag:
        if event.index == joystick_touch:
            _update_joystick(event.position)
        elif event.index == look_touch:
            _apply_look(event.position - last_look)
            last_look = event.position

    elif event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_RIGHT:
            mouse_look = event.pressed

    elif event is InputEventMouseMotion and mouse_look:
        _apply_look(event.relative)

    elif event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_ESCAPE and is_instance_valid(shop_panel) and shop_panel.visible:
            _close_shop()


func _reset_controls() -> void:
    joystick_touch = -1
    look_touch = -1
    mouse_look = false
    joystick_vector = Vector2.ZERO
    _move_joystick_knob()


func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch and not event.pressed:
        if event.index == joystick_touch:
            joystick_touch = -1
            joystick_vector = Vector2.ZERO
            _move_joystick_knob()
        if event.index == look_touch:
            look_touch = -1


func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        _reset_controls()
    if what == NOTIFICATION_WM_GO_BACK_REQUEST:
        if is_instance_valid(shop_panel) and shop_panel.visible:
            _close_shop()
        else:
            _save_game()
            get_tree().quit()
    elif what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
        _save_game()


func _setup_input_map() -> void:
    _add_key_action("move_forward", [KEY_W, KEY_UP])
    _add_key_action("move_back", [KEY_S, KEY_DOWN])
    _add_key_action("move_left", [KEY_A, KEY_LEFT])
    _add_key_action("move_right", [KEY_D, KEY_RIGHT])
    _add_key_action("sprint", [KEY_SHIFT])


func _add_key_action(action_name: String, key_codes: Array) -> void:
    if not InputMap.has_action(action_name):
        InputMap.add_action(action_name)
    for key_code in key_codes:
        var key_event := InputEventKey.new()
        key_event.physical_keycode = int(key_code)
        if not InputMap.action_has_event(action_name, key_event):
            InputMap.action_add_event(action_name, key_event)


# -----------------------------------------------------------------------------
# Мир
# -----------------------------------------------------------------------------

func _build_world() -> void:
    var world_environment := WorldEnvironment.new()
    var environment := Environment.new()
    active_environment = environment
    environment.background_mode = Environment.BG_SKY

    var sky := Sky.new()
    var sky_material := ProceduralSkyMaterial.new()
    sky_material.sky_top_color = Color(0.12, 0.35, 0.62)
    sky_material.sky_horizon_color = Color(0.70, 0.82, 0.91)
    sky_material.ground_bottom_color = Color(0.10, 0.16, 0.13)
    sky_material.ground_horizon_color = Color(0.42, 0.52, 0.42)
    sky_material.sun_angle_max = 18.0
    sky.sky_material = sky_material

    environment.sky = sky
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.67, 0.77, 0.88)
    environment.ambient_light_energy = 0.72
    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    world_environment.environment = environment
    add_child(world_environment)

    var sun := DirectionalLight3D.new()
    sun_light = sun
    sun.name = "Sun"
    sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
    sun.light_energy = 1.15
    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 65.0
    add_child(sun)

    # Основание и берег.
    _make_box_body("Terrain", Vector3(0, -0.46, 0), Vector3(190, 0.7, 190), Color(0.17, 0.34, 0.20))
    _make_box_body("Sandy shore", Vector3(0, -0.03, 10.5), Vector3(150, 0.20, 12.0), Color(0.58, 0.48, 0.32))
    _make_box_body("Gravel path", Vector3(0, 0.035, 18.5), Vector3(150, 0.10, 4.0), Color(0.34, 0.32, 0.25))

    # Вода — отдельная визуальная поверхность без физической коллизии.
    var water := MeshInstance3D.new()
    water.name = "Lake_Water"
    var water_mesh := PlaneMesh.new()
    water_mesh.size = Vector2(166.0, 88.0)
    water_mesh.subdivide_width = 100
    water_mesh.subdivide_depth = 70
    water.mesh = water_mesh
    water.position = Vector3(0.0, -0.045, -39.5)
    var water_shader := Shader.new()
    water_shader.code = WATER_SHADER_CODE
    var water_material := ShaderMaterial.new()
    water_material.shader = water_shader
    lake_water_material = water_material
    water.material_override = water_material
    add_child(water)

    # Невидимый береговой барьер не даёт игроку уйти с берега прямо по воде.
    _make_invisible_wall("Shore barrier left", Vector3(-40.0, 0.75, 4.3), Vector3(76.0, 1.5, 0.5))
    _make_invisible_wall("Shore barrier right", Vector3(40.0, 0.75, 4.3), Vector3(76.0, 1.5, 0.5))

    _build_pier()
    _make_kiosk(Vector3(-7.0, 0.0, 8.2), Color(0.10, 0.39, 0.56), "ПУНКТ ПРОДАЖИ")
    _make_kiosk(Vector3(7.0, 0.0, 8.2), Color(0.62, 0.34, 0.13), "МАСТЕРСКАЯ")
    _make_pump_station()
    _build_trees_and_rocks()
    _build_distant_hills()
    for i in range(19):
        var hill := MeshInstance3D.new()
        var mesh := SphereMesh.new()
        mesh.radial_segments = 12
        mesh.rings = 6
        hill.mesh = mesh
        hill.scale = Vector3(30, 12 + sin(i * 1.7) * 7, 24)
        hill.position = Vector3(-108 + i * 12, 0, -91 + cos(i * 2.4) * 6)
        hill.material_override = _make_material(Color(0.16, 0.38 + sin(i) * 0.07, 0.35), 1.0)
        add_child(hill)
    for i in range(76):
        _make_tree(Vector3(i * 2 - 76, 0, -81.0), 1.5 + cos(i) * 0.6)


func _build_pier() -> void:
    # Деревянный настил от берега к озеру.
    for index in range(16):
        var z := 6.5 - float(index) * 1.0
        var plank_color := Color(0.39, 0.25, 0.15) if index % 2 == 0 else Color(0.46, 0.30, 0.18)
        _make_box_body("Pier plank %02d" % index, Vector3(0.0, -0.07, z), Vector3(4.5, 0.28, 0.99), plank_color)

    for z in [-8.0, -5.0, -2.0, 1.0, 4.0, 6.0]:
        for x in [-2.0, 2.0]:
            _make_box_body("Pier support", Vector3(x, -0.58, z), Vector3(0.24, 1.25, 0.24), Color(0.24, 0.15, 0.09))

    # Низкие боковые ограждения защищают от случайного схода с настила.
    _make_invisible_wall("Pier side left", Vector3(-2.33, 0.55, -2.25), Vector3(0.18, 1.1, 12.5))
    _make_invisible_wall("Pier side right", Vector3(2.33, 0.55, -2.25), Vector3(0.18, 1.1, 12.5))
    _make_invisible_wall("Pier end", Vector3(0.0, 0.55, -8.9), Vector3(4.7, 1.1, 0.18))

    # Видимые столбики и канат вдоль начала пирса.
    for z in [4.6, 1.5, -1.6]:
        for x in [-2.18, 2.18]:
            _make_box_visual("Pier post", Vector3(x, 0.72, z), Vector3(0.16, 1.1, 0.16), Color(0.29, 0.18, 0.10))


func _make_pump_station() -> void:
    _make_box_visual("Pump housing", Vector3(1.75, 0.52, 7.0), Vector3(0.9, 0.9, 0.8), Color(0.18, 0.23, 0.24))
    var cylinder := MeshInstance3D.new()
    var cylinder_mesh := CylinderMesh.new()
    cylinder_mesh.top_radius = 0.30
    cylinder_mesh.bottom_radius = 0.38
    cylinder_mesh.height = 0.55
    cylinder.mesh = cylinder_mesh
    cylinder.position = Vector3(1.75, 1.21, 7.0)
    cylinder.material_override = _make_material(Color(0.76, 0.48, 0.16), 0.45, 0.35)
    add_child(cylinder)
    _make_box_visual("Pump pipe", Vector3(1.75, 0.28, 6.1), Vector3(0.18, 0.16, 1.7), Color(0.46, 0.49, 0.48))


func _build_trees_and_rocks() -> void:
    for index in range(44):
        var x := -72.0 + float(index) * 3.35
        var variation := sin(float(index) * 1.73) * 2.1
        var scale_value := 0.82 + float(index % 5) * 0.11
        _make_tree(Vector3(x, 0.0, 21.0 + variation), scale_value)

    for index in range(24):
        var x := -58.0 + float(index) * 5.0
        if absf(x) < 11.0:
            continue
        var z := 8.0 + sin(float(index) * 1.37) * 1.4
        var rock := MeshInstance3D.new()
        var rock_mesh := SphereMesh.new()
        rock_mesh.radius = 0.65 + float(index % 3) * 0.18
        rock_mesh.height = 0.65 + float(index % 3) * 0.18
        rock.mesh = rock_mesh
        rock.scale = Vector3(1.5, 0.65, 1.1)
        rock.position = Vector3(x, 0.18, z)
        rock.material_override = _make_material(Color(0.34, 0.36, 0.31), 0.95)
        add_child(rock)


func _build_distant_hills() -> void:
    for index in range(9):
        var hill := MeshInstance3D.new()
        var hill_mesh := SphereMesh.new()
        hill_mesh.radius = 1.0
        hill_mesh.height = 2.0
        hill.mesh = hill_mesh
        hill.scale = Vector3(12.0 + float(index % 3) * 3.0, 3.0 + float(index % 2), 7.0)
        hill.position = Vector3(-75.0 + float(index) * 19.0, 2.5, 43.0 + sin(float(index)) * 4.0)
        hill.material_override = _make_material(Color(0.15, 0.28, 0.18), 1.0)
        add_child(hill)


func _make_tree(position_value: Vector3, scale_value: float) -> void:
    var trunk := MeshInstance3D.new()
    var trunk_mesh := CylinderMesh.new()
    trunk_mesh.radial_segments = 6
    trunk_mesh.top_radius = 0.13 * scale_value
    trunk_mesh.bottom_radius = 0.22 * scale_value
    trunk_mesh.height = 2.1 * scale_value
    trunk.mesh = trunk_mesh
    trunk.position = position_value + Vector3(0.0, 1.05 * scale_value, 0.0)
    trunk.material_override = _make_material(Color(0.25, 0.15, 0.08), 0.96)
    add_child(trunk)

    var crown := MeshInstance3D.new()
    var crown_mesh := SphereMesh.new()
    crown_mesh.radial_segments = 8
    crown_mesh.rings = 4
    crown_mesh.radius = 1.15 * scale_value
    crown_mesh.height = 2.25 * scale_value
    crown.mesh = crown_mesh
    crown.position = position_value + Vector3(0.0, 2.55 * scale_value, 0.0)
    crown.material_override = _make_material(Color(0.10, 0.31 + float(int(scale_value * 10.0) % 3) * 0.025, 0.16), 0.94)
    add_child(crown)


func _make_kiosk(position_value: Vector3, roof_color: Color, sign_text: String) -> void:
    _make_box_body(sign_text + " building", position_value + Vector3(0.0, 1.0, 0.0), Vector3(2.8, 2.0, 1.8), Color(0.40, 0.28, 0.18))
    _make_box_visual(sign_text + " roof", position_value + Vector3(0.0, 2.15, 0.0), Vector3(3.2, 0.30, 2.1), roof_color)
    _make_box_visual(sign_text + " counter", position_value + Vector3(0.0, 0.78, -0.98), Vector3(1.9, 0.85, 0.12), Color(0.23, 0.18, 0.13))
    _make_box_visual(sign_text + " sign", position_value + Vector3(0.0, 1.70, -1.0), Vector3(2.0, 0.42, 0.10), Color(0.10, 0.16, 0.18))

    var sign := Label3D.new()
    sign.rotation.y = PI
    sign.text = sign_text
    sign.font_size = 32
    sign.pixel_size = 0.006
    sign.position = position_value + Vector3(0.0, 1.69, -1.07)
    sign.modulate = Color(0.96, 0.94, 0.83)
    add_child(sign)


func _make_box_body(label_text: String, position_value: Vector3, size_value: Vector3, color: Color) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.name = label_text
    body.position = position_value

    var mesh_instance := MeshInstance3D.new()
    var box_mesh := BoxMesh.new()
    box_mesh.size = size_value
    mesh_instance.mesh = box_mesh
    mesh_instance.material_override = _make_material(color, 0.9)
    body.add_child(mesh_instance)

    var collision := CollisionShape3D.new()
    var box_shape := BoxShape3D.new()
    box_shape.size = size_value
    collision.shape = box_shape
    body.add_child(collision)
    add_child(body)
    return body


func _make_box_visual(label_text: String, position_value: Vector3, size_value: Vector3, color: Color) -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    instance.name = label_text
    var box_mesh := BoxMesh.new()
    box_mesh.size = size_value
    instance.mesh = box_mesh
    instance.position = position_value
    instance.material_override = _make_material(color, 0.9)
    add_child(instance)
    return instance


func _make_invisible_wall(label_text: String, position_value: Vector3, size_value: Vector3) -> void:
    var wall := StaticBody3D.new()
    wall.name = label_text
    wall.position = position_value
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size_value
    collision.shape = shape
    wall.add_child(collision)
    add_child(wall)


func _make_material(color: Color, roughness: float = 0.88, metallic: float = 0.0) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness
    material.metallic = metallic
    return material


# -----------------------------------------------------------------------------
# Игрок и управление
# -----------------------------------------------------------------------------

func _build_player() -> void:
    player = CharacterBody3D.new()
    player.name = "Player"
    player.position = Vector3(0.0, 0.10, 5.85)
    player.floor_snap_length = 0.25
    player.safe_margin = 0.03
    add_child(player)

    var collision := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.32
    capsule.height = 1.75
    collision.shape = capsule
    collision.position.y = 0.875
    player.add_child(collision)

    camera_pivot = Node3D.new()
    camera_pivot.name = "CameraPivot"
    camera_pivot.position.y = 1.55
    player.add_child(camera_pivot)

    camera = Camera3D.new()
    camera.name = "FirstPersonCamera"
    camera.fov = 78.0
    camera.near = 0.08
    camera.far = 220.0
    camera_pivot.add_child(camera)
    # Вызываем make_current уже после добавления камеры в дерево сцены.
    camera.make_current()
    print("OSUSHITEL 1.3: camera added to tree; current=%s" % str(camera.is_current()))


func _verify_camera_activation() -> void:
    if not is_instance_valid(camera):
        push_error("OSUSHITEL 1.3: Camera3D was not created.")
        return
    if not camera.is_inside_tree():
        push_error("OSUSHITEL 1.3: Camera3D is not inside the active scene tree.")
        return

    camera.make_current()
    if camera.is_current():
        print("OSUSHITEL 1.3: CAMERA_ACTIVE")
    else:
        push_error("OSUSHITEL 1.3: Camera3D could not become the active camera.")
        _notify("Ошибка запуска: камера не активировалась. Проверь журнал Godot.")


func _apply_look(delta_position: Vector2) -> void:
    yaw -= delta_position.x * 0.0038
    pitch = clampf(pitch - delta_position.y * 0.0035, -0.95, 0.62)


func _update_joystick(screen_position: Vector2) -> void:
    if not is_instance_valid(joystick_base):
        return
    var center := joystick_base.global_position + joystick_base.size * 0.5
    var radius := joystick_base.size.x * 0.34
    joystick_vector = ((screen_position - center) / radius).limit_length(1.0)
    _move_joystick_knob()


func _move_joystick_knob() -> void:
    if not is_instance_valid(joystick_knob) or not is_instance_valid(joystick_base):
        return
    var center := (joystick_base.size - joystick_knob.size) * 0.5
    var travel := joystick_base.size.x * 0.29
    joystick_knob.position = center + joystick_vector * travel


# -----------------------------------------------------------------------------
# Интерфейс
# -----------------------------------------------------------------------------

func _build_ui() -> void:
    var canvas := CanvasLayer.new()
    canvas.layer = 5
    add_child(canvas)

    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    canvas.add_child(root)

    var stats_panel := PanelContainer.new()
    stats_panel.anchor_left = 0.0
    stats_panel.anchor_right = 0.0
    stats_panel.anchor_top = 0.0
    stats_panel.anchor_bottom = 0.0
    stats_panel.offset_left = 18.0
    stats_panel.offset_top = 16.0
    stats_panel.offset_right = 360.0
    stats_panel.offset_bottom = 184.0
    stats_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.075, 0.09, 0.84), Color(0.30, 0.66, 0.68, 0.7), 16))
    root.add_child(stats_panel)

    var stats_margin := MarginContainer.new()
    stats_margin.add_theme_constant_override("margin_left", 16)
    stats_margin.add_theme_constant_override("margin_top", 12)
    stats_margin.add_theme_constant_override("margin_right", 16)
    stats_margin.add_theme_constant_override("margin_bottom", 12)
    stats_panel.add_child(stats_margin)

    stats_label = Label.new()
    stats_label.add_theme_font_size_override("font_size", 18)
    stats_label.add_theme_color_override("font_color", Color(0.92, 0.96, 0.94))
    stats_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
    stats_label.text = "Загрузка..."
    stats_margin.add_child(stats_label)

    message_label = Label.new()
    message_label.anchor_left = 0.5
    message_label.anchor_right = 0.5
    message_label.anchor_top = 0.0
    message_label.anchor_bottom = 0.0
    message_label.offset_left = -390.0
    message_label.offset_right = 390.0
    message_label.offset_top = 22.0
    message_label.offset_bottom = 70.0
    message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    message_label.add_theme_font_size_override("font_size", 22)
    message_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.72))
    message_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
    message_label.add_theme_constant_override("shadow_offset_x", 2)
    message_label.add_theme_constant_override("shadow_offset_y", 2)
    message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    message_label.offset_left = -258
    message_label.offset_right = 258
    message_label.offset_top = 109
    message_label.offset_bottom = 195
    root.add_child(message_label)
    guide = Label.new()
    guide.set_anchors_preset(Control.PRESET_CENTER_TOP)
    guide.offset_left = -255
    guide.offset_right = 255
    guide.offset_top = 20
    guide.offset_bottom = 76
    guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    guide.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    guide.add_theme_stylebox_override("normal", _panel_style(Color("102d38ec"), Color("62c6bd"), 14))
    guide.add_theme_font_size_override("font_size", 22)
    root.add_child(guide)

    _build_action_buttons(root)
    _build_joystick(root)
    _build_shop(root)


func _build_action_buttons(root: Control) -> void:
    action_buttons = VBoxContainer.new()
    action_buttons.anchor_left = 1.0
    action_buttons.anchor_right = 1.0
    action_buttons.anchor_top = 1.0
    action_buttons.anchor_bottom = 1.0
    action_buttons.offset_left = -224.0
    action_buttons.offset_right = -20.0
    action_buttons.offset_top = -354.0
    action_buttons.offset_bottom = -18.0
    action_buttons.add_theme_constant_override("separation", 9)
    root.add_child(action_buttons)

    _add_action_button("НАБРАТЬ ВОДУ", _scoop, Color(0.08, 0.39, 0.48))
    _add_action_button("₽  ПРОДАТЬ ВОДУ", _sell, Color(0.11, 0.42, 0.29))
    _add_action_button("УЛУЧШЕНИЯ", _open_shop, Color(0.36, 0.29, 0.15))
    _add_action_button("ПОГОДА", _show_weather, Color(0.24, 0.35, 0.44))
    _add_action_button("СОХРАНИТЬ", _save_game, Color(0.20, 0.27, 0.34))


func _add_action_button(title: String, callback: Callable, color: Color) -> void:
    var button := Button.new()
    button.text = title
    button.custom_minimum_size = Vector2(204.0, 58.0)
    button.add_theme_font_size_override("font_size", 17)
    button.add_theme_color_override("font_color", Color(0.97, 0.98, 0.96))
    button.add_theme_color_override("font_hover_color", Color.WHITE)
    button.add_theme_stylebox_override("normal", _button_style(color, 12))
    button.add_theme_stylebox_override("hover", _button_style(color.lightened(0.12), 12))
    button.add_theme_stylebox_override("pressed", _button_style(color.darkened(0.18), 12))
    button.focus_mode = Control.FOCUS_NONE
    button.pressed.connect(callback)
    action_buttons.add_child(button)


func _build_joystick(root: Control) -> void:
    joystick_base = Panel.new()
    joystick_base.anchor_left = 0.0
    joystick_base.anchor_right = 0.0
    joystick_base.anchor_top = 1.0
    joystick_base.anchor_bottom = 1.0
    joystick_base.offset_left = 28.0
    joystick_base.offset_right = 190.0
    joystick_base.offset_top = -190.0
    joystick_base.offset_bottom = -28.0
    joystick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
    joystick_base.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.20, 0.23, 0.50), Color(0.62, 0.86, 0.85, 0.42), 90))
    root.add_child(joystick_base)

    joystick_knob = Panel.new()
    joystick_knob.size = Vector2(66.0, 66.0)
    joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
    joystick_knob.add_theme_stylebox_override("panel", _panel_style(Color(0.65, 0.85, 0.82, 0.70), Color(0.92, 1.0, 0.96, 0.85), 90))
    joystick_base.add_child(joystick_knob)
    _move_joystick_knob()


func _build_shop(root: Control) -> void:
    shop_overlay = ColorRect.new()
    shop_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shop_overlay.color = Color(0.01, 0.025, 0.035, 0.68)
    shop_overlay.visible = false
    shop_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
    root.add_child(shop_overlay)

    shop_panel = PanelContainer.new()
    shop_panel.anchor_left = 0.5
    shop_panel.anchor_right = 0.5
    shop_panel.anchor_top = 0.5
    shop_panel.anchor_bottom = 0.5
    shop_panel.offset_left = -260.0
    shop_panel.offset_right = 260.0
    shop_panel.offset_top = -325.0
    shop_panel.offset_bottom = 325.0
    shop_panel.visible = false
    shop_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.075, 0.085, 0.98), Color(0.34, 0.70, 0.67, 0.9), 18))
    root.add_child(shop_panel)

    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 20)
    margin.add_theme_constant_override("margin_top", 18)
    margin.add_theme_constant_override("margin_right", 20)
    margin.add_theme_constant_override("margin_bottom", 18)
    shop_panel.add_child(margin)

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    margin.add_child(scroll)

    shop_content = VBoxContainer.new()
    shop_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    shop_content.add_theme_constant_override("separation", 5)
    scroll.add_child(shop_content)


func _panel_style(background: Color, border: Color, radius: int) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = background
    style.border_color = border
    style.set_border_width_all(1)
    style.set_corner_radius_all(radius)
    style.content_margin_left = 8.0
    style.content_margin_right = 8.0
    style.content_margin_top = 8.0
    style.content_margin_bottom = 8.0
    return style


func _button_style(background: Color, radius: int) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = background
    style.set_corner_radius_all(radius)
    style.content_margin_left = 12.0
    style.content_margin_right = 12.0
    style.content_margin_top = 8.0
    style.content_margin_bottom = 8.0
    return style


func _open_shop() -> void:
    _reset_controls()
    shop_overlay.visible = true
    shop_panel.visible = true
    _rebuild_shop()


func _close_shop() -> void:
    shop_overlay.visible = false
    shop_panel.visible = false


func _rebuild_shop() -> void:
    if not is_instance_valid(shop_content):
        return
    for child in shop_content.get_children():
        shop_content.remove_child(child)
        child.queue_free()

    var header := Label.new()
    header.text = "УЛУЧШЕНИЯ"
    header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    header.add_theme_font_size_override("font_size", 24)
    header.add_theme_color_override("font_color", Color(0.88, 0.96, 0.88))
    shop_content.add_child(header)

    var cash_label := Label.new()
    cash_label.text = "Баланс: %s ₽   •   Бак: %s / %s л" % [_format_number(cash), _format_number(tank), _format_number(_capacity())]
    cash_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    cash_label.add_theme_font_size_override("font_size", 16)
    cash_label.add_theme_color_override("font_color", Color(0.72, 0.85, 0.82))
    shop_content.add_child(cash_label)

    _add_shop_option("БАК", _capacity_description(), _capacity_button_text(), _buy_capacity, cap_index >= CAPACITIES.size() - 1, _next_capacity_cost())
    _add_shop_option("ФИЛЬТРАЦИЯ", "Цена воды растёт на 35% от базовой.", _filter_button_text(), _buy_filter, filter_level >= 5, _next_filter_cost())
    _add_shop_option("НАСОС", "Сам качает воду на пирсе.", _pump_button_text(), _buy_pump, pump_level >= 3, _next_pump_cost())

    var close_button := Button.new()
    close_button.text = "ЗАКРЫТЬ"
    close_button.custom_minimum_size.y = 48.0
    close_button.add_theme_font_size_override("font_size", 18)
    close_button.add_theme_stylebox_override("normal", _button_style(Color(0.25, 0.31, 0.34), 10))
    close_button.pressed.connect(_close_shop)
    shop_content.add_child(close_button)
    shop_content.move_child(close_button, 0)


func _add_shop_option(title: String, description: String, button_text: String, callback: Callable, maxed: bool, cost: int) -> void:
    var title_label := Label.new()
    title_label.text = title
    title_label.add_theme_font_size_override("font_size", 18)
    title_label.add_theme_color_override("font_color", Color(0.94, 0.90, 0.72))
    shop_content.add_child(title_label)

    var description_label := Label.new()
    description_label.text = description
    description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    description_label.add_theme_font_size_override("font_size", 14)
    description_label.add_theme_color_override("font_color", Color(0.78, 0.84, 0.82))
    shop_content.add_child(description_label)

    var button := Button.new()
    button.text = button_text
    button.custom_minimum_size.y = 48.0
    button.add_theme_font_size_override("font_size", 16)
    button.add_theme_stylebox_override("normal", _button_style(Color(0.10, 0.38, 0.39), 10))
    button.add_theme_stylebox_override("disabled", _button_style(Color(0.19, 0.23, 0.24), 10))
    button.disabled = maxed or cash < float(cost)
    button.pressed.connect(callback)
    shop_content.add_child(button)


func _capacity_description() -> String:
    return "Сейчас вмещает %s л." % _format_number(_capacity())


func _capacity_button_text() -> String:
    if cap_index >= CAPACITIES.size() - 1:
        return "БАК УЛУЧШЕН ДО МАКСИМУМА"
    return "Улучшить до %s л — %d ₽" % [_format_number(CAPACITIES[cap_index + 1]), CAP_COSTS[cap_index + 1]]


func _filter_button_text() -> String:
    if filter_level >= 5:
        return "ФИЛЬТР УЛУЧШЕН ДО МАКСИМУМА"
    return "Фильтр %d → %d — %d ₽" % [filter_level, filter_level + 1, FILTER_COSTS[filter_level + 1]]


func _pump_button_text() -> String:
    if pump_level >= 3:
        return "НАСОС УЛУЧШЕН ДО МАКСИМУМА"
    return "Насос %d → %d — %d ₽" % [pump_level, pump_level + 1, PUMP_COSTS[pump_level + 1]]


func _next_capacity_cost() -> int:
    return CAP_COSTS[cap_index + 1] if cap_index < CAPACITIES.size() - 1 else 0


func _next_filter_cost() -> int:
    return FILTER_COSTS[filter_level + 1] if filter_level < 5 else 0


func _next_pump_cost() -> int:
    return PUMP_COSTS[pump_level + 1] if pump_level < 3 else 0


# -----------------------------------------------------------------------------
# Игровая логика и экономика
# -----------------------------------------------------------------------------

func _capacity() -> float:
    return CAPACITIES[clampi(cap_index, 0, CAPACITIES.size() - 1)]


func _is_on_pier() -> bool:
    if not is_instance_valid(player):
        return false
    return absf(player.global_position.x) <= 2.05 and player.global_position.z >= -8.7 and player.global_position.z <= 7.3


func _is_near_station() -> bool:
    if not is_instance_valid(player):
        return false
    # Пункт продажи расположен у синего киоска слева от пирса.
    return Vector2(player.global_position.x, player.global_position.z).distance_to(Vector2(-7.0, 8.2)) <= 3.8


func _scoop() -> void:
    if not _is_on_pier():
        _notify("Подойди к деревянному пирсу, чтобы набрать воду.")
        return
    if lake <= 0.0:
        _notify("Озеро полностью осушено! Ты справился!")
        return
    if tank >= _capacity() - 0.0001:
        _notify("Бак полон. Продай воду или увеличь бак.")
        return

    var scoop_amount := maxf(0.25, _capacity() * 0.20)
    var amount := minf(minf(_capacity() - tank, scoop_amount), lake)
    tank += amount
    lake = maxf(0.0, lake - amount)
    collected += amount
    _refresh_ui()
    _notify("Набрано %.2f л воды." % amount)


func _sell() -> void:
    if not _is_near_station():
        _notify("Продать воду можно на станции у берега.")
        return
    if tank <= 0.0001:
        _notify("Бак пуст. Сначала набери воду на пирсе.")
        return

    var quality_multiplier := 1.0 + float(filter_level) * 0.35
    var earned := tank * BASE_PRICE_PER_LITER * quality_multiplier
    sold += tank
    cash += earned
    var sold_amount := tank
    tank = 0.0
    _save_game()
    _refresh_ui()
    _notify("Продано %.2f л. Получено +%.2f ₽." % [sold_amount, earned])


func _buy_capacity() -> void:
    if cap_index >= CAPACITIES.size() - 1:
        return
    var cost: int = CAP_COSTS[cap_index + 1]
    if cash < float(cost):
        _notify("Не хватает денег на новый бак.")
        return
    cash -= float(cost)
    cap_index += 1
    _after_purchase("Вместимость бака увеличена до %s л." % _format_number(_capacity()))


func _buy_filter() -> void:
    if filter_level >= 5:
        return
    var cost: int = FILTER_COSTS[filter_level + 1]
    if cash < float(cost):
        _notify("Не хватает денег на фильтр.")
        return
    cash -= float(cost)
    filter_level += 1
    _after_purchase("Фильтр улучшен. Цена воды выросла.")


func _buy_pump() -> void:
    if pump_level >= 3:
        return
    var cost: int = PUMP_COSTS[pump_level + 1]
    if cash < float(cost):
        _notify("Не хватает денег на насос.")
        return
    cash -= float(cost)
    pump_level += 1
    _after_purchase("Насос улучшен. Скорость: %.1f л/сек." % PUMP_RATES[pump_level])


func _after_purchase(message: String) -> void:
    _save_game()
    _refresh_ui()
    _rebuild_shop()
    _notify(message)


func _update_pump(delta: float) -> void:
    if pump_level <= 0 or not _is_on_pier() or tank >= _capacity() or lake <= 0.0:
        return
    var amount := minf(minf(_capacity() - tank, lake), PUMP_RATES[pump_level] * delta)
    tank += amount
    lake = maxf(0.0, lake - amount)
    collected += amount


func _update_weather(delta: float) -> void:
    if lake <= 0.0:
        raining = false
        return
    if raining:
        rain_left -= delta
        lake = minf(START_LAKE, lake + 10.0 * delta)
        if rain_left <= 0.0:
            raining = false
            rain_timer = randf_range(42.0, 78.0)
            _notify("Дождь закончился. Озеро пополнилось.")
    else:
        rain_timer -= delta
        if rain_timer <= 0.0:
            raining = true
            rain_left = randf_range(18.0, 32.0)
            _notify("Начался дождь! Озеро пополняется на 10 л/сек.")


func _update_day(delta: float) -> void:
    day_clock += delta
    if day_clock >= 180.0:
        day_clock -= 180.0
        days += 1
        _notify("Наступил день %d. Станция продолжает работу." % days)
        _save_game()

    # Плавный цикл дня и ночи без тяжёлых постэффектов.
    var daylight := clampf(sin((day_clock / 180.0) * TAU), 0.0, 1.0)
    if is_instance_valid(sun_light):
        sun_light.rotation_degrees.x = lerpf(5.0, -62.0, daylight)
        sun_light.light_energy = lerpf(0.07, 1.15, daylight)
    if is_instance_valid(active_environment):
        active_environment.ambient_light_energy = lerpf(0.16, 0.72, daylight)


func _show_weather() -> void:
    if raining:
        _notify("Дождь: ещё %.0f сек. +10 л/сек." % rain_left)
    else:
        _notify("Ясно. До дождя примерно %.0f сек." % rain_timer)


func _refresh_ui() -> void:
    if not is_instance_valid(stats_label):
        return
    var selling := tank >= _capacity() - 0.0001 or (tank > 0 and not _is_on_pier())
    var target := Vector3(-7, 0, 7) if selling else Vector3(0, 0, 5.85)
    var offset := target - player.position
    offset.y = 0
    var angle := wrapf(atan2(offset.x, -offset.z) + yaw, -PI, PI)
    var arrow := "↑" if absf(angle) < 0.38 else ("←" if angle < 0 else "→")
    if absf(angle) > 2.65:
        arrow = "↓"
    guide.text = "%s   %s   ·   %.0f м" % [arrow, "Синий киоск" if selling else "Пирс", offset.length()]
    if selling and _is_near_station():
        guide.text = "Нажми «Продать воду»"
    elif not selling and _is_on_pier():
        guide.text = "Нажми «Набрать воду»"
    if lake <= 0:
        guide.text = "Победа! Озеро осушено"
        get_node("Lake_Water").visible = false
    var weather_text := "ДОЖДЬ" if raining else "ЯСНО"
    var pump_text := "ВЫКЛ" if pump_level == 0 else "УР.%d" % pump_level
    var drained_percent := (1.0 - clampf(lake / START_LAKE, 0.0, 1.0)) * 100.0
    stats_label.text = "ОЗЕРО  %s л\nБАК  %.2f / %.2f л\nБАЛАНС  %.2f ₽\nФИЛЬТР %d/5   НАСОС %s\n%s   •   ДЕНЬ %d\nОСУШЕНО  %.2f%%" % [
        _format_number(lake), tank, _capacity(), cash, filter_level, pump_text, weather_text, days, drained_percent
    ]


func _format_number(value: float) -> String:
    return String.num(value, 2)


func _notify(message: String) -> void:
    if not is_instance_valid(message_label):
        return
    message_label.text = message
    var timer := get_tree().create_timer(3.0)
    timer.timeout.connect(_clear_message.bind(message))


func _clear_message(expected_message: String) -> void:
    if is_instance_valid(message_label) and message_label.text == expected_message:
        message_label.text = ""


# -----------------------------------------------------------------------------
# Сохранение
# -----------------------------------------------------------------------------

func _save_game() -> void:
    var data := {
        "version": 2,
        "lake": lake,
        "tank": tank,
        "cash": cash,
        "cap_index": cap_index,
        "filter_level": filter_level,
        "pump_level": pump_level,
        "collected": collected,
        "sold": sold,
        "days": days,
        "rain_timer": rain_timer,
        "raining": raining,
        "rain_left": rain_left,
        "day_clock": day_clock
    }
    var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    if file == null:
        push_warning("Не удалось записать сохранение: %s" % FileAccess.get_open_error())
        return
    file.store_string(JSON.stringify(data))
    file.close()


func _load_game() -> void:
    # Поддерживаем и старое имя файла, чтобы прогресс 1.0 не потерялся.
    var load_path := SAVE_PATH
    if not FileAccess.file_exists(load_path) and FileAccess.file_exists("user://savegame.json"):
        load_path = "user://savegame.json"
    if not FileAccess.file_exists(load_path):
        return

    var file := FileAccess.open(load_path, FileAccess.READ)
    if file == null:
        push_warning("Не удалось открыть сохранение.")
        return

    var parsed: Variant = JSON.parse_string(file.get_as_text())
    file.close()
    if typeof(parsed) != TYPE_DICTIONARY:
        push_warning("Сохранение повреждено. Начинаем новую игру.")
        return

    var data: Dictionary = parsed
    cap_index = clampi(int(data.get("cap_index", 0)), 0, CAPACITIES.size() - 1)
    filter_level = clampi(int(data.get("filter_level", 0)), 0, 5)
    pump_level = clampi(int(data.get("pump_level", 0)), 0, 3)
    lake = clampf(float(data.get("lake", START_LAKE)), 0.0, START_LAKE)
    tank = clampf(float(data.get("tank", 0.0)), 0.0, _capacity())
    cash = maxf(0.0, float(data.get("cash", 0.0)))
    collected = maxf(0.0, float(data.get("collected", 0.0)))
    sold = maxf(0.0, float(data.get("sold", 0.0)))
    days = maxi(1, int(data.get("days", 1)))
    rain_timer = maxf(1.0, float(data.get("rain_timer", 45.0)))
    raining = bool(data.get("raining", false))
    rain_left = maxf(0.0, float(data.get("rain_left", 0.0)))
    day_clock = clampf(float(data.get("day_clock", 45.0)), 0.0, 179.99)

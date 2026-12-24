extends Node3D

const START_LAKE := 1_000_000.0
const CAPACITIES := [0.25, 1.0, 5.0, 20.0, 100.0, 500.0, 2000.0]
const CAP_COSTS := [0, 25, 120, 600, 3000, 15000, 70000]
const FILTER_COSTS := [0, 50, 250, 1000, 5000, 20000]

var lake := START_LAKE
var tank := 0.0
var cash := 0.0
var cap_index := 0
var filter_level := 0
var pump_level := 0
var collected := 0.0
var sold := 0.0
var days := 1
var rain_timer := 28.0
var rain_left := 0.0
var raining := false

var player: CharacterBody3D
var camera_pivot: Node3D
var camera: Camera3D
var joystick_vector := Vector2.ZERO
var look_touch := -1
var last_look := Vector2.ZERO
var touch_look_sensitivity := 0.004
var yaw := 0.0
var pitch := -0.08
var ui_label: Label
var message_label: Label
var shop_panel: PanelContainer
var move_pad: Control
var look_area: Control

func _ready() -> void:
    _build_world()
    _build_player()
    _build_ui()
    _load_game()
    _refresh_ui()

func _process(delta: float) -> void:
    if raining:
        rain_left -= delta
        lake += 10.0 * delta
        if rain_left <= 0.0:
            raining = false
            rain_timer = randf_range(28.0, 53.0)
            _notify("Дождь закончился")
    else:
        rain_timer -= delta
        if rain_timer <= 0.0:
            raining = true
            rain_left = randf_range(14.0, 28.0)
            _notify("Начался дождь! +10 л/сек")

    if pump_level > 0 and _is_on_pier() and tank < _capacity():
        var amount := minf(minf(_capacity() - tank, lake), 0.015 * pump_level * delta)
        tank += amount
        lake -= amount
        collected += amount

    _refresh_ui()
    if Engine.get_process_frames() % 120 == 0:
        _save_game()

func _physics_process(delta: float) -> void:
    if not is_instance_valid(player):
        return
    var forward := -camera.global_basis.z
    var right := camera.global_basis.x
    forward.y = 0
    right.y = 0
    forward = forward.normalized()
    right = right.normalized()
    var direction := (right * joystick_vector.x + forward * -joystick_vector.y).normalized()
    player.velocity.x = direction.x * 4.2
    player.velocity.z = direction.z * 4.2
    if not player.is_on_floor():
        player.velocity.y -= 20.0 * delta
    else:
        player.velocity.y = 0
    player.move_and_slide()
    # Ограничиваем игрока пирсом и береговой площадкой: в воду упасть нельзя.
    player.global_position.x = clampf(player.global_position.x, -2.0, 2.0)
    player.global_position.z = clampf(player.global_position.z, -5.0, 10.0)
    player.global_position.y = 1.0
    camera_pivot.rotation.y = yaw
    camera_pivot.rotation.x = pitch

func _build_world() -> void:
    var env := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    environment.sky = Sky.new()
    environment.sky.sky_material = ProceduralSkyMaterial.new()
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.68, 0.78, 0.88)
    environment.ambient_light_energy = 0.7
    env.environment = environment
    add_child(env)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -32, 0)
    sun.light_energy = 1.25
    sun.shadow_enabled = true
    add_child(sun)

    _box("Ground", Vector3(0, -0.35, 0), Vector3(180, 0.5, 180), Color(0.16, 0.34, 0.22))
    _box("Lake", Vector3(0, -0.05, -35), Vector3(160, 0.12, 88), Color(0.035, 0.30, 0.43))
    _box("Beach", Vector3(0, -0.04, 13), Vector3(150, 0.15, 14), Color(0.48, 0.38, 0.25))

    # Пирс — единственная точка, где разрешён набор воды.
    for i in range(12):
        _box("Pier plank %d" % i, Vector3(0, 0.12, -5.0 + i * 1.2), Vector3(4.4, 0.22, 1.12), Color(0.39, 0.23, 0.12))
    for z in [-5.0, -2.0, 1.0, 4.0, 7.0, 9.0]:
        for x in [-2.0, 2.0]:
            _box("Pier post", Vector3(x, -0.55, z), Vector3(0.22, 1.4, 0.22), Color(0.25, 0.14, 0.08))

    _make_kiosk(Vector3(-5.0, 0.0, 10.0), Color(0.10, 0.36, 0.52), "Магазин бака")
    _make_kiosk(Vector3(5.0, 0.0, 10.0), Color(0.65, 0.34, 0.12), "Фильтрация")

    for i in range(32):
        var x := -72.0 + i * 4.65
        _make_tree(Vector3(x, 0, 17.0 + sin(float(i) * 1.7) * 2.0), 0.8 + float(i % 4) * 0.12)

func _build_player() -> void:
    player = CharacterBody3D.new()
    player.name = "Player"
    player.position = Vector3(0, 1, 7)
    add_child(player)

    var collision := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.35
    capsule.height = 1.8
    collision.shape = capsule
    collision.position.y = 0.9
    player.add_child(collision)

    var body := MeshInstance3D.new()
    var mesh := CapsuleMesh.new()
    mesh.radius = 0.32
    mesh.height = 1.7
    body.mesh = mesh
    body.position.y = 0.9
    body.material_override = _material(Color(0.78, 0.55, 0.36))
    player.add_child(body)

    camera_pivot = Node3D.new()
    camera_pivot.position.y = 1.55
    player.add_child(camera_pivot)
    camera = Camera3D.new()
    camera.position = Vector3(0, 0.15, 0)
    camera.current = true
    camera_pivot.add_child(camera)

func _build_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(root)

    ui_label = Label.new()
    ui_label.position = Vector2(16, 14)
    ui_label.add_theme_font_size_override("font_size", 18)
    ui_label.add_theme_color_override("font_color", Color.WHITE)
    root.add_child(ui_label)

    message_label = Label.new()
    message_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    message_label.position.y = 92
    message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    message_label.add_theme_font_size_override("font_size", 18)
    root.add_child(message_label)

    var buttons := VBoxContainer.new()
    buttons.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    buttons.position = Vector2(-190, -250)
    buttons.size = Vector2(180, 230)
    buttons.add_theme_constant_override("separation", 8)
    root.add_child(buttons)
    _add_button(buttons, "🫗 Черпать", _scoop)
    _add_button(buttons, "💸 Продать", _sell)
    _add_button(buttons, "🏪 Улучшения", _open_shop)
    _add_button(buttons, "🌦 Погода", _show_weather)
    _add_button(buttons, "💾 Сохранить", _save_game)

    move_pad = Control.new()
    move_pad.position = Vector2(24, -170)
    move_pad.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
    move_pad.size = Vector2(145, 145)
    root.add_child(move_pad)
    var pad_bg := ColorRect.new()
    pad_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    pad_bg.color = Color(0.6, 0.9, 1.0, 0.22)
    move_pad.add_child(pad_bg)
    move_pad.gui_input.connect(_on_move_pad_input)

    look_area = Control.new()
    look_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    look_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(look_area)
    root.gui_input.connect(_on_look_input)

    shop_panel = PanelContainer.new()
    shop_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    shop_panel.position = Vector2(-220, -180)
    shop_panel.size = Vector2(440, 360)
    shop_panel.visible = false
    root.add_child(shop_panel)

func _add_button(parent: VBoxContainer, title: String, callback: Callable) -> void:
    var button := Button.new()
    button.text = title
    button.custom_minimum_size = Vector2(170, 42)
    button.pressed.connect(callback)
    parent.add_child(button)

func _on_move_pad_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            _update_move(event.position)
        else:
            joystick_vector = Vector2.ZERO
    elif event is InputEventScreenDrag:
        _update_move(event.position)

func _update_move(local_position: Vector2) -> void:
    var center := move_pad.size * 0.5
    joystick_vector = ((local_position - center) / (move_pad.size.x * 0.35)).limit_length(1.0)

func _on_look_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            look_touch = event.index
            last_look = event.position
        elif event.index == look_touch:
            look_touch = -1
    elif event is InputEventScreenDrag and event.index == look_touch:
        var delta := event.position - last_look
        last_look = event.position
        yaw -= delta.x * touch_look_sensitivity
        pitch = clampf(pitch - delta.y * touch_look_sensitivity, -0.75, 0.45)

func _box(label: String, pos: Vector3, size: Vector3, color: Color) -> void:
    var body := StaticBody3D.new()
    body.name = label
    body.position = pos
    var mesh_instance := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    mesh_instance.mesh = mesh
    mesh_instance.material_override = _material(color)
    body.add_child(mesh_instance)
    var shape := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size = size
    shape.shape = box
    body.add_child(shape)
    add_child(body)

func _make_kiosk(pos: Vector3, roof_color: Color, title: String) -> void:
    _box(title + " корпус", pos + Vector3(0, 1.0, 0), Vector3(2.2, 2.0, 1.4), Color(0.45, 0.28, 0.16))
    _box(title + " крыша", pos + Vector3(0, 2.15, 0), Vector3(2.6, 0.3, 1.8), roof_color)
    _box(title + " окно", pos + Vector3(0, 1.15, -0.72), Vector3(0.85, 0.75, 0.08), Color(0.08, 0.15, 0.18))
    # Временный продавец — отдельный объект, позже заменим моделью персонажа.
    _box(title + " продавец", pos + Vector3(0, 0.95, -0.95), Vector3(0.45, 1.0, 0.3), Color(0.82, 0.64, 0.42))

func _make_tree(pos: Vector3, scale_value: float) -> void:
    _box("Tree trunk", pos + Vector3(0, scale_value, 0), Vector3(0.28, 2.0 * scale_value, 0.28), Color(0.25, 0.15, 0.08))
    var crown := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 1.25 * scale_value
    sphere.height = 2.5 * scale_value
    crown.mesh = sphere
    crown.position = pos + Vector3(0, 3.0 * scale_value, 0)
    crown.material_override = _material(Color(0.10, 0.34, 0.18))
    add_child(crown)

func _material(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.88
    return material

func _capacity() -> float:
    return CAPACITIES[cap_index]

func _is_on_pier() -> bool:
    return absf(player.global_position.x) <= 2.15 and player.global_position.z >= -5.5 and player.global_position.z <= 10.0

func _scoop() -> void:
    if not _is_on_pier():
        _notify("Набирать воду можно только с деревянного пирса")
        return
    if lake <= 0.0:
        _notify("Водоём уже осушен!")
        return
    if tank >= _capacity():
        _notify("Бак полон — продай воду или улучши ёмкость")
        return
    var amount := minf(minf(_capacity() - tank, maxf(0.05, _capacity() * 0.2)), lake)
    tank += amount
    lake -= amount
    collected += amount
    _refresh_ui()
    _notify("Набрано %.2f л воды" % amount)

func _sell() -> void:
    if tank <= 0.0:
        _notify("Сначала набери воду")
        return
    var earned := tank * (1.0 + filter_level * 0.75)
    cash += earned
    sold += tank
    tank = 0.0
    _refresh_ui()
    _notify("Продано: +%.2f ₽" % earned)

func _open_shop() -> void:
    shop_panel.visible = true
    var content := VBoxContainer.new()
    content.add_child(_make_label("🏪 Магазин улучшений"))
    var cap_button := Button.new()
    if cap_index < CAPACITIES.size() - 1:
        cap_button.text = "Бак: %.2f → %.2f л — %d ₽" % [_capacity(), CAPACITIES[cap_index + 1], CAP_COSTS[cap_index + 1]]
        cap_button.pressed.connect(_buy_capacity)
        content.add_child(cap_button)
    var filter_button := Button.new()
    if filter_level < 5:
        filter_button.text = "Фильтр %d → %d — %d ₽" % [filter_level, filter_level + 1, FILTER_COSTS[filter_level + 1]]
        filter_button.pressed.connect(_buy_filter)
        content.add_child(filter_button)
    var close := Button.new()
    close.text = "Закрыть"
    close.pressed.connect(func(): shop_panel.visible = false)
    content.add_child(close)
    shop_panel.add_child(content)

func _make_label(value: String) -> Label:
    var label := Label.new()
    label.text = value
    return label

func _buy_capacity() -> void:
    if cap_index >= CAPACITIES.size() - 1:
        return
    var cost: int = CAP_COSTS[cap_index + 1]
    if cash < cost:
        _notify("Не хватает денег")
        return
    cash -= cost
    cap_index += 1
    _refresh_ui()
    _notify("Ёмкость улучшена")

func _buy_filter() -> void:
    if filter_level >= 5:
        return
    var cost: int = FILTER_COSTS[filter_level + 1]
    if cash < cost:
        _notify("Не хватает денег")
        return
    cash -= cost
    filter_level += 1
    _refresh_ui()
    _notify("Фильтр улучшен")

func _show_weather() -> void:
    if raining:
        _notify("Дождь ещё %.0f сек. +10 л/сек" % rain_left)
    else:
        _notify("Сейчас ясно. Возможен дождь через %.0f сек." % rain_timer)

func _refresh_ui() -> void:
    if not is_instance_valid(ui_label):
        return
    var weather_text := "🌧 Дождь" if raining else "☀️ Ясно"
    ui_label.text = "💧 Водоём: %s л\n🪣 Бак: %.2f / %.2f л\n💰 Деньги: %.2f ₽\n🧪 Фильтр: %d/5   %s\nДень: %d" % [
        _format_number(lake), tank, _capacity(), cash, filter_level, weather_text, days
    ]

func _format_number(value: float) -> String:
    return String.num(value, 2)

func _notify(text: String) -> void:
    if is_instance_valid(message_label):
        message_label.text = text
        get_tree().create_timer(2.2).timeout.connect(func():
            if is_instance_valid(message_label) and message_label.text == text:
                message_label.text = ""
        )

func _save_game() -> void:
    var data := {
        "lake": lake, "tank": tank, "cash": cash, "cap_index": cap_index,
        "filter_level": filter_level, "pump_level": pump_level,
        "collected": collected, "sold": sold, "days": days,
        "rain_timer": rain_timer, "raining": raining, "rain_left": rain_left
    }
    var file := FileAccess.open("user://savegame.json", FileAccess.WRITE)
    if file:
        file.store_string(JSON.stringify(data))

func _load_game() -> void:
    if not FileAccess.file_exists("user://savegame.json"):
        return
    var file := FileAccess.open("user://savegame.json", FileAccess.READ)
    if not file:
        return
    var parsed = JSON.parse_string(file.get_as_text())
    if typeof(parsed) != TYPE_DICTIONARY:
        return
    lake = float(parsed.get("lake", START_LAKE))
    tank = float(parsed.get("tank", 0.0))
    cash = float(parsed.get("cash", 0.0))
    cap_index = clampi(int(parsed.get("cap_index", 0)), 0, CAPACITIES.size() - 1)
    filter_level = clampi(int(parsed.get("filter_level", 0)), 0, 5)
    pump_level = clampi(int(parsed.get("pump_level", 0)), 0, 3)
    collected = float(parsed.get("collected", 0.0))
    sold = float(parsed.get("sold", 0.0))
    days = int(parsed.get("days", 1))
    rain_timer = float(parsed.get("rain_timer", 28.0))
    raining = bool(parsed.get("raining", false))
    rain_left = float(parsed.get("rain_left", 0.0))

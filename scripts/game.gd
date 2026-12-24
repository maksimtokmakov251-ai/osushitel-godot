
extends Node3D

const START_LAKE := 1000000.0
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

var rain_timer := 28.0
var rain_left := 0.0
var raining := false

var player: CharacterBody3D
var camera_pivot: Node3D
var camera: Camera3D

var joystick_vector := Vector2.ZERO
var look_touch := -1
var last_look := Vector2.ZERO
var yaw := 0.0
var pitch := -0.22
var touch_sensitivity := 0.004

var ui_label: Label
var message_label: Label
var shop_panel: PanelContainer
var shop_content: VBoxContainer
var move_pad: Control
var buttons_container: VBoxContainer

var ui_ready := false


func _ready() -> void:
    randomize()
    _build_ui()
    _notify("Загрузка игрового мира...")

    _build_world()
    _build_player()
    _load_game()

    ui_ready = true
    _refresh_ui()
    _notify("Добро пожаловать на водоём!")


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

    if is_instance_valid(player) and pump_level > 0:
        if _is_on_pier() and tank < _capacity() and lake > 0.0:
            var amount := minf(
                minf(_capacity() - tank, lake),
                0.015 * float(pump_level) * delta
            )
            tank += amount
            lake -= amount
            collected += amount

    if ui_ready:
        _refresh_ui()

    if Engine.get_process_frames() % 300 == 0:
        _save_game()


func _physics_process(delta: float) -> void:
    if not is_instance_valid(player) or not is_instance_valid(camera):
        return

    camera_pivot.rotation.y = yaw
    camera_pivot.rotation.x = pitch

    var forward := -camera.global_basis.z
    var right := camera.global_basis.x

    forward.y = 0.0
    right.y = 0.0
    forward = forward.normalized()
    right = right.normalized()

    var direction := (
        right * joystick_vector.x
        + forward * -joystick_vector.y
    ).normalized()

    player.velocity.x = direction.x * 4.2
    player.velocity.z = direction.z * 4.2

    if not player.is_on_floor():
        player.velocity.y -= 20.0 * delta

    player.move_and_slide()

    player.global_position.x = clampf(
        player.global_position.x, -2.0, 2.0
    )
    player.global_position.z = clampf(
        player.global_position.z, -5.0, 10.0
    )


# --------------------------------------------------
# ИГРОВОЙ МИР
# --------------------------------------------------

func _build_world() -> void:
    var world_env := WorldEnvironment.new()
    var env := Environment.new()

    env.background_mode = Environment.BG_SKY
    env.sky = Sky.new()
    env.sky.sky_material = ProceduralSkyMaterial.new()

    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.68, 0.78, 0.88)
    env.ambient_light_energy = 0.8

    world_env.environment = env
    add_child(world_env)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -32, 0)
    sun.light_energy = 1.3
    sun.shadow_enabled = true
    add_child(sun)

    _box(
        "Ground",
        Vector3(0, -0.35, 0),
        Vector3(180, 0.5, 180),
        Color(0.16, 0.34, 0.22)
    )

    _box(
        "Lake",
        Vector3(0, -0.05, -35),
        Vector3(160, 0.12, 88),
        Color(0.035, 0.30, 0.43)
    )

    _box(
        "Beach",
        Vector3(0, -0.04, 13),
        Vector3(150, 0.15, 14),
        Color(0.48, 0.38, 0.25)
    )

    # Пирс — единственное место набора воды.
    for i in range(12):
        _box(
            "Pier plank %d" % i,
            Vector3(0, 0.12, -5.0 + i * 1.2),
            Vector3(4.4, 0.22, 1.12),
            Color(0.39, 0.23, 0.12)
        )

    for z in [-5.0, -2.0, 1.0, 4.0, 7.0, 9.0]:
        for x in [-2.0, 2.0]:
            _box(
                "Pier post",
                Vector3(x, -0.55, z),
                Vector3(0.22, 1.4, 0.22),
                Color(0.25, 0.14, 0.08)
            )

    _make_kiosk(
        Vector3(-5.0, 0.0, 10.0),
        Color(0.10, 0.36, 0.52),
        "Магазин бака"
    )

    _make_kiosk(
        Vector3(5.0, 0.0, 10.0),
        Color(0.65, 0.34, 0.12),
        "Фильтрация"
    )

    for i in range(32):
        var x := -72.0 + float(i) * 4.65
        var z := 17.0 + sin(float(i) * 1.7) * 2.0
        _make_tree(
            Vector3(x, 0, z),
            0.8 + float(i % 4) * 0.12
        )


func _box(
    object_name: String,
    pos: Vector3,
    dimensions: Vector3,
    color: Color
) -> void:
    var body := StaticBody3D.new()
    body.name = object_name
    body.position = pos

    var mesh_instance := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = dimensions

    mesh_instance.mesh = mesh
    mesh_instance.material_override = _material(color)
    body.add_child(mesh_instance)

    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = dimensions
    collision.shape = shape
    body.add_child(collision)

    add_child(body)


func _make_kiosk(
    pos: Vector3,
    roof_color: Color,
    title: String
) -> void:
    _box(
        title + " корпус",
        pos + Vector3(0, 1.0, 0),
        Vector3(2.2, 2.0, 1.4),
        Color(0.45, 0.28, 0.16)
    )

    _box(
        title + " крыша",
        pos + Vector3(0, 2.15, 0),
        Vector3(2.6, 0.3, 1.8),
        roof_color
    )

    _box(
        title + " окно",
        pos + Vector3(0, 1.15, -0.72),
        Vector3(0.85, 0.75, 0.08),
        Color(0.08, 0.15, 0.18)
    )

    _box(
        title + " продавец",
        pos + Vector3(0, 0.95, -0.95),
        Vector3(0.45, 1.0, 0.3),
        Color(0.82, 0.64, 0.42)
    )


func _make_tree(pos: Vector3, scale_value: float) -> void:
    _box(
        "Tree trunk",
        pos + Vector3(0, scale_value, 0),
        Vector3(0.28, 2.0 * scale_value, 0.28),
        Color(0.25, 0.15, 0.08)
    )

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


# --------------------------------------------------
# ИГРОК И КАМЕРА
# --------------------------------------------------

func _build_player() -> void:
    player = CharacterBody3D.new()
    player.name = "Player"
    player.position = Vector3(0, 0.4, 7)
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
    camera.fov = 75.0
    camera_pivot.add_child(camera)

    camera_pivot.rotation.x = pitch
    camera_pivot.rotation.y = yaw


# --------------------------------------------------
# ИНТЕРФЕЙС
# --------------------------------------------------

func _build_ui() -> void:
    var layer := CanvasLayer.new()
    layer.name = "GameUI"
    add_child(layer)

    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_PASS
    layer.add_child(root)

    ui_label = Label.new()
    ui_label.position = Vector2(16, 14)
    ui_label.add_theme_font_size_override("font_size", 17)
    ui_label.add_theme_color_override("font_color", Color.WHITE)
    root.add_child(ui_label)

    message_label = Label.new()
    message_label.anchor_left = 0.2
    message_label.anchor_right = 0.8
    message_label.anchor_top = 0.08
    message_label.anchor_bottom = 0.08
    message_label.offset_top = 0
    message_label.offset_bottom = 55
    message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    message_label.add_theme_font_size_override("font_size", 20)
    message_label.add_theme_color_override("font_color", Color.WHITE)
    root.add_child(message_label)

    buttons_container = VBoxContainer.new()
    buttons_container.anchor_left = 1.0
    buttons_container.anchor_top = 1.0
    buttons_container.anchor_right = 1.0
    buttons_container.anchor_bottom = 1.0
    buttons_container.offset_left = -195
    buttons_container.offset_top = -270
    buttons_container.offset_right = -12
    buttons_container.offset_bottom = -12
    buttons_container.add_theme_constant_override("separation", 8)
    root.add_child(buttons_container)

    _add_button(buttons_container, "Набрать воду", _scoop)
    _add_button(buttons_container, "Продать воду", _sell)
    _add_button(buttons_container, "Улучшения", _open_shop)
    _add_button(buttons_container, "Погода", _show_weather)
    _add_button(buttons_container, "Сохранить", _save_game)

    move_pad = Control.new()
    move_pad.anchor_left = 0.0
    move_pad.anchor_top = 1.0
    move_pad.anchor_right = 0.0
    move_pad.anchor_bottom = 1.0
    move_pad.offset_left = 24
    move_pad.offset_top = -165
    move_pad.offset_right = 164
    move_pad.offset_bottom = -25
    root.add_child(move_pad)

    var pad_bg := ColorRect.new()
    pad_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    pad_bg.color = Color(0.5, 0.8, 1.0, 0.25)
    pad_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    move_pad.add_child(pad_bg)

    move_pad.gui_input.connect(_on_move_pad_input)

    shop_panel = PanelContainer.new()
    shop_panel.anchor_left = 0.5
    shop_panel.anchor_top = 0.5
    shop_panel.anchor_right = 0.5
    shop_panel.anchor_bottom = 0.5
    shop_panel.offset_left = -210
    shop_panel.offset_top = -170
    shop_panel.offset_right = 210
    shop_panel.offset_bottom = 170
    shop_panel.visible = false
    root.add_child(shop_panel)

    shop_content = VBoxContainer.new()
    shop_content.add_theme_constant_override("separation", 12)
    shop_panel.add_child(shop_content)


func _add_button(
    parent: VBoxContainer,
    title: String,
    callback: Callable
) -> void:
    var button := Button.new()
    button.text = title
    button.custom_minimum_size = Vector2(175, 43)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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


func _update_move(position: Vector2) -> void:
    var center := move_pad.size * 0.5
    joystick_vector = (
        (position - center) / (move_pad.size.x * 0.35)
    ).limit_length(1.0)


func _input(event: InputEvent) -> void:
    var viewport_size := get_viewport().get_visible_rect().size

    if event is InputEventScreenTouch:
        if event.pressed:
            if event.position.x > viewport_size.x * 0.35 \
            and event.position.x < viewport_size.x * 0.78:
                look_touch = event.index
                last_look = event.position
        elif event.index == look_touch:
            look_touch = -1

    elif event is InputEventScreenDrag:
        if event.index == look_touch:
            var difference := event.position - last_look
            last_look = event.position

            yaw -= difference.x * touch_sensitivity
            pitch = clampf(
                pitch - difference.y * touch_sensitivity,
                -0.85,
                0.35
            )


# --------------------------------------------------
# ИГРОВАЯ МЕХАНИКА
# --------------------------------------------------

func _capacity() -> float:
    return CAPACITIES[cap_index]


func _is_on_pier() -> bool:
    if not is_instance_valid(player):
        return false

    return (
        absf(player.global_position.x) <= 2.15
        and player.global_position.z >= -5.5
        and player.global_position.z <= 10.0
    )


func _scoop() -> void:
    if not _is_on_pier():
        _notify("Набирать воду можно только с пирса")
        return

    if lake <= 0.0:
        _notify("Водоём уже осушен!")
        return

    if tank >= _capacity():
        _notify("Бак полон! Продай воду или улучши бак")
        return

    var amount := minf(
        minf(_capacity() - tank, maxf(0.05, _capacity() * 0.2)),
        lake
    )

    tank += amount
    lake -= amount
    collected += amount

    _refresh_ui()
    _notify("Набрано %.2f л воды" % amount)


func _sell() -> void:
    if tank <= 0.0:
        _notify("Сначала набери воду")
        return

    var earned := tank * (1.0 + float(filter_level) * 0.75)

    cash += earned
    sold += tank
    tank = 0.0

    _refresh_ui()
    _notify("Продано: +%.2f ₽" % earned)


func _open_shop() -> void:
    shop_panel.visible = true

    for child in shop_content.get_children():
        child.queue_free()

    var title := Label.new()
    title.text = "МАГАЗИН УЛУЧШЕНИЙ"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 20)
    shop_content.add_child(title)

    if cap_index < CAPACITIES.size() - 1:
        var cap_button := Button.new()
        cap_button.text = "Бак: %.2f → %.2f л | %d ₽" % [
            _capacity(),
            CAPACITIES[cap_index + 1],
            CAP_COSTS[cap_index + 1]
        ]
        cap_button.pressed.connect(_buy_capacity)
        shop_content.add_child(cap_button)

    if filter_level < 5:
        var filter_button := Button.new()
        filter_button.text = "Фильтр %d → %d | %d ₽" % [
            filter_level,
            filter_level + 1,
            FILTER_COSTS[filter_level + 1]
        ]
        filter_button.pressed.connect(_buy_filter)
        shop_content.add_child(filter_button)

    var close_button := Button.new()
    close_button.text = "Закрыть"
    close_button.pressed.connect(_close_shop)
    shop_content.add_child(close_button)


func _close_shop() -> void:
    shop_panel.visible = false


func _buy_capacity() -> void:
    if cap_index >= CAPACITIES.size() - 1:
        return

    var cost: int = CAP_COSTS[cap_index + 1]

    if cash < float(cost):
        _notify("Не хватает денег")
        return

    cash -= float(cost)
    cap_index += 1

    _refresh_ui()
    _open_shop()
    _notify("Ёмкость бака улучшена!")


func _buy_filter() -> void:
    if filter_level >= 5:
        return

    var cost: int = FILTER_COSTS[filter_level + 1]

    if cash < float(cost):
        _notify("Не хватает денег")
        return

    cash -= float(cost)
    filter_level += 1

    _refresh_ui()
    _open_shop()
    _notify("Фильтр улучшен!")


func _show_weather() -> void:
    if raining:
        _notify("Дождь: ещё %.0f сек. +10 л/сек" % rain_left)
    else:
        _notify("Ясно. Дождь через %.0f сек." % rain_timer)


# --------------------------------------------------
# ИНФОРМАЦИЯ И СООБЩЕНИЯ
# --------------------------------------------------

func _refresh_ui() -> void:
    if not is_instance_valid(ui_label):
        return

    var weather := "ДОЖДЬ" if raining else "ЯСНО"

    ui_label.text = (
        "ВОДОЁМ: %s л\n" +
        "БАК: %.2f / %.2f л\n" +
        "ДЕНЬГИ: %.2f ₽\n" +
        "ФИЛЬТР: %d/5\n" +
        "ПОГОДА: %s"
    ) % [
        _format_number(lake),
        tank,
        _capacity(),
        cash,
        filter_level,
        weather
    ]


func _format_number(value: float) -> String:
    return String.num(value, 2)


func _notify(message: String) -> void:
    if not is_instance_valid(message_label):
        return

    message_label.text = message


# --------------------------------------------------
# СОХРАНЕНИЕ
# --------------------------------------------------

func _save_game() -> void:
    var data := {
        "lake": lake,
        "tank": tank,
        "cash": cash,
        "cap_index": cap_index,
        "filter_level": filter_level,
        "pump_level": pump_level,
        "collected": collected,
        "sold": sold,
        "rain_timer": rain_timer,
        "raining": raining,
        "rain_left": rain_left
    }

    var file := FileAccess.open(
        "user://savegame.json",
        FileAccess.WRITE
    )

    if file:
        file.store_string(JSON.stringify(data))
        _notify("Игра сохранена")
    else:
        _notify("Не удалось сохранить игру")


func _load_game() -> void:
    if not FileAccess.file_exists("user://savegame.json"):
        return

    var file := FileAccess.open(
        "user://savegame.json",
        FileAccess.READ
    )

    if not file:
        return

    var parsed = JSON.parse_string(file.get_as_text())

    if typeof(parsed) != TYPE_DICTIONARY:
        return

    lake = maxf(0.0, float(parsed.get("lake", START_LAKE)))
    tank = maxf(0.0, float(parsed.get("tank", 0.0)))
    cash = maxf(0.0, float(parsed.get("cash", 0.0)))

    cap_index = clampi(
        int(parsed.get("cap_index", 0)),
        0,
        CAPACITIES.size() - 1
    )

    filter_level = clampi(
        int(parsed.get("filter_level", 0)),
        0,
        5
    )

    pump_level = clampi(
        int(parsed.get("pump_level", 0)),
        0,
        3
    )

    collected = float(parsed.get("collected", 0.0))
    sold = float(parsed.get("sold", 0.0))
    rain_timer = float(parsed.get("rain_timer", 28.0))
    raining = bool(parsed.get("raining", false))
    rain_left = float(parsed.get("rain_left", 0.0))

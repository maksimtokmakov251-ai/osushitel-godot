extends Node3D
const Land=preload("res://scripts/land.gd")
const SAVE="user://delta20.json"
const NAMES=["Деревенский пруд","Лесное озеро","Затопленный карьер","Затопленная деревня","Водохранилище"]
const VOL=[10000.0,100000.0,1000000.0,10000000.0,100000000.0]
const CAPS=[0.25,1,5,20,100,500,2000,10000,50000,250000,1000000,5000000]
const POWER=[0,1,10,75,400,2000,12000,55000,240000]
const COST=[[6,36,180,850,4000,16000,80000,400000,2200000,12500000,64000000],[50,250,1000,5000,20000],[90,600,4500,36000,300000,2400000,18000000,150000000],[480,60000,2500000],[180,12000,600000],[18,1200,85000,900000]]
const ITEMS=["Бак","Фильтр","Насос","Трубопровод","База","Транспорт"]
const CARS=["Пешком","Тележка","Квадроцикл","Автоцистерна","Экскаватор"]
const SPEED=[5,6.6,10,13,7.5]
const RELICS=["Медная монета","Компас","Фонарь","Колокол","Рыболовная катушка","Подкова","Штурвал","Янтарь","Шахтёрская каска","Часы мастера","Образец руды","Самородок","Старый ключ","Почтовый рожок","Икона","Серебряный кубок","Жетон инженера","Барометр","Модель турбины","Золотой якорь"]
const SPOTS=[Vector2(-5,2.1),Vector2(-9,-12),Vector2(7,-14),Vector2(11,-23)]
const RARITY=["Обычная","Редкая","Эпическая","Легендарная"]
const INK=["91dfbe","70cafa","dda6ff","ffca56"]
const TIP=-18.45
const SELL=Vector2(-7,4.95)
const DOCK=Vector2(0,-18.43)
var zone=0
var volumes=VOL.duplicate()
var levels=[0,0,0,0,0,0]
var found=[0,0,0,0,0]
var traded=[0,0,0,0,0]
var cash=0.0
var tank=0.0
var total=0.0
var xp=0
var orders=0
var daily=0
var clock=40.0
var rain=0.0
var dry=88.0
var muted=false
var light_mode=false
var selected=0
var riding=false
var routing=""
var last_scoop=-10.0
var dip_target=Vector3.ZERO
var dip_origin=Vector3.ZERO
var dip_mesh=Node3D.new()
var t=0.0
var autosave=0.0
var ambience=preload("res://scripts/ambience.gd").new()
var paused_at=0.0
var tick=0.0
var note_time=0.0
var pos=Vector2(0,-16.0)
var pier=true
var speed=0.0
var yaw=0.0
var pitch=-0.35
var follow_water=false
var basin=preload("res://scripts/lake.gd").new()
var bucket=preload("res://scripts/bucket.gd").new()
var camera=Camera3D.new()
var world=Environment.new()
var sky_mat=ProceduralSkyMaterial.new()
var sun=DirectionalLight3D.new()
var land
var crates=[]
var vehicle
var rain_particles=CPUParticles3D.new()
var joystick_vector=Vector2.ZERO
var joystick_touch=-1
var look_touch=-1
var last_look=Vector2.ZERO
var mouse_look=false
var joystick_base:Panel
var joystick_knob:Panel
var ui=Control.new()
var shop_panel=ColorRect.new()
var menu=VBoxContainer.new()
var page=0
var stats:Label
var status:Label
var message:Label
var dot:Label
var action:Button
var travel:Button
var ride:Button
var bar:ProgressBar
var sounds={}
var loaded=false

func _ready():
    get_tree().quit_on_go_back=false
    _setup_input_map()
    add_child(ambience)
    load_progress()
    reset_day()
    add_child(basin)
    add_child(camera)
    camera.current=true
    camera.near=0.045
    camera.far=180
    camera.fov=75
    camera.add_child(bucket)
    lighting()
    interface()
    build()
    var income=offline()
    sync_scene()
    update_ui()
    loaded=true
    if income>0: notify("Станция заработала за время отсутствия  +"+num(income)+" ₽")
    elif zone==2 and not FileAccess.file_exists(SAVE): notify("Прогресс 1.4 перенесён в карьер. Другие места — в карте.")
    else: notify("Слева — ходьба. Проведи справа для обзора.")
    _save_game()

func lighting():
    var sky=Sky.new()
    sky.sky_material=sky_mat
    world.sky=sky
    world.background_mode=Environment.BG_SKY
    world.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    world.ambient_light_color=Color("e1f3ff")
    world.fog_enabled=true
    world.fog_density=0.004
    world.fog_sky_affect=0.16
    world.tonemap_mode=Environment.TONE_MAPPER_LINEAR
    var e=WorldEnvironment.new()
    e.environment=world
    add_child(e)
    sun.directional_shadow_max_distance=36
    sun.shadow_bias=0.08
    add_child(sun)
    rain_particles.amount=230
    rain_particles.lifetime=0.72
    rain_particles.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
    rain_particles.emission_box_extents=Vector3(6,0.2,6)
    rain_particles.direction=Vector3(0.08,-1,0)
    rain_particles.spread=3
    rain_particles.initial_velocity_min=10
    rain_particles.initial_velocity_max=14
    var drop=BoxMesh.new()
    drop.size=Vector3(0.014,0.24,0.014)
    var m=StandardMaterial3D.new()
    m.albedo_color=Color("add6dc")
    drop.material=m
    rain_particles.mesh=drop
    rain_particles.emitting=false
    add_child(rain_particles)

func weather():
    var daylight=0.5+0.5*sin(clock*TAU/240)
    var warm=1-absf(daylight*2-1)
    var wet=rain>0
    var horizon=Color("44648a").lerp(Color("bfe9fa"),daylight).lerp(Color("ffaa75"),warm*warm)
    if wet: horizon=Color("91aabc")
    world.fog_light_color=horizon
    world.fog_density=0.012 if wet else 0.0038
    sky_mat.sky_top_color=Color("14264c").lerp(Color("2089d3"),daylight)
    sky_mat.sky_horizon_color=horizon
    sky_mat.ground_horizon_color=horizon
    sky_mat.sun_angle_max=7
    world.ambient_light_energy=0.29+daylight*0.22
    sun.light_energy=(0.12+0.51*daylight)*(0.59 if wet else 1.0)
    sun.light_color=Color("fff1d2").lerp(Color("ff9856"),warm*0.7)
    sun.rotation_degrees=Vector3(-9-50*daylight,-35+clock/240*360,0)
    rain_particles.emitting=wet and not light_mode

func build():
    if land:
        remove_child(land)
        land.queue_free()
    land=Land.new()
    add_child(land)
    land.build(zone,levels)
    crates.clear()
    for i in 4:
        var p=spot(i)
        var chest=Node3D.new()
        land.add_child(chest)
        chest.position=Vector3(p.x,bed(p),p.y)
        land.model(chest,"b","80402b",Vector3(0,0.25,0),Vector3(1.02,0.5,0.72))
        for x in [-0.34,0.34]: land.model(chest,"b",INK[i],Vector3(x,0.27,0),Vector3(0.11,0.56,0.77))
        land.model(chest,"b",Land.GOLD,Vector3(0,0.31,0.38),Vector3(0.15,0.19,0.08))
        var signal_mark=land.model(chest,"b",INK[i],Vector3(0,1.3,0),Vector3.ONE*0.28)
        signal_mark.rotation.z=PI/4
        crates.append(chest)
    if vehicle:vehicle.queue_free()
    vehicle=Node3D.new()
    add_child(vehicle)
    if dip_mesh.get_parent()==null:
        add_child(dip_mesh)
        var can=land.model(dip_mesh,"c","197a8d",Vector3.ZERO,Vector3(0.31,0.22,0.31))
        can.mesh.top_radius=0.56
        can.mesh.cap_top=false
        can.material_override.cull_mode=BaseMaterial3D.CULL_DISABLED
        land.model(dip_mesh,"c",Land.GOLD,Vector3(0,0.04,0),Vector3(0.342,0.035,0.342)).mesh.cap_top=false
        var rim=TorusMesh.new()
        rim.inner_radius=0.156
        rim.outer_radius=0.18
        land.model(dip_mesh,"s",Land.WHITE,Vector3.UP*0.11,Vector3.ONE).mesh=rim
        land.model(dip_mesh,"c",Land.GLASS,Vector3.UP*0.073,Vector3(0.31,0.008,0.31))
        dip_mesh.hide()
    var k=selected
    if k:
        var color=Land.GOLD if k==4 else Land.RED
        land.model(vehicle,"b",color,Vector3(0,0.51,0),Vector3(1.26,0.38,1.83))
        for x in [-0.68,0.68]:
            for z in [-0.57,0.57]:
                land.model(vehicle,"c",Land.DARK,Vector3(x,0.31,z),Vector3(0.62,0.25,0.62)).rotation.z=PI/2
        if k==3:land.model(vehicle,"c",Land.GLASS,Vector3(0,1,0.42),Vector3(1.03,1.32,1.03)).rotation.x=PI/2
        if k==4:
            land.model(vehicle,"b",color,Vector3(0.48,1.16,-0.56),Vector3(0.18,1.88,0.2)).rotation.x=-0.68
            land.model(vehicle,"b",Land.DARK,Vector3(0.48,1.39,-1.47),Vector3(0.55,0.49,0.62))
        land.model(vehicle,"b",Land.DARK,Vector3(0,0.94,-0.61),Vector3(1.17,0.14,0.15))
        vehicle.position=Vector3(3,0.07,9)
    quality()
    weather()
    sync_scene()

func quality():
    sun.shadow_enabled=not light_mode
    get_viewport().scaling_3d_scale=0.7 if light_mode else 1.0
    get_viewport().msaa_3d=Viewport.MSAA_DISABLED if light_mode else Viewport.MSAA_2X

func spot(i):
    if i==3 or zone==0:return SPOTS[i]
    var center=Vector2(0,-19)
    var a=SPOTS[i]-center
    var b=Vector2(a.x/39,a.y/23.5).rotated(zone*0.59)
    if absf(b.x)<0.12:b.x=0.14
    return center+b*Vector2(39,23.5)

func bed(p)->float:
    var r=Vector2(p.x/39,(p.y+19)/23.5).length_squared()
    return -0.07+5*(r-1) if r<1 else 0.06

func sync_scene():
    basin.sync(volumes[zone]/VOL[zone])
    for i in 4:
        crates[i].visible=uncovered(i) and not (found[zone] & (1<<i))
    if not pier and flooded(pos):
        pos=SELL
        routing=""
        notify("Вода поднялась. Ты снова на берегу.")
    var floor_y=0.095 if pier else bed(pos)
    if riding:
        vehicle.position=Vector3(pos.x,floor_y,pos.y)
        vehicle.rotation.y=yaw
    camera.position=Vector3(pos.x,floor_y+(1.97 if riding else 1.55),pos.y)
    if follow_water and at_edge() and not riding and volumes[zone]>0 and routing=="":
        pitch=draw_angle()
    camera.rotation=Vector3(pitch,yaw,0)
    if riding:
        camera.position+=Vector3(0,1.42,3.8).rotated(Vector3.UP,yaw)
        camera.rotation.x=clampf(pitch-0.31,-0.87,-0.16)
    bucket.visible=not riding and not shop_panel.visible and not dip_mesh.visible
    rain_particles.position=camera.position+Vector3.UP*4
    bucket.update_pose(0,tank/capacity(),speed)

func uncovered(i)->bool:
    return volumes[zone]<=0 or bed(spot(i))>basin.surface.position.y+0.035

func flooded(p)->bool:
    return volumes[zone]>0 and bed(p)<basin.surface.position.y+0.026

func at_edge()->bool:
    return pier and pos.y<=TIP+1.05 and absf(pos.x)<1.17

func can_draw()->bool:
    if not at_edge() or riding or volumes[zone]<=0:return false
    var ray=-camera.global_basis.z
    if ray.y>=-0.02 or ray.z>=-0.02:return false
    var eye=camera.global_position
    var deck_hit=eye+ray*((0.095-eye.y)/ray.y)
    if deck_hit.z>TIP or absf(deck_hit.x)>=1.25:return false
    var exit_x=eye.x+ray.x*(TIP-eye.z)/ray.z
    if absf(exit_x)>1.21:return false
    var hit=eye+ray*((basin.surface.position.y-eye.y)/ray.y)
    var target=Vector2(hit.x,hit.z)
    return hit.z<TIP and pos.distance_to(target)<3.6 and bed(target)<basin.surface.position.y

func aim():
    if not at_edge() or volumes[zone]<=0:return
    pos=DOCK
    yaw=0
    follow_water=true
    sync_scene()

func draw_angle():
    var depth=1.645-basin.surface.position.y
    return -atan2(depth,minf(2.2,0.57+volumes[zone]/VOL[zone]*4.0))

func walk(q:Vector2):
    if absf(q.x)>37 or q.y>27 or q.y< -43:return
    var next=pier
    if pier:
        if q.y>=5.4:next=false
        elif absf(q.x)>1.12 or q.y<TIP+0.012:return
    elif q.y<5.4 and q.y>TIP-0.25 and absf(q.x)<1.65:
        if pos.y>=5.4 and absf(q.x)<1.12:next=true
        else:return
    if not next:
        if flooded(q):return
        if absf(q.x+17)<1.36 and q.y> -3 and q.y<5.53:return
        if absf(q.x-11)<3.1 and q.y < -24.9 and q.y> -25.7:return
        if absf(absf(q.x-11)-2)<0.76 and absf(q.y+23)<2.1:return
        if absf(absf(q.x)-7)<2.33 and q.y>5.38 and q.y<11.2:return
        if levels[4] and absf(q.x)<2.8 and absf(q.y-18)<2.8:return
        if levels[2] and absf(q.x-2.35)<1.0 and absf(q.y-6)<1.0:return
        if zone==3:
            for i in 5:
                if absf(q.x-(-14+i*6))<2.77 and absf(q.y+26+i%2*6)<2.61:return
    pier=next
    pos=q

func _physics_process(delta):
    if not loaded or shop_panel.visible:return
    var move=Input.get_vector("move_left","move_right","move_forward","move_back")
    if joystick_vector.length()>0.09:move=joystick_vector
    if move.length()>0.05:
        routing=""
        follow_water=false
    if routing!="":follow_water=false
    var dir=move.rotated(-yaw)
    var pace=SPEED[selected] if riding else 5.2
    if routing!="":
        var goal=DOCK if routing=="dock" else SELL
        var corner=Vector2(0,5.8)
        if routing=="sell":
            goal=corner if pier else Vector2(-7,5.18)
        elif not pier and (absf(pos.x)>0.09 or pos.y>6):
            goal=corner
        var delta_pos=goal-pos
        if delta_pos.length()<0.11 and ((pier and routing=="dock") or (not pier and routing=="sell")):
            routing=""
            pos=goal
            yaw=0 if pier else PI
            pitch=-0.18
            if pier and not riding:aim()
            sync_scene()
            return
        dir=delta_pos.normalized()
        pace=minf(pace*1.48,delta_pos.length()/maxf(delta,0.001))
        yaw=lerp_angle(yaw,atan2(-dir.x,-dir.y),minf(delta*8,1))
        pitch=-0.15
    elif Input.is_action_pressed("sprint"):pace*=1.35
    var prev=pos
    var step=dir*pace*delta
    walk(pos+Vector2(step.x,0))
    walk(pos+Vector2(0,step.y))
    speed=prev.distance_to(pos)/maxf(delta,0.001)
    if speed<0.01 and routing!="":routing=""
    sync_scene()

func shortcut():
    if routing!="":
        routing=""
    elif pier:
        routing="sell"
    elif near_sale():
        routing="dock"
    else:
        pos=Vector2(0,5.8)
        yaw=0
        pitch=-0.16
        sync_scene()
        notify("У начала пирса")
    _reset_controls()

func route():
    if routing!="":routing=""
    elif not pier and not near_sale() and (absf(pos.x)>1.25 or pos.y>5.9):
        pos=Vector2(0,5.8)
        yaw=0
        pitch=-0.16
        notify("Возвращение к началу пирса")
    elif pier and (tank>0 or volumes[zone]<=0):routing="sell"
    else:routing="dock"
    _reset_controls()
    sync_scene()

func near_sale():return pos.distance_to(SELL)<2.7

func toggle_car():
    if levels[5]==0:
        show_page(0)
        return
    riding=not riding
    follow_water=false
    routing=""
    if not riding:
        vehicle.position=Vector3(3,0.07,9)
        notify("Пешком • транспорт на стоянке")
    else:notify(CARS[selected]+" • управляй джойстиком")
    sync_scene()
    update_ui()

func capacity()->float:return CAPS[levels[0]]*[1,1.25,1.5,2,2][levels[5]]
func price()->float:return 12*(1+0.35*levels[1])*(1.0+0.05*zone+0.15*sin(clock*TAU/120))
func rate()->float:return POWER[levels[2]]*(1+levels[4]*0.5)
func daily_id()->int:return int(Time.get_unix_time_from_system()/86400)
func needed()->float:return 0.5*pow(4,mini(orders,12)) if orders<13 else 20000000.0*(orders-12)
func reward()->float:return maxf(12,needed()*6)
func cleared(i)->bool:return volumes[i]<=0 and found[i]!=0
func finished()->bool:
    for i in 5:
        if not cleared(i):return false
    return true

func take_water(wanted:float,auto_sale=false)->float:
    var amount=minf(volumes[zone],wanted)
    if not auto_sale:amount=minf(amount,maxf(0,capacity()-tank))
    if amount<=0:return 0
    if volumes[zone]-amount<0.000001:amount=volumes[zone]
    volumes[zone]=maxf(0,volumes[zone]-amount)
    var income=0.0
    if auto_sale:
        income=amount*price()*(0.5+levels[3]*0.15)
        total+=amount
        day_sold+=amount
        cash+=income
    else:tank+=amount
    if volumes[zone]<=0:
        rain=0
        notify("Вода ушла! "+("Открой карту" if found[zone] else "Найди сундук на дне"))
        xp+=50
        _save_game()
    return income

func pump(delta):
    if not levels[2] or volumes[zone]<=0:return
    if levels[3]>0:take_water(rate()*delta,true)
    elif at_edge() and not riding:take_water(rate()*delta)

var last_seen=0.0
func offline():
    if last_seen<=0 or not levels[4] or not levels[3]:return 0.0
    var dt=clampf(Time.get_unix_time_from_system()-last_seen,0,levels[4]*1200)
    return take_water(rate()*dt*0.25,true)

func nearest()->int:
    var idx=-1
    var best=999.0
    for i in 4:
        if not crates[i].visible:continue
        var distance=pos.distance_to(spot(i))
        if distance<best:
            best=distance
            idx=i
    return idx

func nearby()->int:
    if pier:return -1
    var i=nearest()
    if i<0:return -1
    return i if pos.distance_to(spot(i))<(4.2 if riding and selected==4 else 1.85) else -1

func action_press():
    if routing!="":
        routing=""
        return
    var i=nearby()
    if i>=0:
        found[zone]|=1<<i
        xp+=15*(i+1)
        cash+=VOL[zone]*0.03*(i+1)
        sound("chest")
        notify(RELICS[zone*4+i]+"  •  "+RARITY[i]+"  +"+num(VOL[zone]*0.03*(i+1))+" ₽")
        sync_scene()
        _save_game()
    elif near_sale():
        if tank<=0:show_page(2)
        else:
            var gain=tank*price()
            cash+=gain
            total+=tank
            day_sold+=tank
            tank=0
            xp+=3
            notify("Приёмщик Антон: «Беру!»  +"+num(gain)+" ₽")
            sound("sell")
            _save_game()
    elif pos.distance_to(Vector2(7,5))<2.8:show_page(0)
    elif volumes[zone]<=0:show_page(1 if found[zone] else 2)
    elif pier and tank>=capacity()-0.00001:route()
    elif at_edge() and riding:toggle_car()
    elif at_edge() and not can_draw():aim()
    elif can_draw() and tank<capacity()-0.00001:
        if t-last_scoop<0.7:return
        take_water(maxf(0.25,capacity()/3))
        last_scoop=t
        var ray=-camera.global_basis.z
        var hit=camera.position+ray*((basin.surface.position.y-camera.position.y)/ray.y)
        dip_target=hit
        dip_origin=camera.to_global(Vector3(0,-0.23,-0.63))
        basin.water.set_shader_parameter("impact",Vector2(hit.x,hit.z+19))
        bucket.motion=0.96
        sound("scoop")
        sync_scene()
    else:route()
    update_ui()

func purchase(i):
    if levels[i]>=COST[i].size():return
    if i==3 and levels[2]==0:
        notify("Сначала купи насос")
        return
    var cost=COST[i][levels[i]]
    if cash<cost:
        notify("Не хватает "+num(cost-cash)+" ₽")
        return
    cash-=cost
    levels[i]+=1
    if i==5:selected=levels[5]
    xp+=8
    if i>=2:build()
    sound("buy")
    _save_game()
    show_page(0)
    notify(ITEMS[i]+"  •  "+benefit(i,levels[i]))

func change_site(i):
    last_scoop=-10.0
    follow_water=false
    dip_mesh.hide()
    if i>0 and not cleared(i-1) and not visited[i]:return
    zone=i
    visited[i]=true
    rain=0
    dry=88
    routing=""
    riding=false
    pier=true
    pos=Vector2(0,-16)
    yaw=0
    pitch=-0.35
    build()
    _close_shop()
    notify(NAMES[i]+"  •  "+num(volumes[i])+" л")
    _save_game()

func _process(delta):
    if not loaded:return
    t+=delta
    var elapsed=t-last_scoop
    if elapsed<2:basin.water.set_shader_parameter("age",elapsed-0.32)
    dip_mesh.visible=elapsed<0.68 and not shop_panel.visible and not riding and at_edge() and routing==""
    if dip_mesh.visible:
        var w=sin(PI*elapsed/0.68)
        dip_mesh.position=dip_origin.lerp(dip_target,w)+Vector3.UP*0.12*sin(2*PI*elapsed/0.68)
        dip_mesh.rotation.x=-0.65*w
        dip_mesh.get_child(3).visible=elapsed>=0.32
    bucket.visible=not riding and not shop_panel.visible and not dip_mesh.visible
    clock=fmod(clock+delta,240)
    tick+=delta
    autosave+=delta
    note_time-=delta
    if note_time<=0:message.text=""
    if volumes[zone]>0:
        if rain>0:
            rain=maxf(0,rain-delta)
            volumes[zone]=minf(VOL[zone],volumes[zone]+delta*minf(10,VOL[zone]/20000))
        else:
            dry-=delta
            if dry<=0:
                dry=randf_range(92,155)
                rain=randf_range(9,18)
                notify("Ливень • уровень воды растёт")
        pump(delta)
    ambience.mix_scene(delta,muted,rain>0,riding and speed>0.1,volumes[zone]>0 and levels[2] and (levels[3] or at_edge()),pier or bed(pos)<0)
    land.animate(t,levels[2]>0 and volumes[zone]>0 and (levels[3] or at_edge()))
    for i in 4:
        if crates[i].visible:
            crates[i].get_child(4).position.y=1.35+sin(t*3)*0.15
            crates[i].get_child(4).rotation.y=t*1.6
    bucket.update_pose(delta,tank/capacity(),speed)
    if tick>=0.15:
        tick=0
        weather()
        sync_scene()
        update_ui()
    if autosave>=10:
        reset_day()
        autosave=0
        _save_game()

var visited=[true,false,false,false,false]
func _save_game()->bool:
    if not loaded:return false
    var file=FileAccess.open(SAVE+".tmp",FileAccess.WRITE)
    if not file:return false
    var data={"version":20,"time":Time.get_unix_time_from_system()}
    for key in ["zone","selected","volumes","levels","cash","tank","total","xp","orders","daily","clock","rain","dry","muted","light_mode","found","traded","visited","day_sold","day_stamp","target"]:
        data[key]=get(key)
    file.store_string(JSON.stringify(data))
    file.close()
    return DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE+".tmp"),ProjectSettings.globalize_path(SAVE))==OK

func load_progress():
    for path in [SAVE,"user://savegame_v1.json","user://savegame.json"]:
        if not FileAccess.file_exists(path):continue
        var d=JSON.parse_string(FileAccess.get_file_as_string(path))
        if not d is Dictionary:continue
        if path==SAVE:
            if d.get("version")!=20:continue
            zone=clampi(int(d.zone),0,4)
            last_seen=float(d.time)
            day_sold=float(d.get("day_sold",0))
            day_stamp=int(d.get("day_stamp",0))
            target=float(d.get("target",0.5))
            for key in ["xp","orders","daily"]:set(key,int(d[key]))
            for key in ["clock","rain","dry"]:set(key,float(d[key]))
            muted=d.muted
            light_mode=d.light_mode
            for i in 5:
                found[i]=int(d.found[i])
                traded[i]=int(d.traded[i])
                volumes[i]=clampf(float(d.volumes[i]),0,VOL[i])
                visited[i]=d.visited[i]
            for i in 6:levels[i]=clampi(int(d.levels[i]),0,COST[i].size())
            selected=clampi(int(d.get("selected",levels[5])),mini(1,levels[5]),levels[5])
        else:
            zone=2
            visited=[true,true,true,false,false]
            volumes[2]=clampf(float(d.get("lake",1000000)),0,1000000)
            levels[0]=clampi(int(d.get("cap_index",0)),0,8)
            levels[1]=clampi(int(d.get("filter_level",0)),0,5)
            levels[2]=clampi(int(d.get("pump_level",0)),0,3)
        tank=clampf(float(d.get("tank",0)),0,capacity())
        cash=maxf(0,float(d.get("cash",0)))
        total=maxf(0,float(d.get("total",d.get("sold",0))))
        return

func sound(key):
    if muted:return
    if not sounds.has(key):
        var stream=AudioStreamWAV.new()
        stream.format=AudioStreamWAV.FORMAT_16_BITS
        stream.mix_rate=22050
        var data=PackedByteArray()
        var noise=0.0
        for j in 8800:
            var f=j/22050.0
            noise=lerpf(noise,randf_range(-1,1),0.29)
            var v=noise*exp(-f*6.0)+sin(TAU*f*(390+600*f))*exp(-f*12)*0.29
            if key!="scoop":
                var hz=1280 if key=="sell" else (890 if key=="buy" else 610)
                v=(sin(TAU*f*hz)+0.4*sin(TAU*f*hz*2.52))*exp(-f*16)*0.38
            var value=int(v*13000)
            data.append(value&255)
            data.append((value>>8)&255)
        stream.data=data
        var speaker=AudioStreamPlayer.new()
        speaker.stream=stream
        add_child(speaker)
        sounds[key]=speaker
    sounds[key].play()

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
        if event.keycode == KEY_TAB:show_page(0)
        if event.keycode == KEY_E and not shop_panel.visible:action_press()
        if event.keycode == KEY_R and not shop_panel.visible:route()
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
    if what==NOTIFICATION_APPLICATION_PAUSED:
        paused_at=Time.get_unix_time_from_system()
    if what==NOTIFICATION_APPLICATION_RESUMED and loaded and paused_at>0:
        last_seen=paused_at
        paused_at=0.0
        var gain=offline()
        if gain>0:
            notify("Доход станции  +"+num(gain)+" ₽")
            _save_game()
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
func _apply_look(delta_position: Vector2) -> void:
    follow_water=false
    yaw -= delta_position.x * 0.0038
    pitch = clampf(pitch - delta_position.y * 0.0035, -1.535, 0.85)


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


const MINT="70eed1"
const PAPER="effaf8"
const AMBER="ffcc69"
const BG="102b38"
const TEAL="147969"
const SUB="aad1d9"
var budget:Label

func num(x)->String:
    if x>=1000000000:return String.num(x/1e9,2)+" млрд"
    if x>=1000000:return String.num(x/1e6,2)+" млн"
    if x>=10000:return String.num(x/1000,1)+" тыс."
    return String.num(x,2)

func place(c,x,y,w,h,ax=0.0,ay=0.0):
    c.anchor_left=ax
    c.anchor_right=ax
    c.anchor_top=ay
    c.anchor_bottom=ay
    c.offset_left=x
    c.offset_top=y
    c.offset_right=x+w
    c.offset_bottom=y+h
    return c

func label(parent,txt,size,c=PAPER,center=false):
    var l=Label.new()
    parent.add_child(l)
    l.text=txt
    l.add_theme_color_override("font_color",Color(c))
    l.add_theme_font_size_override("font_size",size)
    l.mouse_filter=Control.MOUSE_FILTER_IGNORE
    l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    if center:l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    return l

func card(l):
    l.add_theme_stylebox_override("normal",_panel_style(Color("09232fea"),Color("54818b"),14))
    return l

func btn(parent,txt,fn,c=BG,h=56):
    var b=Button.new()
    parent.add_child(b)
    b.text=txt
    b.focus_mode=Control.FOCUS_NONE
    b.custom_minimum_size.y=h
    b.add_theme_font_size_override("font_size",20)
    b.add_theme_color_override("font_color",Color(PAPER))
    b.add_theme_color_override("font_disabled_color",Color("95b9c3"))
    for state in ["normal","hover","pressed","disabled"]:
        var color=Color(c)
        if state=="pressed":color=color.darkened(0.26)
        if state=="hover":color=color.lightened(0.08)
        if state=="disabled":color=Color("213a48")
        b.add_theme_stylebox_override(state,_button_style(color,12))
    b.pressed.connect(fn)
    return b

func interface():
    var canvas=CanvasLayer.new()
    add_child(canvas)
    canvas.add_child(ui)
    ui.theme=Theme.new()
    ui.theme.default_font=preload("res://DejaVuSans.ttf")
    ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
    stats=place(card(label(ui,"",17)),26,20,350,125)
    bar=ProgressBar.new()
    ui.add_child(bar)
    bar.show_percentage=false
    bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
    bar.add_theme_stylebox_override("background",_button_style(Color("244552"),5))
    bar.add_theme_stylebox_override("fill",_button_style(Color(MINT),5))
    place(bar,36,125,330,10)
    status=place(card(label(ui,"",18,MINT,true)),-248,20,496,62,0.5)
    dot=place(label(ui,"+",33,PAPER,true),-18,-26,36,52,0.5,0.5)
    dot.add_theme_color_override("font_shadow_color",Color.BLACK)
    _build_joystick(ui)
    place(btn(ui,"Карта",show_page.bind(1)),-322,22,126,60,1)
    place(btn(ui,"Станция",show_page.bind(0),TEAL),-186,22,158,60,1)
    place(btn(ui,"Задания",show_page.bind(2)),-184,94,156,56,1)
    ride=place(btn(ui,"Транспорт",toggle_car),-242,-245,214,58,1,1)
    travel=place(btn(ui,"К берегу",shortcut),-242,-177,214,58,1,1)
    action=place(btn(ui,"Набрать воду",action_press,TEAL),-242,-108,214,79,1,1)
    ui.add_child(shop_panel)
    shop_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shop_panel.color=Color("061827d9")
    shop_panel.hide()
    var frame=Panel.new()
    shop_panel.add_child(frame)
    place(frame,-546,-322,1092,644,0.5,0.5)
    frame.add_theme_stylebox_override("panel",_panel_style(Color("0b2230"),Color("42717b"),22))
    label(frame,"ОСУШИТЕЛЬ    /    2.0",23,MINT).position=Vector2(28,19)
    budget=place(label(frame,"",21,AMBER,true),295,10,530,48)
    place(btn(frame,"В игру   ×",_close_shop,"245269"),886,11,184,56)
    for i in 6:
        place(btn(frame,["Станция","Карта","Задания","Коллекция","Настройки","Гараж"][i],show_page.bind(i)),22+i*176,80,167,56)
    frame.add_child(menu)
    place(menu,27,150,1038,454)
    menu.add_theme_constant_override("separation",7)
    message=place(card(label(ui,"",19,AMBER,true)),-392,-77,784,54,0.5,1)

func notify(txt):
    if not message:return
    message.text=txt
    message.show()
    note_time=3.0

func guide_to(goal,title):
    var off=goal-pos
    var a=wrapf(atan2(off.x,-off.y)+yaw,-PI,PI)
    var arrow="↑" if absf(a)<0.4 else ("←" if a<0 else "→")
    if absf(a)>2.6:arrow="↓"
    return "%s   %s   ·   %d м" % [arrow,title,roundi(off.length())]

func update_ui():
    var pct=100*(1-volumes[zone]/VOL[zone])
    bar.value=pct
    var state="Дождь" if rain>0 else ("Ночь" if clock>130 and clock<230 else "Ясно")
    stats.text="  %02d   %s\n  %s л   ·   %s%%   ·   %s\n  Бак  %s / %s л     %s ₽" % [zone+1,NAMES[zone],num(volumes[zone]),String.num(pct,1),state,num(tank),num(capacity()),num(cash)]
    if levels[3]>0 and volumes[zone]>0:
        stats.text=stats.text.replace(state,num(rate())+" л/с")
    budget.text=num(cash)+" ₽     •     Уровень "+str(1+floori(xp/100.0))+"     •     "+str(xp)+" XP"
    message.visible=note_time>0
    var sell=tank>=capacity()-0.00001
    var treasure=nearest()
    var txt="К краю"
    var g=guide_to(Vector2(0,5.8),"Пирс")
    if pier:g=guide_to(DOCK,"Край пирса")
    if sell:g=guide_to(SELL,"Киоск Антона")
    ride.text="Выйти" if riding else ("Транспорт" if levels[5]==0 else CARS[selected])
    travel.text="К берегу" if pier else ("К пирсу" if near_sale() else "На базу")
    travel.visible=routing=="" and (not pier or not sell or volumes[zone]<=0) and not (not pier and not near_sale() and nearby()<0 and volumes[zone]>0 and pos.distance_to(Vector2(7,5))>=2.8)
    if not pier and treasure>=0 and (not sell or volumes[zone]<=0):g=guide_to(spot(treasure),"Сундук")
    if routing!="":
        txt="Стоп"
        g="В пути  •  "+("Пирс" if routing=="dock" else "Киоск")
    elif nearby()>=0:
        txt="Раскопать" if riding and selected==4 else "Открыть сундук"
        g="Находка  •  "+RARITY[nearby()]
    elif near_sale():
        txt="Продать воду" if tank>0 else "Заказы"
        if tank>0 or treasure<0:
            g="Антон  •  "+num(price())+" ₽ за литр"
    elif pos.distance_to(Vector2(7,5))<2.8:
        txt="Мастерская"
        g="Механик Вера  •  улучшения"
    elif volumes[zone]<=0:
        txt="Карта" if found[zone] else "Задания"
        if pier:g="Вода ушла  •  вернись на берег"
        elif treasure<0:g="Место исследовано  •  открой карту"
        if finished():g="Победа  •  все пять водоёмов осушены"
    elif sell and pier:txt="К киоску"
    elif at_edge():
        if riding:
            txt="Выйти"
            g="Выйди из транспорта"
        elif can_draw():
            txt="Набрать воду"
            g="Вода в прицеле  •  набирай"
        else:
            txt="Навести"
            g="Посмотри вниз за край настила"
    elif not pier and not near_sale():txt="К пирсу" if absf(pos.x)<1.25 and pos.y<=5.9 else "На базу"
    status.text=g
    action.text=txt
    dot.add_theme_color_override("font_color",Color(MINT if can_draw() else PAPER))

func _close_shop():
    shop_panel.hide()
    _reset_controls()
    sync_scene()

func row(txt,caption,fn,enabled=true,h=58):
    var line=HBoxContainer.new()
    menu.add_child(line)
    var l=label(line,txt,19)
    l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    l.clip_text=true
    var b=btn(line,caption,fn,TEAL,h)
    b.custom_minimum_size.x=282
    b.disabled=not enabled
    return b

func benefit(i,n):
    match i:
        0:return num(CAPS[n])+" л"
        1:return "+"+str(35*n)+"% к цене"
        2:return num(POWER[n])+" л/с"
        3:return "автопродажа "+str(50+15*n)+"%" if n else "в бак"
        4:return "+"+str(n*50)+"% к насосу, офлайн "+str(n*20)+" мин"
        5:return CARS[n]
    return ""

func show_page(index):
    page=index
    _reset_controls()
    routing=""
    speed=0
    shop_panel.show()
    bucket.hide()
    message.hide()
    note_time=0
    for child in menu.get_children():
        menu.remove_child(child)
        child.queue_free()
    for i in 6:
        var b=menu.get_parent().get_child(i+3)
        b.add_theme_stylebox_override("normal",_button_style(Color(TEAL if i==index else BG),12))
    menu.add_theme_constant_override("separation",5 if page==0 else 7)
    if page==0:
        label(menu,"Вера  /  Насос качает у края пирса. Подключи трубы для работы по всей карте.",18,MINT)
        for i in 6:
            var n=levels[i]
            var maxed=n>=COST[i].size()
            var descr=ITEMS[i]+"  "+str(n)+"   •   "+benefit(i,n)
            if not maxed:descr+="   →   "+benefit(i,n+1)
            row(descr,"Максимум" if maxed else num(COST[i][n])+" ₽",purchase.bind(i),not maxed)
        label(menu,"Транспорт увеличивает бак. На базе насос работает офлайн с 25% мощности.",17,SUB)
    elif page==1:
        label(menu,"КАМПАНИЯ ЗАВЕРШЕНА" if finished() else "Осуши водоём и открой хотя бы один сундук, чтобы продолжить.",20,AMBER)
        for i in 5:
            var ok=i==0 or cleared(i-1) or visited[i]
            var title=("%02d   " % (i+1))+NAMES[i]+"   /   "+num(volumes[i])+" л   /   "+str(count_at(i))+" из 4"
            if cleared(i):title+="   •  Пройдено"
            row(title,"Ты здесь" if i==zone else ("Поехать" if ok else "Закрыто"),change_site.bind(i),i!=zone and ok,65)
        label(menu,"Деньги, бак и техника путешествуют с тобой. Вода и находки у каждого места свои.",17,SUB)
    elif page==2:
        label(menu,"ЗАКАЗЫ   /   Продано "+num(total)+" л   •   Выполнено "+str(orders),21,AMBER)
        row(["Антон","Кафе у озера","Фермер","Пожарная часть"][orders%4]+"  •  продай суммарно "+num(needed())+" л","Забрать "+num(reward())+" ₽",claim.bind(false),total>=needed())
        row("Задание дня  •  продай "+num(day_target())+" л сегодня","Выполнено" if daily==daily_id() else "Получить "+num(day_target()*10)+" ₽",claim.bind(true),daily!=daily_id() and day_sold>=day_target())
        var i=nearest()
        label(menu,"РАЗВЕДКА   /   "+NAMES[zone],21,MINT)
        label(menu,guide_to(spot(i),"Сундук") if i>=0 else ("Собраны все находки" if count_at(zone)==4 else "Спусти ещё воду, чтобы открылся сундук."),20)
        label(menu,"Сойди на берег у начала пирса. Иди по сухому дну к цветному маяку.",18,SUB)
        label(menu,"ДОСТИЖЕНИЯ   /   "+str(xp)+" XP",20,AMBER)
        var awards=PackedStringArray()
        for pair in [[total>0,"Первая сделка"],[levels[3]>0,"Автономная станция"],[count_all()>=10,"Кладоискатель"],[finished(),"Хозяин озёр"]]:
            awards.append(("✓ " if pair[0] else "○ ")+pair[1])
        label(menu,"     ".join(awards),17,SUB)
    elif page==3:
        label(menu,"НАХОДКИ   /   "+NAMES[zone]+"   •   Коллекция "+str(count_all())+" из 20",21,MINT)
        for i in 4:
            var known=found[zone] & (1<<i)
            var done=traded[zone] & (1<<i)
            row(RARITY[i]+"   /   "+(RELICS[zone*4+i] if known else "Не найдено"),"Продано" if done else "Продать "+num(value(i))+" ₽",trade.bind(i),known and not done,72)
        label(menu,"Запись останется в коллекции после продажи. Меняй локацию на карте.",18,SUB)
    elif page==5:
        label(menu,"ГАРАЖ   /   "+CARS[selected]+"    •    Вместимость "+num(capacity())+" л",21,MINT)
        for i in range(1,5):
            row(CARS[i]+"   /   "+num(SPEED[i])+" м/с   •   "+["","ускоряет доставку","быстрее пешего хода","самый быстрый рейс","раскопки с 4 м"][i],"На стоянке" if selected==i else ("Выбрать" if i<=levels[5] else "Закрыто"),select_car.bind(i),i<=levels[5] and selected!=i,70)
        label(menu,"Покупай транспорт на станции. Бонус к баку сохраняется при смене машины.",18,SUB)
    else:
        row("Снизить нагрузку на телефон","Экономный" if light_mode else "Красивый",toggle.bind(0))
        row("Звуки игры","Выключены" if muted else "Включены",toggle.bind(1))
        row("Автосохранение каждые 10 секунд","Сохранить сейчас",manual)
        label(menu,"КАК ИГРАТЬ",21,MINT)
        for line in ["Слева ходьба, справа обзор. На ПК — WASD, правая кнопка мыши, E и R.","На конце пирса наведи прицел на воду за жёлтой полосой. Нажми «Набрать воду».","«К берегу» ведёт к продаже. «К пирсу» возвращает к воде. Движение отменяет маршрут.","Стрелка показывает направление относительно взгляда. Сундуки видны на сухом дне.","Станция работает в текущей локации. Дождь пополняет только неосушенные водоёмы."]:
            label(menu,line,18,SUB)
    update_ui()

func count_at(i):
    var n=0
    for j in 4:
        if found[i] & (1<<j):n+=1
    return n
func count_all():
    var n=0
    for i in 5:n+=count_at(i)
    return n
func value(i):return VOL[zone]*[0.04,0.1,0.2,0.5][i]
func trade(i):
    if not (found[zone] & (1<<i)) or traded[zone] & (1<<i):return
    traded[zone]|=1<<i
    cash+=value(i)
    sound("sell")
    _save_game()
    show_page(3)
var day_sold=0.0
var day_stamp=0
var target=0.5
func day_target():return target
func claim(day):
    if day:
        if daily==daily_id() or day_sold<target:return
        daily=daily_id()
        cash+=target*10
    else:
        if total<needed():return
        cash+=reward()
        orders+=1
    xp+=20
    sound("sell")
    _save_game()
    show_page(2)
func toggle(i):
    if i==0:
        light_mode=not light_mode
        quality()
    else:muted=not muted
    _save_game()
    show_page(4)
func manual():
    notify("Игра сохранена" if _save_game() else "Не удалось записать игру")
func reset_day():
    if day_stamp!=daily_id():
        day_stamp=daily_id()
        target=capacity()*2
        day_sold=0

func select_car(i):
    if i<1 or i>levels[5]:return
    selected=i
    riding=false
    build()
    _save_game()
    show_page(5)

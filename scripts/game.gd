extends Node3D
const Land=preload("res://scripts/land.gd")
var SAVE="user://delta30.json"
const NAMES=["Деревенский пруд","Лесное озеро","Затопленный карьер","Затопленная деревня","Водохранилище","Заброшенная шахта","Горное озеро","Затопленный аэропорт","Затопленный город","Военная база","Тропическая лагуна","Внутреннее море"]
const VOL=[10000.0,100000.0,1000000.0,10000000.0,100000000.0,5e8,1e9,5e9,2e10,5e10,1e11,1e12]
const CAPS=[0.25,1,10,20,100,500,2000,10000,50000,250000,1000000,5000000,5e7,5e8,5e9,5e10]
const POWER=[0,2,20,150,1000,10000,100000,500000,1000000]
const COST=[[6,36,180,850,4000,16000,80000,400000,2200000,12500000,64000000,3e8,2e9,2e10,2e11],[50,250,1000,5000,20000],[90,600,4500,36000,300000,2400000,18000000,150000000],[480,60000,2500000],[180,12000,600000],[18,1200,85000,900000,1500000,4000000,8000000,15000000,25000000]]
const ITEMS=["Бак","Фильтр","Насос","Трубопровод","База","Транспорт"]
const CARS=["Пешком","Тележка","Квадроцикл","Автоцистерна","Экскаватор","Пикап","Грузовик","Трактор","Бульдозер","Катер"]
const SPEED=[5,6.6,10,13,7.5,15,11,8,7,17]
const RELICS=["Медная монета","Компас","Фонарь","Колокол","Рыболовная катушка","Подкова","Штурвал","Янтарь","Шахтёрская каска","Часы мастера","Образец руды","Самородок","Старый ключ","Почтовый рожок","Икона","Серебряный кубок","Жетон инженера","Барометр","Модель турбины","Золотой якорь"]
const SPOTS=[Vector2(-5,2.1),Vector2(-9,-12),Vector2(7,-14),Vector2(11,-23)]
const RARITY=["Обычная","Редкая","Эпическая","Легендарная","Необычная","Мифическая"]
const INK=["91dfbe","70cafa","dda6ff","ffca56","98d6ff","ff8975"]
const TIP=-18.45
const SELL=Vector2(-7,4.95)
const DOCK=Vector2(0,-18.43)
var zone=0
var volumes=VOL.duplicate()
var levels=[0,0,0,0,0,0]
var found=[0,0,0,0,0,0,0,0,0,0,0,0]
var traded=[0,0,0,0,0,0,0,0,0,0,0,0]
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
    init_profile()
    _setup_input_map()
    add_child(ambience)
    load_progress()
    prepare_mode()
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
    show_page(6)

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
    land.build(zone,levels,town())
    crates.clear()
    for i in 14:
        var p=spot(i)
        var chest=Node3D.new()
        land.add_child(chest)
        chest.position=Vector3(p.x,bed(p),p.y)
        land.model(chest,"b","80402b",Vector3(0,0.25,0),Vector3(1.02,0.5,0.72))
        for x in [-0.34,0.34]: land.model(chest,"b",INK[grade(i)],Vector3(x,0.27,0),Vector3(0.11,0.56,0.77))
        land.model(chest,"b",Land.GOLD,Vector3(0,0.31,0.38),Vector3(0.15,0.19,0.08))
        var signal_mark=land.model(chest,"b",INK[grade(i)],Vector3(0,1.3,0),Vector3.ONE*0.28)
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
    if k and k!=9:
        var color=paint(k)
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
    populate()
    quality()
    weather()
    sync_scene()

func quality():
    light_mode=extra.detail<2
    sun.shadow_enabled=not light_mode
    get_viewport().scaling_3d_scale=[0.6,0.77,0.9,1.0][int(extra.detail)]
    get_viewport().msaa_3d=Viewport.MSAA_2X if extra.detail==3 else Viewport.MSAA_DISABLED
    Engine.max_fps=int(extra.limit)

func spot(i):
    if i>=4:
        var a=(i-4)*TAU/10+0.12+zone*0.23
        var p=Vector2(cos(a)*32,sin(a)*19)*(1.0 if i%2 else 0.63)
        if absf(p.x)<3:p.x=3
        return open_spot(p+Vector2(0,-19))
    if i==3 or zone==0:return SPOTS[i]
    var center=Vector2(0,-19)
    var a=SPOTS[i]-center
    var b=Vector2(a.x/39,a.y/23.5).rotated(zone*0.59)
    if absf(b.x)<0.12:b.x=0.14
    return open_spot(center+b*Vector2(39,23.5))

func open_spot(q):
    if q.distance_to(Vector2(11,-23))<4.2:q.y=-18
    if zone==3:
        for i in 5:
            var house=Vector2(-14+i*6,-26-(i%2)*6)
            if q.distance_to(house)<4.0:q.y=house.y+4
    if absf(q.x+11)<2.4 and absf(q.y+24)<5:q.x=-15
    if absf(q.x+17)<2.0 and q.y> -5:q.x=-20
    return q

func bed(p)->float:
    var r=Vector2(p.x/39,(p.y+19)/23.5).length_squared()
    return -0.07+5*(r-1) if r<1 else 0.06

func sync_scene():
    basin.sync(volumes[zone]/VOL[zone])
    for i in 14:
        crates[i].visible=uncovered(i) and not (found[zone] & (1<<i))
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
    bucket.visible=not held_tool.visible and not drone and not diving and plan<0 and not riding and not shop_panel.visible and not dip_mesh.visible
    rain_particles.position=camera.position+Vector3.UP*4
    bucket.update_pose(0,tank/capacity(),speed)
    sync_extra()

func uncovered(i)->bool:
    return diving or volumes[zone]<=0 or bed(spot(i))>basin.surface.position.y+0.035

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
    if absf(q.x)>39 or q.y>27 or q.y< -43:return
    if blocked(q):return
    var next=pier
    if pier:
        if q.y>=5.4:next=false
        elif absf(q.x)>1.12 or q.y<TIP+0.012:return
    elif q.y<5.4 and q.y>TIP-0.25 and absf(q.x)<1.65:
        if pos.y>=5.4 and absf(q.x)<1.12:next=true
        else:return
    if not next:
        if riding and selected!=9 and flooded(q):return
        if absf(q.x+17)<1.36 and q.y> -3 and q.y<5.53:return
        if absf(q.x-11)<3.1 and q.y < -24.9 and q.y> -25.7:return
        if absf(absf(q.x-11)-2)<0.76 and absf(q.y+23)<2.1:return
        if absf(absf(q.x)-7)<2.33 and q.y>5.38 and q.y<11.2:return
        if levels[4] and absf(q.x)<2.8 and absf(q.y-18)<2.8:return
        if levels[2] and absf(q.x-2.35)<1.0 and absf(q.y-6)<1.0:return
        if zone==3 and town()==0:
            for i in 5:
                if absf(q.x-(-14+i*6))<2.77 and absf(q.y+26+i%2*6)<2.61:return
    pier=next
    pos=q

func _physics_process(delta):
    if not loaded or shop_panel.visible:return
    if drive(delta):return
    var move=Input.get_vector("move_left","move_right","move_forward","move_back")
    if joystick_vector.length()>0.09:move=joystick_vector
    if move.length()>0.05:
        routing=""
        follow_water=false
    if routing!="":follow_water=false
    var dir=move.rotated(-yaw)
    var pace=SPEED[selected] if riding else (3.4 if swimming() else 5.2)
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
    if riding and selected==9:toggle_car()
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
    if riding and selected==9:toggle_car()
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
    if plan>=0:plan=-1;sync_scene();return
    if not riding and selected==9 and volumes[zone]<=0:return notify("Воды нет")
    if not riding and selected==9:pier=false;pos=Vector2(-2,-19)
    if not riding and selected!=9 and swimming():return notify("Сначала выйди на сушу")
    velocity=0.0
    diving=false
    drone=false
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

func capacity()->float:return (1+units(2)+units(8))*CAPS[levels[0]]*[1,1.25,1.5,2,2,3,4,5,6,8][levels[5]]
func price()->float:return market()*12*(1+0.35*levels[1])*(1.0+0.05*zone+0.15*sin(clock*TAU/120))
func rate()->float:return POWER[levels[2]]*(1+levels[4]*0.5)*production()
func daily_id()->int:return int(Time.get_unix_time_from_system()/86400)
func needed()->float:return 0.5*pow(4,mini(orders,12)) if orders<13 else 20000000.0*(orders-12)
func reward()->float:return maxf(12,needed()*6)
func cleared(i)->bool:return volumes[i]<=0 and found[i]!=0
func finished()->bool:
    for i in 12:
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
    if guest or not levels[2] or volumes[zone]<=0:return
    if levels[3]>0 or units(1) or extra.staff:take_water(rate()*delta,true)
    elif at_edge() and not riding:take_water(rate()*delta)

var last_seen=0.0
func offline():
    if guest or mode in [2,3] or last_seen<=0 or not levels[4] or not levels[3]:return 0.0
    var dt=clampf(Time.get_unix_time_from_system()-last_seen,0,levels[4]*1200)
    return take_water(rate()*dt*0.25,true)

func nearest()->int:
    var idx=-1
    var best=999.0
    for i in 14:
        if not crates[i].visible:continue
        var distance=pos.distance_to(spot(i))
        if distance<best:
            best=distance
            idx=i
    return idx

func nearby()->int:
    if pier or drone:return -1
    var i=nearest()
    if i<0:return -1
    if i>=6 and not (tool(3) or (riding and selected==4)):return -1
    return i if pos.distance_to(spot(i))<(4.2 if riding and selected==4 else (2.6 if tool(3) else 1.85)) else -1

func action_press():
    if plan>=0:return place_plan()
    if drone:return use_tool(4)
    if routing!="":
        routing=""
        return
    var i=nearby()
    if i>=0:
        if guest:
            request.rpc_id(1,"find",i,pos)
            return
        found[zone]|=1<<i
        xp+=15*(i+1)
        cash+=VOL[zone]*0.03*(i+1)
        digging=0.5
        sound("chest")
        notify(relic(i)+"  •  "+RARITY[grade(i)]+"  +"+num(VOL[zone]*0.03*(i+1))+" ₽")
        sync_scene()
        _save_game()
    elif near_sale():
        if tank<=0:show_page(2)
        else:
            if guest:
                request.rpc_id(1,"sell",0,pos)
                return
            var gain=tank*price()
            cash+=gain
            total+=tank
            day_sold+=tank
            tank=0
            xp+=3
            notify("Приёмщик Антон: «Беру!»  +"+num(gain)+" ₽")
            bucket.pour=0.72
            sound("sell")
            _save_game()
    elif pos.distance_to(Vector2(7,5))<2.8:show_page(0)
    elif volumes[zone]<=0:show_page(1 if found[zone] else 2)
    elif pier and tank>=capacity()-0.00001:route()
    elif at_edge() and riding:toggle_car()
    elif at_edge() and not can_draw():aim()
    elif can_draw() and tank<capacity()-0.00001:
        if t-last_scoop<0.7:return
        if guest:request.rpc_id(1,"draw",0,pos)
        else:
            var before=tank
            take_water(maxf(0.25,capacity()/3))
            score(1,tank-before)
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
    if guest:
        request.rpc_id(1,"buy",i,pos)
        return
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
    if i==5:selected=levels[5];riding=false
    xp+=8
    if i>=2:build()
    sound("buy")
    _save_game()
    show_page(0)
    notify(ITEMS[i]+"  •  "+benefit(i,levels[i]))

func change_site(i):
    if guest:return notify("Маршрут выбирает ведущий")
    diving=false
    drone=false
    plan=-1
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
    if mode==2 and shop_panel.visible and page==6 and extra.time==0 and not active:
        note_time-=delta
        message.visible=note_time>0
        return
    advance(delta)
    t+=delta
    var elapsed=t-last_scoop
    if elapsed<2:basin.water.set_shader_parameter("age",elapsed-0.32)
    dip_mesh.visible=elapsed<0.68 and not shop_panel.visible and not riding and at_edge() and routing==""
    if dip_mesh.visible:
        var w=sin(PI*elapsed/0.68)
        dip_mesh.position=dip_origin.lerp(dip_target,w)+Vector3.UP*0.12*sin(2*PI*elapsed/0.68)
        dip_mesh.rotation.x=-0.65*w
        dip_mesh.get_child(3).visible=elapsed>=0.32
    bucket.visible=not held_tool.visible and not drone and not diving and plan<0 and not riding and not shop_panel.visible and not dip_mesh.visible
    clock=fmod(clock+delta,240)
    tick+=delta
    autosave+=delta
    note_time-=delta
    if note_time<=0:message.text=""
    if not guest and volumes[zone]>0:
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
    for i in 14:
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

var visited=[true,false,false,false,false,false,false,false,false,false,false,false]
func _save_game()->bool:
    if not loaded or guest:return false
    var file=FileAccess.open(SAVE+".tmp",FileAccess.WRITE)
    if not file:return false
    var data={"version":30,"extra":extra,"time":Time.get_unix_time_from_system()}
    for key in ["zone","selected","volumes","levels","cash","tank","total","xp","orders","daily","clock","rain","dry","muted","light_mode","found","traded","visited","day_sold","day_stamp","target"]:
        data[key]=get(key)
    for balance in wallets.values():data.cash+=balance
    file.store_string(JSON.stringify(data))
    file.close()
    return DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE+".tmp"),ProjectSettings.globalize_path(SAVE))==OK

func load_progress():
    for path in ([SAVE,"user://delta20.json","user://savegame_v1.json","user://savegame.json"] if mode==0 else [SAVE]):
        if not FileAccess.file_exists(path):continue
        var d=JSON.parse_string(FileAccess.get_file_as_string(path))
        if not d is Dictionary:continue
        if path==SAVE or path.ends_with("delta20.json"):
            if not int(d.get("version",0)) in [20,30]:continue
            extra.merge(d.get("extra",{}),true)
            for j in extra.gallery.size():extra.gallery[j]=int(extra.gallery[j])
            for k in ["tools","staff","land","detail","limit","chapters"]:extra[k]=int(extra[k])
            zone=clampi(int(d.zone),0,11)
            last_seen=float(d.time)
            day_sold=float(d.get("day_sold",0))
            day_stamp=int(d.get("day_stamp",0))
            target=float(d.get("target",0.5))
            for key in ["xp","orders","daily"]:set(key,int(d[key]))
            for key in ["clock","rain","dry"]:set(key,float(d[key]))
            muted=d.muted
            light_mode=d.light_mode
            if int(d.version)==20 and light_mode:extra.detail=1
            for i in mini(12,d.volumes.size()):
                found[i]=int(d.found[i])
                traded[i]=int(d.traded[i])
                volumes[i]=clampf(float(d.volumes[i]),0,VOL[i])
                visited[i]=d.visited[i]
            for i in 6:levels[i]=clampi(int(d.levels[i]),0,COST[i].size())
            selected=clampi(int(d.get("selected",levels[5])),mini(1,levels[5]),levels[5])
        else:
            zone=2
            visited[1]=true
            visited[2]=true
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
    yaw -= delta_position.x * 0.0038*extra.sens
    pitch = clampf(pitch - delta_position.y * 0.0035*extra.sens, -1.535, 0.85)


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
    if x>=1e12:return String.num(x/1e12,2)+" трлн"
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
    extra_hud()
    ui.add_child(shop_panel)
    shop_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shop_panel.color=Color("061827d9")
    shop_panel.hide()
    var frame=Panel.new()
    shop_panel.add_child(frame)
    place(frame,-546,-322,1092,644,0.5,0.5)
    frame.add_theme_stylebox_override("panel",_panel_style(Color("0b2230"),Color("42717b"),22))
    label(frame,"ОСУШИТЕЛЬ    /    3.0",23,MINT).position=Vector2(28,19)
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
    if (levels[3]>0 or units(1) or extra.staff) and volumes[zone]>0:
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
        g="Находка  •  "+RARITY[grade(nearby())]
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
        if finished():g="Победа  •  все 12 водоёмов осушены"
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
    refresh()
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
    if custom_page(index):return
    if page==0:
        label(menu,"Вера  /  Насос качает у края пирса. Подключи трубы для работы по всей карте.",18,MINT)
        for i in 6:
            var n=levels[i]
            var maxed=n>=COST[i].size()
            var descr=ITEMS[i]+"  "+str(n)+"   •   "+benefit(i,n)
            if not maxed:descr+="   →   "+benefit(i,n+1)
            row(descr,"Максимум" if maxed else num(COST[i][n])+" ₽",purchase.bind(i),not maxed)
        label(menu,"Транспорт увеличивает бак. На базе насос работает офлайн с 25% мощности.",17,SUB)
    elif page==2:
        label(menu,"ЗАКАЗЫ   /   Продано "+num(total)+" л   •   Выполнено "+str(orders),21,AMBER)
        row(["Антон","Кафе у озера","Фермер","Пожарная часть"][orders%4]+"  •  продай суммарно "+num(needed())+" л","Забрать "+num(reward())+" ₽",claim.bind(false),total>=needed())
        row("Задание дня  •  продай "+num(day_target())+" л сегодня","Выполнено" if daily==daily_id() else "Получить "+num(day_target()*10)+" ₽",claim.bind(true),daily!=daily_id() and day_sold>=day_target())
        var i=nearest()
        label(menu,"РАЗВЕДКА   /   "+NAMES[zone],21,MINT)
        label(menu,guide_to(spot(i),"Сундук") if i>=0 else ("Собраны все находки" if count_at(zone)==14 else "Спусти ещё воду, чтобы открылся сундук."),20)
        label(menu,"Сойди на берег у начала пирса. Иди по сухому дну к цветному маяку.",18,SUB)
        label(menu,"ДОСТИЖЕНИЯ   /   "+str(xp)+" XP",20,AMBER)
        var awards=PackedStringArray()
        for pair in [[total>0,"Первая сделка"],[levels[3]>0,"Автономная станция"],[count_all()>=10,"Кладоискатель"],[finished(),"Хозяин озёр"]]:
            awards.append(("✓ " if pair[0] else "○ ")+pair[1])
        label(menu,"     ".join(awards),17,SUB)

func count_at(i):
    var n=0
    for j in 14:
        if found[i] & (1<<j):n+=1
    return n
func count_all():
    var n=0
    for i in 12:n+=count_at(i)
    return n
func value(i):return VOL[zone]*[0.04,0.1,0.2,0.5,0.07,0.8][grade(i)]
func trade(i):
    if guest:return notify("Продажей ведает ведущий")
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
    if guest:return notify("Награду получает ведущий")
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

const MODES=["Карьера","Песочница","На время","Хардкор","Новая игра +"]
const STRUCT=["Насос","Трубы","Резервуар","Генератор","Ветряк","Солнечная станция","Фильтр","Завод","Склад","Гараж","Дом"]
const COSTS=[450,300,150,230,1000,800,400,4000,800,700,1400]
const KIT=["Акваланг","Сонар","Металлоискатель","Лопата","Дрон","Фонарь"]
const FEES=[250,420,120,40,1200,18]
const PAINT=["ee7945","22ac97","ffa820","3798dd","eceddc","9a60a8"]
const SITE=["Лодка","Фургон","Штольня","Изба","Баржа","Вагонетки","Пещера","Самолёт","Поезд","Бункер","Яхта","Лайнер"]
const STORY=["На пирсе нашли дневник гидролога. Ищи компас в лесу.","Стрелка указывает на карьер. В оправе спрятана карта.","На карте отмечен почтовый дом в старой деревне.","Ключ почтальона открывает шкаф на плотине.","В шкафу лежит маршрут экспедиции к шахте.","Последняя вагонетка везла образцы горного льда.","На снимке во льду виден хвост самолёта с номером 17.","Борт 17 вывез учёных в город. Пилот оставил билет.","Билет на поезд до военной базы. Время отправки 03:20.","Запись радиста ведёт к маяку у лагуны.","С маяка виден корабль. В его рубке остался журнал.","Экипаж спасся. Координаты нового посёлка совпали с нашим прудом."]
static var mode=0
var extra={"plots":[],"tools":0,"staff":0,"fuel":100.0,"health":100.0,"land":0,"detail":2,"limit":60,"fps":false,"size":1.0,"sens":1.0,"colors":{},"tuning":{},"town":{},"gallery":[],"time":0.0,"best":0.0,"chapters":0,"tickets":0.0}
var guest=false
var plan=-1
var velocity=0.0
var diving=false
var drone=false
var oxygen=100.0
var scan=0.0
var lamp=SpotLight3D.new()
var ghost
var fauna=[]
var puddles
var sky_stars
var prints=[]
var last_step=Vector2.ZERO
var radar=Control.new()
var context:Button
var meter:Label
var subset=0
var tip=0
var brake:Button
var gas:Button
var payout=0.0
var net_clock=0.0
var phase=0
var race=0.0
var race_scores={}
var peers={}
var actors={}
var wallets={}
var address:LineEdit
var last_ip="192.168.1."
var active=false
var end_note=""
var held_tool=Node3D.new()
var digging=0.0
var wet_time=0.0
func init_profile():
    if mode:SAVE="user://delta30_"+str(mode)+".json"
    camera.add_child(held_tool)
    camera.add_child(lamp)
    lamp.spot_range=23
    lamp.spot_angle=32
    lamp.light_energy=5
    lamp.hide()
    multiplayer.connected_to_server.connect(connected)
    multiplayer.connection_failed.connect(disconnect_game)
    multiplayer.server_disconnected.connect(disconnect_game)
    multiplayer.peer_disconnected.connect(drop_player)

func prepare_mode():
    if FileAccess.file_exists(SAVE):return
    if mode==1:
        cash=1e15
        visited.fill(true)
        levels=[15,5,0,0,0,9]
        selected=2
        extra.tools=63
        extra.land=1
    if mode==2:
        cash=350
        levels=[2,0,1,0,0,0]
    if mode==4:
        levels=[3,1,1,0,0,2]
        selected=2
        cash=1500
        extra.tools=9

func grade(i):
    return [0,1,2,3,4,0,4,1,1,2,2,3,3,5][i]
func relic(i):
    if i<4 and zone<5:return RELICS[zone*4+i]
    return ["Медаль","Старинный нож","Дневник","Хронометр","Ключ","Монета","Фотография","Печать","Шпага","Карта","Арбалет","Диадема","Сейф","Ретроавто"][i]+" «"+["Ива","Ель","Базальт","Заря","Волна","Уголь","Лёд","Сокол","Метро","Щит","Коралл","Атлас"][zone]+"»"
func units(k):
    var n=0
    for p in extra.plots:
        if p[0]==zone and p[1]==k:n+=1
    return n
func town():
    return int(extra.town.get(str(zone),0))
func energy():
    return (3*units(3) if extra.fuel>0 else 0)+2*units(4)+(3*units(5) if clock<120 else 0)
func production():
    var load=mini(energy(),units(0))
    return (1.0+(load*2.0+load*units(7)*4.0 if extra.health>0 else 0))*(1+0.2*extra.staff)
func market():
    return (0.65 if mode==3 else 1.0)*(1.0+minf(1,units(6)*0.25)+0.15*units(7))
func paint(k):
    return PAINT[int(extra.colors.get(str(k),2 if k in [4,7,8] else 0))]
func tuning():
    return int(extra.tuning.get(str(selected),0))
func tool(k):
    return (int(extra.tools)&(1<<k))!=0
func swimming():
    return not pier and flooded(pos)
func ahead():
    return pos+Vector2(0,-3.6).rotated(-yaw)
func buildable(p):
    if p.y<15 or p.y>25 or absf(p.x)>35 or absf(p.x)<4:return false
    if absf(p.x)>19 and not extra.land:return false
    for b in extra.plots:
        if b[0]==zone and p.distance_to(Vector2(b[2],b[3]))<3.6:return false
    return true
func blocked(p):
    for b in extra.plots:
        if b[0]==zone and p.distance_to(Vector2(b[2],b[3]))<1.6:return true
    return false
func pay(cost):
    if guest:
        notify("Это действие доступно ведущему")
        return false
    if cash<cost:
        notify("Не хватает "+num(cost-cash)+" ₽")
        return false
    cash-=cost
    return true
func start_plan(k):
    plan=k
    riding=false
    diving=false
    drone=false
    if pos.y<11:
        pier=false
        pos=Vector2(10,12.5)
        yaw=PI
    pitch=-0.42
    _close_shop()
    notify("Строй за дорогой. Ходи и поворачивайся для выбора места.")
func place_plan():
    var p=ahead()
    if not buildable(p):return notify("Выбери свободное место внутри участка")
    if guest:request.rpc_id(1,"plot",plan,p)
    elif pay(COSTS[plan]):
        extra.plots.append([zone,plan,p.x,p.y])
        build()
        _save_game()
    plan=-1
    sync_scene()

func populate():
    if not held_tool.get_child_count():
        land.model(held_tool,"c",Land.WOOD,Vector3.ZERO,Vector3(0.035,0.65,0.035))
        land.model(held_tool,"b",Land.DARK,Vector3.UP*0.36,Vector3(0.19,0.18,0.044))
        land.model(held_tool,"s","98b5c3",Vector3.UP*0.45,Vector3(0.19,0.16,0.05))
        land.model(held_tool,"s","e99036",Vector3.DOWN*0.05,Vector3(0.11,0.14,0.11))
        for j in 4:land.model(held_tool,"s","ffb656",Vector3(-0.02,-0.01-0.027*j,0.028),Vector3(0.08,0.027,0.05))
        land.model(held_tool,"c","134164",Vector3.DOWN*0.25,Vector3(0.13,0.31,0.13))
    fauna.clear()
    prints.clear()
    land.box("53616a",Vector3(0,0.07,12),Vector3(85,0.04,3.8))
    for j in range(-39,40,4):land.box(Land.WHITE,Vector3(j,0.096,12),Vector3(2,0.015,0.11))
    for j in [-1,1]:
        if zone+j in range(12):land.signboard(Vector3(j*30,2,14),NAMES[zone+j])
    for b in extra.plots:
        if b[0]!=zone:continue
        construct(int(b[1]),Vector3(b[2],0.08,b[3]))
    if town()>=1:
        for i in 4:
            for j in 7:
                var q=Vector2(-13+j*1.1,-13+i)
                land.box("82513c",Vector3(q.x,bed(q),q.y),Vector3(1,0.25,1))
                if town()>=2:land.piece("p","86b944",Vector3(q.x,bed(q)+0.49,q.y),Vector3(0.58,1,0.58))
    if town()>=3:
        for i in 3:land.cabin(Vector3(21+i*5,0,6),Land.RED,0.64)
    if town()>=4:construct(7,Vector3(-25,0,6))
    if town()==0:wreck()
    if extra.gallery.size()>0:
        land.signboard(Vector3(-15,2.4,8),"МУЗЕЙ  •  "+str(extra.gallery.size()))
        for i in mini(6,extra.gallery.size()):
            var p=Vector3(-12-i*2.4,0.5,8)
            land.box(Land.PALE,p,Vector3(1,1,1))
            land.piece("s",INK[grade(int(extra.gallery[i])%14)],p+Vector3.UP*0.8,Vector3.ONE*0.55)
        for id in extra.gallery:
            if int(id)%14==13:
                land.box(Land.RED,Vector3(-28,0.7,8),Vector3(4,0.7,1.9))
                land.box(Land.GLASS,Vector3(-28,1.3,8),Vector3(1.9,0.74,1.75))
                for x in [-29,-27]:land.piece("c",Land.DARK,Vector3(x,0.46,9),Vector3(0.83,0.28,0.83),Vector3(PI/2,0,0))
                break
    land.flush()
    puddles=Node3D.new()
    land.add_child(puddles)
    for i in 11:
        var patch=land.model(puddles,"s","577987",Vector3(i*3.6-18,0.092,11.0+1.9*(i%2)),Vector3(1.9,0.012,0.95))
        patch.material_override.roughness=0.07
    sky_stars=Node3D.new()
    land.add_child(sky_stars)
    for i in 48:
        var a=i*2.4
        var h=15+i%11*5
        land.model(sky_stars,"s",Land.WHITE,Vector3(60*cos(a),h,60*sin(a)-19),Vector3.ONE*(0.14+i%3*0.08))
    ghost=land.model(land,"b","34da9e",Vector3.ZERO,Vector3(3,0.08,3))
    ghost.material_override=ghost.material_override.duplicate()
    for i in 12:
        var mark=land.model(land,"s","73523b",Vector3.ZERO,Vector3(0.19,0.018,0.34))
        mark.hide()
        prints.append(mark)
    for i in 12+int(extra.staff):
        var a=Node3D.new()
        land.add_child(a)
        fauna.append(a)
        if i<6:
            land.model(a,"s","ff9550",Vector3.ZERO,Vector3(0.76,0.25,0.24))
            land.model(a,"p",Land.GOLD,Vector3(-0.4,0,0),Vector3(0.29,0.3,0.06)).rotation.z=-PI/2
        elif i<9:
            land.model(a,"s",Land.WHITE,Vector3.ZERO,Vector3(0.61,0.33,0.4))
            land.model(a,"s","276951",Vector3(0.21,0.24,0),Vector3.ONE*0.28)
            land.model(a,"b",Land.GOLD,Vector3(0.38,0.22,0),Vector3(0.18,0.05,0.12))
        elif i<12:
            land.model(a,"s","6c9934",Vector3.ZERO,Vector3(0.41,0.22,0.32))
            for x in [-0.09,0.09]:land.model(a,"s",Land.DARK,Vector3(x,0.11,0.1),Vector3.ONE*0.08)
        else:avatar(a,Land.GOLD)
    if selected==9:
        land.model(vehicle,"b",paint(9),Vector3.UP*0.15,Vector3(1.8,0.62,3.5))
        land.model(vehicle,"b",Land.GLASS,Vector3(0,0.7,-0.5),Vector3(1.5,0.64,0.14)).rotation.x=-0.27
        land.model(vehicle,"b",Land.DARK,Vector3(0,0,1.85),Vector3(0.41,1.3,0.39))
        vehicle.position=Vector3(-5,basin.surface.position.y,-18)
    if selected in [5,6,7,8]:
        land.model(vehicle,"b",Land.GLASS,Vector3(0,1.1,-0.38),Vector3(1.15,0.8,0.82))
        land.model(vehicle,"b",paint(selected),Vector3(0,1.54,-0.38),Vector3(1.32,0.1,0.95))
        if selected==8:land.model(vehicle,"b",Land.GOLD,Vector3(0,0.38,-1.2),Vector3(2.4,0.8,0.17))
        if selected==6:land.model(vehicle,"b",paint(6),Vector3(0,1,1.1),Vector3(1.5,1.55,1.75))
        if selected==7:
            for x in [-0.72,0.72]:land.model(vehicle,"c",Land.DARK,Vector3(x,0.53,0.55),Vector3(1.06,0.42,1.06)).rotation.z=PI/2

func avatar(a,c):
    land.model(a,"c",c,Vector3.UP*0.94,Vector3(0.64,1.1,0.64))
    land.model(a,"s","f6b985",Vector3.UP*1.66,Vector3.ONE*0.49)
    for x in [-0.16,0.16]:land.model(a,"b",Land.DARK,Vector3(x,0.27,0),Vector3(0.22,0.54,0.32))
func construct(k,p):
    land.box("566879",p,Vector3(3.1,0.15,3.1))
    land.signboard(p+Vector3.UP*2.9,STRUCT[k])
    if k==10:land.cabin(p,Land.RED,0.46)
    elif k==4:
        land.piece("c",Land.WHITE,p+Vector3.UP*2.5,Vector3(0.32,5,0.32))
        for j in 3:
            var a=j*TAU/3
            land.box(Land.WHITE,p+Vector3(-sin(a),5+cos(a),0.3),Vector3(0.2,2,0.13),Vector3(0,0,a))
    elif k==5:
        for x in [-0.7,0.7]:land.box("245795",p+Vector3(x,1,0),Vector3(1.31,0.15,2.8),Vector3(0.45,0,0))
    elif k in [1,2,6]:
        for x in [-0.63,0.63]:land.piece("c",Land.GLASS if k==2 else Land.BLUE,p+Vector3(x,0.96,0),Vector3(1,2,1),Vector3(PI/2 if k==1 else 0,0,0))
    else:
        land.box(PAINT[k%6],p+Vector3.UP,Vector3(2.7,2,2.5))
        land.box(Land.DARK,p+Vector3(0,0.88,-1.26),Vector3(1.8,1.6,0.09))
        if k in [3,7]:land.piece("c",Land.RED,p+Vector3(0.7,2.2,0),Vector3(0.4,3.9,0.4))
func wreck():
    var p=Vector3(-11,-4.55,-24)
    if zone in [0,4,10,11]:
        var l=5+zone*0.68
        land.box("944634",p+Vector3.UP,Vector3(3.4,1.7,l))
        land.box(Land.WHITE,p+Vector3.UP*2.2,Vector3(2.2,1.5,l*0.48))
        land.piece("c",Land.DARK,p+Vector3.UP*3,Vector3(0.13,5,0.13))
    elif zone==7:
        land.piece("c",Land.WHITE,p+Vector3.UP*1.5,Vector3(2.2,13,2.2),Vector3(PI/2,0,0))
        land.box("ce5132",p+Vector3.UP*1.35,Vector3(16,0.29,2.4))
        land.box(Land.RED,p+Vector3(0,2.8,-5),Vector3(0.35,3.4,2.6))
    elif zone in [2,6,9]:
        for x in [-3,3]:land.box("555e63",p+Vector3(x,1,0),Vector3(2,4,6))
        land.box("708387",p+Vector3.UP*3.4,Vector3(8,1.1,6))
    elif zone==3:land.cabin(p,Land.RED,0.8)
    else:
        for j in (1 if zone==1 else 3):
            var q=p+Vector3(0,1,j*4)
            land.box("aa5635",q,Vector3(2.4,1.8,3.8))
            land.box(Land.GLASS,q+Vector3.UP,Vector3(2.2,0.68,3.3))
            for z in [-1,1]:land.piece("c",Land.DARK,q+Vector3(1.2,-0.6,z),Vector3(1,0.29,1),Vector3(0,0,PI/2))

func sync_extra():
    var h=basin.surface.position.y
    if not swimming():diving=false
    if swimming():
        var wave=0.07*sin(t*3+pos.x)
        if riding and selected==9:
            vehicle.position.y=h+wave
            camera.position.y=h+3.4
        elif diving:camera.position.y=bed(pos)+0.66
        else:camera.position.y=maxf(camera.position.y,h+0.46+wave)
    if drone:
        camera.position.y=15
        camera.rotation.x=-1.24
    ghost.visible=plan>=0
    if plan>=0:
        var p=ahead()
        ghost.position=Vector3(p.x,0.16,p.y)
        ghost.material_override.albedo_color=Color("4bfeba" if buildable(p) else "f75244")
    puddles.visible=wet_time>0 and not light_mode
    sky_stars.visible=clock>137 and clock<222 and rain<=0 and not light_mode
    if selected==9 and not riding:vehicle.position.y=h
    if diving and camera.position.y<h:
        world.fog_light_color=Color("187d83")
        world.fog_density=0.059
    if rain>0 and fmod(t,6.2)<0.2:sun.light_energy=2.8
    for i in fauna.size():
        var a=fauna[i]
        var f=t*0.36+i*2.7
        if i<9:
            a.position=Vector3((4+i%4)*sin(f)+(-10 if i%2 else 10),h+(-0.74 if i<6 else 0.1)+sin(f*6)*0.07,-19+6*cos(f))
            a.rotation.y=f
            a.visible=volumes[zone]>0 and bed(Vector2(a.position.x,a.position.z))<a.position.y-0.15 and not (light_mode and i<6)
        elif i<12:a.position=Vector3(-11+(i-9)*2,0.17+maxf(0,sin(f*5))*0.54,4)
        else:a.position=Vector3(10*sin(f),0.11+0.05*sin(t*10),14.5)
    if speed>0.3 and not pier and not riding and not swimming() and pos.distance_to(last_step)>0.8:
        var shoe=prints.pop_front()
        prints.append(shoe)
        shoe.visible=rain>0 or bed(pos)<0
        shoe.position=Vector3(pos.x,bed(pos)+0.053,pos.y)
        shoe.rotation.y=yaw
        last_step=pos

func drive(dt):
    if absf(pos.x)>38.3 and absf(pos.y-12)<2.1 and not guest:
        var step=signi(int(pos.x))
        var next=zone+step
        if next in range(12) and (visited[next] or (next>0 and cleared(next-1))):
            var old_yaw=yaw
            var seat=riding
            change_site(next)
            pos=Vector2(-step*36,12)
            pier=false
            yaw=old_yaw
            riding=seat
            sync_scene()
            return true
        pos.x=37*step
        velocity=0
        notify("Дорога закрыта • смотри карту")
    if not riding or routing!="":return false
    var m=Input.get_vector("move_left","move_right","move_forward","move_back")
    if joystick_vector.length()>0.09:m=joystick_vector
    var throttle=1 if gas.button_pressed else -m.y
    velocity=move_toward(velocity,throttle*SPEED[selected]*(1+0.15*tuning()),dt*9)
    if brake.button_pressed:velocity=move_toward(velocity,0,dt*44)
    yaw-=m.x*dt*2.3
    var dst=pos+Vector2(0,-velocity*dt).rotated(-yaw)
    var prev=pos
    if selected!=9 or flooded(dst):walk(dst)
    speed=prev.distance_to(pos)/dt
    if speed<0.01:velocity=0
    sync_scene()
    return true

func advance(dt):
    if active:network_tick(dt)
    if not guest:
        if not (mode==2 and shop_panel.visible and page==6 and extra.time==0):extra.time+=dt
        if mode==2 and volumes[0]<=0 and extra.best==0:
            extra.best=extra.time
            notify("Пруд осушён за "+str(int(extra.time))+" с")
        if units(0) and levels[2] and volumes[zone]>0 and energy()>0 and (levels[3] or units(1) or at_edge() or extra.staff):
            extra.health=maxf(0,extra.health-dt*(0.14 if mode==3 else 0.045))
            if units(3):extra.fuel=maxf(0,extra.fuel-dt*0.28)
        payout+=dt
        if payout>10:
            payout=0
            var rent=0
            for key in extra.town:rent+=int(extra.town[key])*int(VOL[int(key)]*0.002)
            var fees=extra.gallery.size()*15
            extra.tickets+=fees
            cash+=rent+fees+units(10)*30
    if diving:
        oxygen-=dt*(1.9 if mode==3 else 1.12)
        if oxygen<=0:
            diving=false
            if mode==3 and not guest:cash*=0.9
            notify("Баллон пуст • всплытие")
    else:oxygen=minf(100,oxygen+dt*11)
    scan=maxf(0,scan-dt)
    wet_time=18 if rain>0 else maxf(0,wet_time-dt)
    digging=maxf(0,digging-dt)
    held_tool.visible=tool(3) and not pier and not riding and not drone and not shop_panel.visible and plan<0 and (bed(pos)<0 or digging>0)
    if held_tool.visible:
        var w=sin(digging*TAU)
        held_tool.position=Vector3(0.34,-0.36-0.2*w,-0.6)
        held_tool.rotation=Vector3(-0.89-w,0,0.2)
    if drone or diving or plan>=0 or held_tool.visible:bucket.hide()
    if tick+dt>=0.15:radar.queue_redraw()

func extra_hud():
    place(btn(ui,"Меню",show_page.bind(6),TEAL),-184,161,156,56,1)
    context=place(btn(ui,"Снаряжение",context_press),-184,228,156,56,1)
    meter=place(card(label(ui,"",16,MINT,true)),26,301,302,43)
    ui.add_child(radar)
    place(radar,29,157,137,137)
    radar.mouse_filter=Control.MOUSE_FILTER_IGNORE
    radar.draw.connect(draw_map)
    brake=place(btn(ui,"Тормоз",noop,"923e40"),-459,-108,95,79,1,1)
    gas=place(btn(ui,"Газ",noop,TEAL),-356,-108,91,79,1,1)
    resize_buttons()
func noop():pass
func resize_buttons():
    for b in [action,ride,travel,context]:
        b.pivot_offset=b.size*Vector2(1,0.5)
        b.scale=Vector2.ONE*extra.size
func draw_map():
    var c=Vector2(69,69)
    radar.draw_circle(c,68,Color("082636db"))
    radar.draw_circle(c,67,Color("6bafa9"),false,1.5)
    radar.draw_line(Vector2(19,98),Vector2(119,98),Color("ceaa72"),4)
    radar.draw_set_transform(c+Vector2(0,-12),0,Vector2(1,0.61))
    radar.draw_circle(Vector2.ZERO,51*sqrt(maxf(0,1+(basin.surface.position.y+0.07)/5)),Color("258ca7"))
    radar.draw_set_transform(Vector2.ZERO)
    c+=Vector2(0,13)
    radar.draw_line(c+Vector2(0,7),c-Vector2(0,24),Color.WHITE,3)
    for p in extra.plots:
        if p[0]==zone:radar.draw_circle(c+Vector2(p[2],p[3])*1.3,3,Color(MINT))
    for i in 14:
        if not found[zone]&(1<<i) and (crates[i].visible or scan>0 or drone or (tool(2) and pos.distance_to(spot(i))<9)):radar.draw_circle(c+spot(i)*1.3,2.4,Color(INK[grade(i)]))
    for id in peers:radar.draw_circle(c+peers[id]*1.3,3,Color("ffa84c"))
    var me=c+pos*1.3
    radar.draw_circle(me,4,Color.WHITE)
    radar.draw_line(me,me+Vector2(0,-12).rotated(-yaw),Color.WHITE,2.6)
func refresh():
    gas.visible=riding
    brake.visible=riding
    context.text="Всплыть" if diving else ("Погрузиться" if swimming() and not riding and tool(0) else "Снаряжение")
    var info=MODES[mode]
    if extra.fps:info+="   "+str(Engine.get_frames_per_second())+" FPS"
    if mode==2:info+="  "+str(int(extra.best if extra.best else extra.time))+" с"
    if riding:info=CARS[selected]+"  "+str(roundi(speed*3.6))+" км/ч"
    if diving:info="Кислород   "+str(ceili(oxygen))+"%"
    if scan>0:info+="   Сонар "+str(ceili(scan))+" с"
    if active:info="Экипаж  "+str(peers.size()+1)+" / 4    "+("Гонка "+str(ceili(race))+" с" if race>0 else "Локальная сеть")
    meter.text=info
    if drone:action.text="Вернуть дрон"
    if plan>=0:
        action.text="Построить"
        ride.text="Отмена"
        status.text=STRUCT[plan]+"  •  "+num(COSTS[plan])+" ₽"
    elif not pier and nearest()>=6 and not tool(3) and not (riding and selected==4) and pos.distance_to(spot(nearest()))<3:status.text="Нужна лопата или экскаватор"
    elif not pier and absf(pos.y-12)<2:status.text="Дорога    ‹   запад       •       восток   ›"
func context_press():
    if diving or (swimming() and not riding and tool(0)):use_tool(0)
    else:show_page(7)
func use_tool(k):
    if guest and not tool(k):return notify("Снаряжение для экипажа покупает ведущий")
    if not tool(k):
        if not pay(FEES[k]):return
        extra.tools=int(extra.tools)|(1<<k)
        _save_game()
    _close_shop()
    match k:
        0:
            if riding or not swimming():return notify("Зайди в воду пешком с берега")
            if oxygen<10 and not diving:return notify("Подожди, пока наполнится баллон")
            diving=not diving
            drone=false
        1:scan=25
        2:notify("Металлоискатель показывает цели в радиусе 9 м")
        3:notify("Лопата в руках • подойди к находке")
        4:
            drone=not drone
            diving=false
        5:lamp.visible=not lamp.visible
    sync_scene()

func grid(n=3):
    var g=GridContainer.new()
    menu.add_child(g)
    g.columns=n
    g.add_theme_constant_override("h_separation",10)
    g.add_theme_constant_override("v_separation",9)
    return g
func tile(parent,caption,fn,enabled=true,color=BG,h=67):
    var b=btn(parent,caption,fn,color,h)
    b.custom_minimum_size.x=floori(1048.0/parent.columns)-10
    b.disabled=not enabled
    b.add_theme_font_size_override("font_size",18)
    return b
func custom_page(index):
    match index:
        1:
            label(menu,"МАРШРУТ    /    Осуши водоём и открой одну находку. Дорога на восток ведёт дальше.",20,MINT)
            var g=grid()
            for i in 12:
                var ok=i==0 or visited[i] or cleared(i-1)
                tile(g,"%02d   %s\n%s  ·  %d/14"%[i+1,NAMES[i],num(volumes[i])+" л" if ok else "Закрыто",count_at(i)],change_site.bind(i),ok,TEAL if zone==i else BG,83)
            label(menu,"Вода, находки и здания сохраняются на каждом участке. Выбор своего участка возвращает на пирс.",17,SUB)
        3:
            label(menu,"КОЛЛЕКЦИЯ   •   "+str(count_all())+" / 168     •     "+NAMES[zone]+"     •     Продать или оставить в музее",20,MINT)
            var g=grid()
            for i in 14:
                var owned=found[zone]&(1<<i)
                var txt="Не найдено" if not owned else ("Продано" if traded[zone]&(1<<i) else ("В музее" if zone*14+i in extra.gallery else RARITY[grade(i)]))
                tile(g,(relic(i) if owned else "№ "+str(i+1))+"   ·   "+txt,inspect_item.bind(i),owned!=0,BG,64).add_theme_color_override("font_color",Color(INK[grade(i)]))
            tile(g,"Дневник экспедиции",show_page.bind(11),true,TEAL,64)
            label(menu,"Музей у западного края дороги   •   Экспонатов "+str(extra.gallery.size())+"   •   Билеты "+num(extra.tickets)+" ₽",18,AMBER)
        4:
            label(menu,"НАСТРОЙКИ   /   Изменения применяются сразу",20,MINT)
            var g=grid(2)
            var opts=["Графика   •   "+["Минимум","Средняя","Высокая","Ультра"][int(extra.detail)],"Лимит   •   "+str(int(extra.limit))+" FPS","Счётчик FPS   •   "+("вкл" if extra.fps else "выкл"),"Звук   •   "+("выкл" if muted else "вкл"),"Обзор   •   "+str(roundi(extra.sens*100))+"%","Кнопки   •   "+str(roundi(extra.size*100))+"%"]
            for i in opts.size():tile(g,opts[i],setting.bind(i))
            tile(g,"Сохранить",manual,true,TEAL)
            tile(g,"Главное меню",show_page.bind(6))
            label(menu,"Слева ходьба, справа обзор. На пирсе нажми «К краю», затем набери воду и отвези к Антону.",18,SUB)
        5:
            label(menu,"ГАРАЖ   /   Открывай технику на станции. Джойстик управляет рулём и задним ходом.",20,MINT)
            var g=grid()
            for i in range(1,10):tile(g,CARS[i],select_car.bind(i),i<=levels[5],TEAL if selected==i else BG)
            row("Окраска  •  "+CARS[selected],"Перекрасить   50 ₽",service.bind(4),selected>0)
            row("Двигатель  "+str(tuning())+" / 5    •    +15% скорости за ступень","Улучшить   500 ₽",service.bind(5),selected>0 and tuning()<5)
        6:
            label(menu,"БЕРЕГОВОЙ ШТАБ     /     "+MODES[mode].to_upper()+"     /     "+NAMES[zone],22,MINT)
            var g=grid()
            for i in 9:
                tile(g,["Продолжить","Режимы игры","Игра по Wi-Fi","Строительство","Производство","Освоение дна","Снаряжение","Музей","Экспедиция"][i],_close_shop if i==0 else show_page.bind([0,10,12,8,9,13,7,3,11][i]),true,[TEAL,"25516a","25516a",BG,BG,BG,BG,BG,BG][i],84)
            label(menu,"ПЕРВАЯ СМЕНА",18,AMBER)
            label(menu,"Нажми «К краю» и набери воду. Отвези её в киоск, продай и купи бак побольше на станции.",18)
            label(menu,"У каждого водоёма есть своя тайна. Открой сундук и осуши дно, чтобы двигаться дальше.",17,SUB)
        7:
            label(menu,"СНАРЯЖЕНИЕ    /    Выбери инструмент для покупки или использования",20,MINT)
            var g=grid(2)
            for i in 6:tile(g,KIT[i]+"    •    "+("Использовать" if tool(i) else num(FEES[i])+" ₽"),use_tool.bind(i),true,TEAL if tool(i) else BG,80)
            label(menu,"В воду можно зайти с берега по обе стороны пирса. Акваланг опустит тебя на дно.",18,SUB)
            label(menu,"Сонар отмечает цели на 25 с. Начиная с седьмой находки нужна лопата или экскаватор.",18,SUB)
            label(menu,"Дрон показывает участок сверху. Чтобы вернуться, нажми кнопку действия.",18,SUB)
        8:
            label(menu,"СТРОЙКА    /    Выбери объект. Зелёная площадка означает, что место свободно.",20,MINT)
            var g=grid()
            for i in 11:tile(g,STRUCT[i]+"  ·  "+num(COSTS[i])+" ₽",start_plan.bind(i),true,BG,72)
            tile(g,"Купить землю   800 ₽" if not extra.land else "Земля куплена",service.bind(3),not extra.land,TEAL,72)
            label(menu,"Насосы ускоряют станцию при наличии энергии. Трубы продают воду. Склад и резервуар увеличивают бак.",16,SUB)
            label(menu,"Фильтры повышают цену, завод усиливает насосы, дом приносит аренду. В гараже дешевле ремонт.",16,SUB)
        9:
            label(menu,"СТАНЦИЯ    /    "+num(rate())+" л/с    •    "+num(price())+" ₽/л    •    Энергия "+str(energy())+"    •    Насосы "+str(units(0)),20,MINT)
            row("Топливо "+str(int(extra.fuel))+"%   •   генератор даёт 3 ед.","Заправить   90 ₽",service.bind(0),extra.fuel<100)
            row("Состояние доп. насосов   "+str(int(extra.health))+"%","Ремонт   "+str(50 if units(9) else 200)+" ₽",service.bind(1),extra.health<100)
            row("Рабочие "+str(int(extra.staff))+" / 4    •    доставка и +20% к скорости","Нанять   750 ₽",service.bind(2),extra.staff<4)
            row("Ветряк даёт 2 ед. всегда, солнечная станция 3 ед. днём.","Строить",show_page.bind(8))
            row("Продано "+num(total)+" л   •   Заказов "+str(orders),"Контракты",show_page.bind(2))
        10:
            label(menu,"ПРОФИЛИ    /    Каждый режим сохраняется отдельно",20,MINT)
            for i in 5:row(["Основная история и перенос прогресса из 2.0","Все участки, инструменты и транспорт","Осуши первый пруд как можно быстрее","Цены ниже, износ выше, без офлайн-дохода","После 12 водоёмов • бонусы на старте"][i],MODES[i],switch_mode.bind(i),not active and (i!=4 or mode==4 or (mode==0 and finished()) or FileAccess.file_exists("user://delta30_4.json")))
            if mode==2:row("Новый заезд сбросит только попытку на время","Повторить",restart_run,not active)
        11:
            label(menu,"ПРОПАВШАЯ ЭКСПЕДИЦИЯ   /   След "+str(zone+1)+"   •   "+SITE[zone],21,MINT)
            var unlocked=found[zone]!=0
            label(menu,STORY[zone] if unlocked else "Найди первый сундук на этом участке, чтобы прочитать запись.",18)
            var key=1<<zone
            row("Запись в журнале    •    "+str(count_at(zone))+" / 14 находок","Записано" if int(extra.chapters)&key else "Расшифровать   +50 XP",record_chapter,unlocked and not int(extra.chapters)&key)
            label(menu,"АРХИВ   /   Выбери расшифрованную запись",18,AMBER)
            var g=grid(4)
            for i in 12:tile(g,SITE[i],read_note.bind(i),int(extra.chapters)&(1<<i),BG,58)
        12:network_menu()
        13:
            label(menu,"НОВАЯ ЗЕМЛЯ   /   "+NAMES[zone],21,MINT)
            var n=town()
            for j in 4:
                var fee=land_cost(j)
                row(["Разобрать обломки и подготовить землю","Разбить ферму","Восстановить посёлок и сдавать жильё","Открыть промышленную зону"][j],"Готово" if n>j else num(fee)+" ₽",develop.bind(j),n==j and volumes[zone]<=0)
            label(menu,"Сначала полностью осуши водоём. Бульдозер и трактор снижают стоимость первых двух этапов.",17,SUB)
            label(menu,"Доход этого участка за 10 секунд   •   "+num(n*int(VOL[zone]*0.002))+" ₽",18,AMBER)
        14:
            label(menu,relic(subset)+"   •   "+RARITY[grade(subset)],23,INK[grade(subset)])
            var enabled=not traded[zone]&(1<<subset) and not zone*14+subset in extra.gallery
            row("Сдать коллекционеру","Продать "+num(value(subset))+" ₽",trade.bind(subset),enabled)
            row("В музее приносит 15 ₽ за 10 секунд","Реставрация  300 ₽" if subset==13 else "Выставить",exhibit,enabled)
            row("Музей находится у дороги на западе","Назад",show_page.bind(3))
        15:
            label(menu,"АРХИВ   /   "+NAMES[tip],22,MINT)
            label(menu,STORY[tip],18)
            row("След "+str(tip+1),"В дневник",show_page.bind(11))
        _:return false
    return true
func setting(i):
    match i:
        0:extra.detail=(int(extra.detail)+1)%4
        1:extra.limit=30 if extra.limit==60 else 60
        2:extra.fps=not extra.fps
        3:muted=not muted
        4:extra.sens=0.5 if extra.sens>=2 else extra.sens+0.25
        5:extra.size=0.85 if extra.size>1.05 else extra.size+0.075
    resize_buttons()
    quality()
    _save_game()
    show_page(4)
func switch_mode(i):
    if active:return
    _save_game()
    loaded=false
    mode=i
    get_tree().reload_current_scene.call_deferred()
func restart_run():
    if active or mode!=2:return
    loaded=false
    DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
    get_tree().reload_current_scene.call_deferred()
func service(i):
    if not pay([90,50 if units(9) else 200,750,800,50,500][i]):return
    match i:
        0:extra.fuel=100
        1:extra.health=100
        2:extra.staff+=1
        3:extra.land=1
        4:extra.colors[str(selected)]=(int(extra.colors.get(str(selected),0))+1)%6
        5:extra.tuning[str(selected)]=tuning()+1
    build()
    _save_game()
    show_page(page)
func land_cost(j):
    return int(VOL[zone]*0.025*(j+1)*(0.5 if (j==0 and selected==8) or (j==1 and selected==7) else 1))
func develop(j):
    if town()!=j or volumes[zone]>0 or not pay(land_cost(j)):return
    extra.town[str(zone)]=j+1
    build()
    _save_game()
    show_page(13)
func inspect_item(i):
    subset=i
    show_page(14)
func exhibit():
    var id=zone*14+subset
    if id in extra.gallery or not pay(300 if subset==13 else 0):return
    extra.gallery.append(id)
    build()
    _save_game()
    show_page(3)
func record_chapter():
    if guest:return
    extra.chapters=int(extra.chapters)|(1<<zone)
    xp+=50
    _save_game()
    show_page(11)
func read_note(i):
    tip=i
    show_page(15)

const PORT=41826
var client_id=1
var throttle_at={}
func network_menu():
    label(menu,"ЭКИПАЖ   /   До четырёх игроков в одной доверенной сети Wi-Fi",21,MINT)
    if not active:
        var ips=[]
        for ip in IP.get_local_addresses():
            if ip.count(".")==3 and not ip.begins_with("127."):ips.append(ip)
        label(menu,"Мои адреса    "+", ".join(ips).left(80),18)
        row("Сохранение, общий бак и контракты останутся у ведущего","Создать игру",start_net.bind(true))
        address=LineEdit.new()
        address.text=last_ip
        address.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_DEFAULT
        address.custom_minimum_size.y=54
        address.add_theme_font_size_override("font_size",22)
        menu.add_child(address)
        row("Введи локальный IP ведущего. Личная игра не изменится.","Подключиться",start_net.bind(false))
        label(menu,"Ведущий выбирает маршрут. Все могут собирать, продавать воду и строить за общий бюджет.",17,SUB)
    else:
        row("Участников  "+str(peers.size()+1)+"   •   Банк команды  "+num(cash)+" ₽","Выйти из сети",disconnect_game)
        row("За 60 с набери больше воды вручную у края пирса","Осталось "+str(ceili(race))+" с" if race>0 else "Начать гонку",start_race,not guest and race<=0)
        if guest:
            row("Личный резерв   "+num(wallets.get(client_id,0))+" ₽","Внести 100 ₽ в банк",donate)
        else:
            for id in peers:row("Игрок "+str(id)+"    •    Резерв "+num(wallets.get(id,0))+" ₽","Передать 100 ₽",give.bind(id))
        label(menu,end_note,18,AMBER)
func start_net(host):
    var peer=ENetMultiplayerPeer.new()
    if not host:last_ip=address.text.strip_edges()
    if not host and not last_ip.is_valid_ip_address():return notify("Проверь IP ведущего")
    var err=peer.create_server(PORT,3) if host else peer.create_client(last_ip,PORT)
    if err!=OK:return notify("Не удалось открыть соединение")
    _save_game()
    guest=not host
    multiplayer.multiplayer_peer=peer
    active=true
    _close_shop()
    notify("Сервер готов • порт 41826" if host else "Подключение…")
func connected():
    client_id=multiplayer.get_unique_id()
    notify("В экипаже")
func drop_player(id):
    if not guest:
        cash+=wallets.get(id,0)
        wallets.erase(id)
    peers.erase(id)
    if actors.has(id):
        actors[id].queue_free()
        actors.erase(id)
func disconnect_game():
    if not active:return
    active=false
    multiplayer.multiplayer_peer.close()
    multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
    for id in peers.keys():drop_player(id)
    race=0
    if guest:
        loaded=false
        get_tree().reload_current_scene.call_deferred()
    else:
        _save_game()
        show_page(12)
func give(id):
    if guest or cash<100 or not peers.has(id):return
    cash-=100
    wallets[id]=wallets.get(id,0)+100
    show_page(12)
func donate():
    request.rpc_id(1,"donate",0,pos)
func start_race():
    if guest or race>0:return
    race=60
    race_scores={1:0.0}
    end_note=""
    _close_shop()
func score(id,n):
    if race>0:race_scores[id]=race_scores.get(id,0)+n
func network_tick(dt):
    if multiplayer.multiplayer_peer.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED:return
    if not guest and race>0:
        race=maxf(0,race-dt)
        if race<=0:
            var winner=1
            for id in race_scores:
                if race_scores[id]>race_scores[winner]:winner=id
            end_note="Лидер "+("ведущий" if winner==1 else str(winner))+"   •   "+num(race_scores[winner])+" л"
            notify(end_note)
    net_clock+=dt
    if net_clock<0.125:return
    net_clock=0
    if guest:location.rpc_id(1,pos)
    else:
        var all=peers.duplicate()
        all[1]=pos
        if multiplayer.get_peers().size():
            snapshot.rpc([zone,volumes,found,traded,levels,visited,cash,total,tank,clock,rain,orders,xp,extra,all,wallets,race,end_note,day_sold])
    for id in peers:
        if not actors.has(id):
            var a=Node3D.new()
            add_child(a)
            avatar(a,Land.RED)
            actors[id]=a
        var q=peers[id]
        actors[id].position=Vector3(q.x,0.12 if absf(q.x)<1.4 and q.y>TIP else maxf(bed(q),basin.surface.position.y-0.8),q.y)

@rpc("any_peer","call_remote","unreliable_ordered")
func location(q:Vector2):
    if not active or guest or not q.is_finite() or absf(q.x)>40 or absf(q.y)>45:return
    var id=multiplayer.get_remote_sender_id()
    if not peers.has(id) and shop_panel.visible and page==12:show_page.call_deferred(12)
    peers[id]=q
@rpc("authority","call_remote","unreliable_ordered")
func snapshot(a:Array):
    if not guest or not active:return
    var changed=zone!=a[0]
    var rebuild=changed or levels!=a[4] or extra.plots!=a[13].plots or extra.town!=a[13].town or extra.gallery!=a[13].gallery or extra.staff!=a[13].staff
    if changed:
        pos=Vector2(0,-16)
        pier=true
        riding=false
        plan=-1
        routing=""
        _close_shop()
    zone=a[0]
    volumes=a[1]
    found=a[2]
    traded=a[3]
    levels=a[4]
    visited=a[5]
    cash=a[6]
    total=a[7]
    tank=a[8]
    clock=a[9]
    rain=a[10]
    orders=a[11]
    xp=a[12]
    for k in a[13]:
        if not k in ["detail","limit","size","sens","fps"]:extra[k]=a[13][k]
    for id in peers.keys():
        if not a[14].has(id):drop_player(id)
    peers=a[14]
    peers.erase(client_id)
    wallets=a[15]
    race=a[16]
    if end_note!=a[17]:
        end_note=a[17]
        notify(end_note)
    day_sold=a[18]
    selected=clampi(selected,mini(1,levels[5]),levels[5])
    if rebuild:
        build()
        if shop_panel.visible:show_page(page)
    sync_scene()

@rpc("any_peer","call_remote","reliable")
func request(op:String,k:int,p:Vector2):
    if guest or not active or not p.is_finite():return
    var id=multiplayer.get_remote_sender_id()
    if not peers.has(id) or p.distance_to(peers[id])>6:return
    var stamp=Time.get_ticks_msec()
    if stamp<throttle_at.get(id,0):return
    throttle_at[id]=stamp+(610 if op=="draw" else 90)
    match op:
        "donate":
            if wallets.get(id,0)>=100:
                wallets[id]-=100
                cash+=100
        "buy":
            if k in range(6) and levels[k]<COST[k].size() and (k!=3 or levels[2]) and pay(COST[k][levels[k]]):
                levels[k]+=1
                if k==5:selected=levels[5];riding=false
                build()
        "plot":
            if k in range(11) and buildable(p) and pay(COSTS[k]):
                extra.plots.append([zone,k,p.x,p.y])
                build()
        "sell":
            if p.distance_to(SELL)<2.7:
                cash+=tank*price()
                total+=tank
                day_sold+=tank
                tank=0
        "draw":
            if absf(p.x)<1.17 and p.y>=TIP and p.y<TIP+1.05:
                var before=tank
                take_water(maxf(0.25,capacity()/3))
                score(id,tank-before)
        "find":
            if k in range(14) and p.distance_to(spot(k))<4.3 and not found[zone]&(1<<k) and (k<6 or tool(3) or levels[5]>=4) and (uncovered(k) or tool(0)):
                found[zone]|=1<<k
                xp+=15*(k+1)
                cash+=VOL[zone]*0.03*(k+1)
    _save_game()

extends SceneTree
func _initialize():run.call_deferred()
func run():
    var g=load("res://scenes/main.tscn").instantiate()
    var old="user://delta20.json"
    assert(not FileAccess.file_exists(old) and not FileAccess.file_exists(g.SAVE))
    var f=FileAccess.open(old,FileAccess.WRITE)
    var data={"version":20,"time":Time.get_unix_time_from_system(),"zone":4,"selected":3,"levels":[2,1,1,1,0,3],"volumes":[0,0,0,0,1e8],"found":[1,2,4,8,0],"traded":[1,0,0,0,0],"visited":[true,true,true,true,true],"muted":true,"light_mode":false,"clock":12,"rain":0,"dry":55,"cash":70000,"tank":5,"total":110000,"xp":123,"orders":1,"daily":0}
    f.store_string(JSON.stringify(data))
    f.close()
    root.add_child(g)
    await process_frame
    assert(g.zone==4 and g.cash==70000 and g.tank==5 and g.count_all()==4 and g.selected==3 and g.volumes[11]==1e12)
    assert(FileAccess.get_file_as_string(old)==JSON.stringify(data))
    print("MIGRATION OK")
    g._close_shop()
    for i in 6:g.use_tool(i)
    g.drone=false
    g.pos=Vector2(-7,-12)
    g.pier=false
    g.use_tool(0)
    assert(g.diving)
    g.advance(2)
    assert(g.oxygen<100)
    g.use_tool(0)
    for i in [0,4,2,7]:
        g.start_plan(i)
        g.pos=Vector2([8,12,16,5.5][[0,4,2,7].find(i)],12.5)
        if i==7:g.pos=Vector2(-8,12.5)
        g.yaw=PI
        g.place_plan()
    assert(g.units(0)==1 and g.units(4)==1 and g.units(7)==1 and g.rate()==14)
    g.volumes[4]=0
    g.sync_scene()
    g.pos=g.spot(13)
    g.action_press()
    g.inspect_item(13)
    g.exhibit()
    g.cash=1e9
    for i in 4:g.develop(i)
    g._save_game()
    g.extra.gallery=[]
    g.extra.plots=[]
    g.load_progress()
    assert(g.town()==4 and 69 in g.extra.gallery and g.units(0)==1 and g.extra.tools==63)
    print("BUILD DIVE MUSEUM OK")
    g._close_shop()
    g.pos=Vector2(38.5,12)
    g.drive(0.1)
    assert(g.zone==5)
    for k in range(1,10):
        g.levels[5]=9
        g.select_car(k)
        g._close_shop()
        g.toggle_car()
        g.joystick_vector=Vector2(0,-1)
        g.drive(0.1)
        g.toggle_car()
    print("ROAD VEHICLES OK")
    for i in 6:g.setting(i)
    for i in range(1,5):
        g.mode=i
        var next=load("res://scenes/main.tscn").instantiate()
        root.remove_child(g)
        g.free()
        g=next
        root.add_child(g)
        await process_frame
        assert(g.SAVE.ends_with(str(i)+".json"))
        if i==1:assert(g.extra.tools==63 and g.visited[11])
    print("MODES OK")
    quit()

extends SceneTree
var g
var failures=0
func check(ok,msg):
    if not ok:
        print("FAIL ",msg)
        failures+=1
    else:print("OK ",msg)
func _initialize():
    run.call_deferred()
func move():
    for k in 700:
        if g.routing=="":break
        g._physics_process(1.0/60)
func run():
    g=load("res://scenes/main.tscn").instantiate()
    root.add_child(g)
    await process_frame
    await process_frame
    print("screen ",g.ui.size," stats ",g.stats.size," bar ",g.bar.position," action ",g.action.position)
    for i in 16:
        g.show_page(i)
        await process_frame
        await process_frame
        print("menu ",i," ",g.menu.size," content ",g.menu.get_combined_minimum_size())
    g._close_shop()
    for amount in [10000.0,5000.0,200.0,0.25,0.001]:
        g.volumes[0]=amount
        g.pos=Vector2(0,-17.5)
        g.follow_water=false
        g.pitch=-1.52
        g.sync_scene()
        check(not g.can_draw(),"deck "+str(amount))
        g.action_press()
        check(g.tank==0 and g.can_draw(),"assist "+str(amount))
        g.yaw=PI
        g.sync_scene()
        check(not g.can_draw(),"backwards")
        g.pos=Vector2(0,0)
        g.sync_scene()
        check(not g.can_draw(),"center")
    g.volumes[0]=10000.0
    g.pos=g.DOCK
    for i in 2:
        g.aim()
        g.bucket.motion=0
        g.last_scoop=-10
        g.action_press()
        check(g.tank==0.25,"draw")
        g.route()
        move()
        check(g.near_sale(),"sell route "+str(g.pos))
        g.action_press()
        check(g.tank==0,"sale")
        g.route()
        move()
        check(g.at_edge() and g.can_draw(),"dock route "+str(g.pos))
    g.purchase(0)
    check(g.capacity()==1,"tank")
    g._close_shop()
    g.cash=1e10
    for i in [2,3,4,5,5,5,5]:
        g.purchase(i)
        g._close_shop()
    g.toggle_car()
    g.route()
    move()
    g.toggle_car()
    var cash=g.cash
    g.pump(1)
    check(g.cash>cash,"pipe")
    g.last_seen=Time.get_unix_time_from_system()-200
    check(g.offline()>0,"offline")
    g.change_site(4)
    check(g.zone==0,"locked")
    g.extra.tools=63
    for i in 12:
        g.change_site(i)
        check(g.zone==i,"zone "+str(i))
        g.volumes[i]=g.VOL[i]
        g.sync_scene()
        check(g.nearest()==-1,"underwater")
        g.volumes[i]=0
        g.sync_scene()
        g.route()
        move()
        check(g.near_sale(),"back to shore")
        for j in 14:
            g.pos=g.spot(j)
            g.pier=false
            g.sync_scene()
            g.action_press()
            g.trade(j)
        check(g.count_at(i)==14 and g.traded[i]==16383,"all relics")
    check(g.finished() and g.count_all()==168,"campaign")
    g.claim(false)
    g.claim(true)
    g._save_game()
    g.cash=0
    g.load_progress()
    check(g.cash>0 and g.finished(),"reload")
    print("FINISH ",failures)
    quit(failures)

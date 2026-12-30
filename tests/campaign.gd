extends SceneTree
var g
func _initialize():
    run.call_deferred()
func run():
    g=load("res://scenes/main.tscn").instantiate()
    root.add_child(g)
    await process_frame
    g._close_shop()
    for i in 2:
        if not g.at_edge():
            g.action_press()
            for f in 700:
                if g.routing=="":break
                g._physics_process(1.0/60)
        assert(g.can_draw())
        g.action_press()
        g._process(0.33)
        assert(g.dip_mesh.visible)
        print("dip ", g.dip_mesh.position, " target ",g.dip_target)
        g._process(0.4)
        assert(g.bucket.visible)
        g.action_press()
        for f in 700:
            if g.routing=="":break
            g._physics_process(1.0/60)
        assert(g.near_sale())
        g.action_press()
        print("Trade ",g.cash)
        g.shortcut()
        for f in 700:
            if g.routing=="":break
            g._physics_process(1.0/60)
    g.purchase(0)
    assert(g.levels[0]==1)
    g.claim(false)
    g.claim(true)
    assert(g.orders==1)
    g._close_shop()
    for i in 12:
        g.change_site(i)
        assert(g.zone==i)
        var trips=0
        while g.volumes[i]>0 and trips<150:
            for n in [0,1,2,3,4,5]:
                var l=g.levels[n]
                if l<g.COST[n].size() and g.cash>=g.COST[n][l]:
                    g.purchase(n)
                    g._close_shop()
            g.route()
            for f in 710:
                if g.routing=="":break
                g._physics_process(1.0/60)
            assert(g.at_edge())
            g.aim()
            for k in 4:
                if g.tank>=g.capacity()-0.00001 or g.volumes[i]<=0:break
                if not g.can_draw():
                    print("re-aim ",i," ",g.volumes[i]," ",g.tank)
                    g.aim()
                assert(g.can_draw())
                g.action_press()
                g._process(0.81)
            g.shortcut()
            for f in 720:
                if g.routing=="":break
                g._physics_process(1.0/60)
            assert(g.near_sale())
            if g.tank>0:g.action_press()
            for k in 10:g._process(1)
            trips+=1
        print("zone ",i," trips ",trips," rem ",g.volumes[i]," cash ",g.cash," levels ",g.levels)
        assert(g.volumes[i]==0)
        var goal=g.spot(0)
        if i>0 and i<5:
            for k in 130:g.walk(g.pos+Vector2(0,-0.1))
        if i>=5:g.pos=goal
        for k in 1400:
            if g.nearby()>=0:break
            var next=g.pos+g.pos.direction_to(goal)*0.1
            g.walk(next)
        print("person ",g.pos," goal ",goal," chest ",g.nearby())
        assert(g.nearby()>=0)
        g.action_press()
        assert(g.cleared(i))
    print("FULL ",g.finished())
    quit()

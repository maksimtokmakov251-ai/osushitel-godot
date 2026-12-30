extends SceneTree
func _initialize():run.call_deferred()
func run():
    var host=OS.get_cmdline_user_args().has("host")
    var g=load("res://scenes/main.tscn").instantiate()
    root.add_child(g)
    await process_frame
    g.show_page(12)
    g.address.text="127.0.0.1"
    if host:g.cash=12345
    g.start_net(host)
    print("READY ",host)
    if host:
        for i in 200:
            if g.peers.size() and g.extra.plots.size():break
            await create_timer(0.06).timeout
        print("SERVER ",g.peers," ",g.levels," ",g.extra.plots," ",g.cash)
        assert(g.peers.size()==1 and g.levels[0]==1 and g.units(0)==1)
        g.give(g.peers.keys()[0])
        g.start_race()
        await create_timer(2.0).timeout
        print("HOST END ",g.cash)
        assert(g.cash==11889)
    else:
        await create_timer(1.0).timeout
        print("SYNC ",g.cash," ",g.peers)
        assert(g.cash==12345)
        g.purchase(0)
        await create_timer(0.6).timeout
        g.start_plan(0)
        await create_timer(0.6).timeout
        g.place_plan()
        await create_timer(0.6).timeout
        print("GUEST ",g.levels," ",g.extra.plots," ",g.wallets," ",g.race)
        assert(g.wallets.get(g.client_id)==100 and g.race>0 and g.units(0)==1 and g.levels[0]==1)
        g.donate()
        await create_timer(0.55).timeout
        assert(g.cash==11889)
    print("PASS")
    quit()

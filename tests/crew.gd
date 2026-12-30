extends SceneTree
func _initialize():run.call_deferred()
func run():
    var host=OS.get_cmdline_user_args().has("host")
    var g=load("res://scenes/main.tscn").instantiate()
    root.add_child(g)
    await process_frame
    g.show_page(12)
    g.address.text="127.0.0.1"
    if host:g.cash=501
    g.start_net(host)
    for i in 120:
        if g.peers.size()==3:break
        await create_timer(0.1).timeout
    print("CREW ",g.peers.size()," ",g.cash)
    assert(g.peers.size()==3 and g.cash==501)
    await create_timer(1.0).timeout
    print("PASS")
    quit()

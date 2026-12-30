extends Node
# Short original environmental and mechanical effects. No music tracks.
var air=AudioStreamPlayer.new()
var machine=AudioStreamPlayer.new()
var chirp=AudioStreamPlayer.new()
var countdown=4.0
func _ready():
    for player in [air,machine,chirp]:
        add_child(player)
    air.stream=clip(0,4)
    machine.stream=clip(1,1)
    chirp.stream=clip(2,1)
    air.volume_db=-28
    machine.volume_db=-60
    air.play()
    machine.play()

func clip(kind,n):
    var stream=AudioStreamWAV.new()
    stream.mix_rate=12000
    stream.format=AudioStreamWAV.FORMAT_16_BITS
    var data=PackedByteArray()
    data.resize(24000*n)
    var noise=0.0
    var rng=RandomNumberGenerator.new()
    rng.seed=200+kind
    for j in 12000*n:
        var t=j/12000.0
        noise=lerpf(noise,rng.randf_range(-1,1),0.17)
        var v=noise*(0.6+0.33*sin(t*PI)+0.23*sin(1.5*PI*t))
        if kind==1:v=0.37*sin(TAU*62*t)+0.17*sin(TAU*124*t)+noise*(0.55+0.26*cos(t*TAU*7))
        if kind==2:
            var u=fmod(t,0.27)
            v=sin(TAU*(2150*u+1400*u*u+1.6*sin(u*55)))*sin(PI*u/0.27)*exp(-t*3)
        data.encode_s16(j*2,int(clampf(v,-1,1)*20000))
    stream.data=data
    if kind!=2:
        stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
        stream.loop_end=12000*n
    return stream

func mix_scene(dt,mute,wet,engine,pump,shore):
    countdown-=dt
    air.volume_db=-80 if mute else (-12 if wet else (-22 if shore else -28))
    machine.volume_db=-80 if mute else (-19 if engine else (-26 if pump else -80))
    machine.pitch_scale=1.36 if engine else 0.95
    chirp.volume_db=-80 if mute else -26
    if countdown<=0 and not wet:
        countdown=randf_range(8,19)
        chirp.pitch_scale=randf_range(0.82,1.18)
        chirp.play()

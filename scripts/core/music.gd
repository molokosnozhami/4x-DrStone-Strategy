extends Node

const RATE := 12000
const SCALE := [0,7,12,16,19,14,7,4,0,9,12,19,21,16,12,7]
var music := AudioStreamPlayer.new()
var effects := AudioStreamPlayer.new()
var era := -1
var enabled := true
var loops := {}
var sounds := {}

func _ready() -> void:
	add_child(music)
	add_child(effects)
	music.volume_db=-17.
	effects.volume_db=-11.

func stream(samples: PackedByteArray, loop: bool) -> AudioStreamWAV:
	var wav:=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate=RATE
	wav.data=samples
	if loop:
		wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
		wav.loop_end=samples.size()/2
	return wav

func compose(stage: int) -> AudioStreamWAV:
	var pcm:=PackedByteArray()
	pcm.resize(RATE*16)
	for beat in 16:
		var freq := 146.83*pow(2.,float(SCALE[beat])/12.)
		for j in RATE/2:
			var t:=float(j)/RATE
			var phase:=TAU*freq*t
			var sample:=sin(phase)*.34+sin(phase*2.)*.08
			if stage>=1: sample+=sin(phase*.5)*.24
			if stage>=2: sample+=sin(phase*1.5+sin(t*32.))*.14
			if stage>=3: sample+=sin(phase*3.)*.085
			sample*=exp(-t*5.)*minf(1.,t*55.)
			if beat%4==0: sample+=sin(TAU*(87.-38.*t)*t)*exp(-t*13.)*.25
			sample*=clampf((.5-t)*60.,0.,1.)
			pcm.encode_s16((beat*RATE/2+j)*2,roundi(sample*29000.))
	return stream(pcm,true)

func change(count: int, sound: bool) -> void:
	enabled=sound and DisplayServer.get_name()!="headless"
	if not enabled:
		music.stop()
		effects.stop()
		era=-1
		return
	var current:=mini(3,count/3)
	if era==current: return
	era=current
	if not loops.has(era): loops[era]=compose(era)
	music.stream=loops[era]
	music.play()

func cue(note: int) -> void:
	if not enabled or DisplayServer.get_name()=="headless": return
	if not sounds.has(note):
		var pcm:=PackedByteArray()
		pcm.resize(7200)
		for j in 3600:
			var t:=float(j)/RATE
			var sample:=sin(TAU*note*t)*sin(PI*t/.3)*exp(-t*9.)
			pcm.encode_s16(j*2,roundi(sample*25000.))
		sounds[note]=stream(pcm,false)
	effects.stream=sounds[note]
	effects.play()

func silence() -> void:
	enabled=false
	era=-1
	music.stop()
	effects.stop()
	music.stream=null
	effects.stream=null
	loops.clear()
	sounds.clear()

func _exit_tree() -> void:
	silence()

extends Node

# Optional positional playback. Normal chat never puts recordings in this pool.
class Source extends AudioStreamPlayer:
	var point := Vector3.ZERO
	var remaining := 0.0
	var panner:AudioEffectPanner
	var output := ""

	func balance(pan:float):
		if not panner:
			panner = AudioEffectPanner.new()
			output = "SpeechPan%d"%get_instance_id()
			var index := AudioServer.bus_count
			AudioServer.add_bus()
			AudioServer.set_bus_name(index,output)
			AudioServer.add_bus_effect(index,panner)
			bus = output
		panner.pan = pan

	func _exit_tree():
		stop()
		stream = null
		if output:
			var index := AudioServer.get_bus_index(output)
			if index>0:
				AudioServer.remove_bus(index)
			output = ""
			panner = null

var sources:Array[Source] = []
var clips:Array[AudioStreamWAV] = []

func _ready():
	set_process(false)

func find_clip(count:int,channels:int) -> AudioStreamWAV:
	# The original cache key excludes frequency. Reuse preserves the old rate.
	for clip in clips:
		if clip.stereo==(channels==2) and clip.data.size()==2*count:
			return clip
	return null

func acquire(count:int,channels:int,frequency:int) -> AudioStreamWAV:
	if count<=0 or channels not in [1,2] or count%channels or frequency<=0:
		return null
	var reusable := find_clip(count,channels)
	if reusable:
		clips.erase(reusable)
		return reusable
	var fresh := AudioStreamWAV.new()
	fresh.resource_name = "clip"
	fresh.format = AudioStreamWAV.FORMAT_16_BITS
	fresh.mix_rate = frequency
	fresh.stereo = channels==2
	var data := PackedByteArray()
	data.resize(count*2)
	fresh.data = data
	return fresh

func recycle(clip:AudioStreamWAV):
	if clip and clip.format==AudioStreamWAV.FORMAT_16_BITS:
		clips.append(clip)

func available() -> Source:
	for i in range(sources.size()-1,-1,-1):
		if not is_instance_valid(sources[i]):
			sources.remove_at(i)
	for source in sources:
		if not source.playing and source.remaining<=0:
			return source
	var next := Source.new()
	add_child(next)
	sources.append(next)
	return next

func play_at(clip:AudioStreamWAV,point:Vector3,delay:int,pan:=false,reuse:=true,eye:=Vector3.ZERO,forward:=Vector3.BACK) -> Source:
	if not clip or delay<0:
		return null
	var source := available()
	source.point = point
	if reuse:
		recycle(source.stream)
	source.stream = clip
	if pan:
		source.balance(-forward.cross(Vector3.UP).normalized().dot(eye.direction_to(point)))
	# Preserve the original PlayDelayed argument, including its multiplier.
	source.remaining = delay*44100.0
	if source.remaining>0:
		set_process(true)
	else:
		source.play()
	return source

func _process(delta:float):
	var pending := false
	for source in sources:
		if not is_instance_valid(source) or source.remaining<=0:
			continue
		source.remaining = maxf(0.0,source.remaining-delta)
		if source.remaining==0:
			source.play()
		else:
			pending = true
	set_process(pending)

func stop_all():
	set_process(false)
	for source in sources:
		if is_instance_valid(source):
			source.remaining = 0
			source.stop()

func _exit_tree():
	stop_all()
	clips.clear()

extends Node

var live := {}

func sync(cues:Dictionary,level:int):
	for id in live.keys():
		if not cues.has(id):
			live[id].source.stop()
			live[id].source.stream = null
			live[id].source.queue_free()
			live.erase(id)
	for id in cues:
		var cue:Dictionary = cues[id]
		if not live.has(id):
			var source := AudioStreamPlayer.new()
			add_child(source)
			live[id] = {"source":source,"first":false,"action":"","phase":-1.0}
		var state:Dictionary = live[id]
		var player:AudioStreamPlayer = state.source
		player.volume_linear = clampf(float(cue.get("volume",level))/100.0,0,1)
		# Loading can finish past frame zero. Start once when this action
		# becomes playable and once per new cycle, even across skipped frames.
		var phase:float = cue.get("phase",0.0)
		var serial:int = cue.get("serial",0)
		var changed:bool = state.get("serial",0)!=serial or state.action!=cue.action or player.stream!=cue.clip
		state.serial = serial
		if changed or phase<state.phase or (cue.first and not state.first):
			player.stop()
			player.stream = cue.clip
			player.play()
		state.action = cue.action
		state.phase = phase
		state.first = cue.first

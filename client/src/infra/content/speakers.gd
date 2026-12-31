# Cửa của loa. Mỗi loại tiếng một bộ phát riêng.
extends "contract/speakers.gd"

var units := preload("unit_players.gd").new()
var spells := preload("spell_players.gd").new()
var voice := preload("voice.gd").new()
var cues := preload("cue_players.gd").new()
var track := preload("music.gd").new()

func _init():
	for player in [units,spells,voice,cues,track]:
		add_child(player)

func bind(sounds:Dictionary,rules:={}) -> void:
	voice.bind(sounds)
	cues.bind(sounds,rules)

func has(sound:String) -> bool:
	return voice.clips.has(sound)

func clip(sound:String) -> AudioStreamWAV:
	return voice.clips.get(sound)

func play(sound:String,level:int) -> void:
	cues.play(sound,level)

func set_owner_role(id:int) -> void:
	voice.bind_actor(id)

func speak(pose:String,cycle:int,cue:String) -> void:
	voice.advance(pose,cycle,cue)

func set_voice_level(level:int) -> void:
	voice.volume_linear = clampf(level/100.0,0.0,1.0)

func sync_units(cues:Dictionary,level:int) -> void:
	units.sync(cues,level)

func play_spells(cues:Dictionary,level:int,rate:float) -> void:
	spells.play(cues,level,rate)

func stop_spells() -> void:
	spells.clear()

func begin_login() -> int:
	return track.begin_login()

func login_ready(request:int,sound:AudioStreamWAV) -> void:
	track.login_ready(request,sound)

func login_playing() -> bool:
	return track.login and track.playing

func in_login() -> bool:
	return track.login

func change(sound:AudioStreamWAV,keep_login:=false) -> void:
	track.change(sound,keep_login)

func attach(sound:AudioStreamWAV) -> void:
	track.attach(sound)

func playing_map() -> bool:
	return track.stream!=null and not track.login

func advance(delta:float,level:int) -> void:
	track.advance(delta,level)

extends "res://infra/network/driver/duel.gd"

var mode := str(ProjectSettings.get_setting("ktmcore/combat_frames","script"))
var bridge:RefCounted

func _init():
	if mode=="script":
		return
	if ClassDB.class_exists(&"KtmCombat"):
		bridge = ClassDB.instantiate(&"KtmCombat")
	else:
		push_error("KTM_DUEL missing extension")

func receive(code:int,text:String,prompts:Array,tips:Array,me:=-1,playing:=true):
	if not bridge:
		super.receive(code,text,prompts,tips,me,playing)
		return
	var notice:Array = bridge.receive(code,text,me,playing)
	var state:Array = bridge.duel_state()
	if mode=="native":
		opponent = state[0]
		hostile.assign(state[1])
		if notice:
			notify(code,notice[0],notice[1],prompts,tips)
			if code==50036 or code==50037:
				result = bridge.take_result()
		if code==50139:
			attackers.append_array(bridge.take_attackers())
		return
	var questions := []
	var messages := []
	if notice:
		notify(code,notice[0],notice[1],questions,messages)
	var first := prompts.size()
	var start := tips.size()
	super.receive(code,text,prompts,tips,me,playing)
	if state!=[opponent,hostile] or questions!=prompts.slice(first) or messages!=tips.slice(start):
		push_error("KTM_DUEL mismatch receive")

func take_result() -> Dictionary:
	var original := super.take_result()
	if bridge and mode=="compare" and bridge.take_result()!=original:
		push_error("KTM_DUEL mismatch result")
	return original

func take_attackers() -> Array:
	var original := super.take_attackers()
	if bridge and mode=="compare" and bridge.take_attackers()!=original:
		push_error("KTM_DUEL mismatch attackers")
	return original

func request(data:Dictionary,peers:Dictionary,tips:Array) -> Array:
	if not bridge:
		return super.request(data,peers,tips)
	var packet:Array = bridge.request(data.role,data.get("accepted"),peers.has(data.role))
	if mode=="native":
		if packet.is_empty():
			tips.append("Không tìm thấy người chơi tương ứng xung quanh!")
		return packet
	var original := super.request(data,peers,tips)
	if packet!=original:
		push_error("KTM_DUEL mismatch request")
	return original

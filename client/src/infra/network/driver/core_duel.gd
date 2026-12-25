extends "res://infra/network/driver/duel.gd"

var bridge:RefCounted

func _init():
	bridge = KtmCombat.new()

func receive(code:int,text:String,prompts:Array,tips:Array,me:=-1,playing:=true):
	var notice:Array = bridge.receive(code,text,me,playing)
	var state:Array = bridge.duel_state()
	opponent = state[0]
	hostile.assign(state[1])
	if notice:
		notify(code,notice[0],notice[1],prompts,tips)
		if code==50036 or code==50037:
			result = bridge.take_result()
	if code==50139:
		attackers.append_array(bridge.take_attackers())

func take_result() -> Dictionary:
	return super.take_result()

func take_attackers() -> Array:
	return super.take_attackers()

func request(data:Dictionary,peers:Dictionary,tips:Array) -> Array:
	var packet:Array = bridge.request(data.role,data.get("accepted"),peers.has(data.role))
	if packet.is_empty():
		tips.append("Không tìm thấy người chơi tương ứng xung quanh!")
	return packet

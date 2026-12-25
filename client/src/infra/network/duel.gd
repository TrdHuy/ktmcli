extends RefCounted

var opponent := -1
var hostile := {}
var result := {}
var attackers := []

func take_attackers() -> Array:
	var events := attackers
	attackers = []
	return events

func receive(code:int,text:String,prompts:Array,tips:Array,me:=-1,playing:=true):
	if not playing and code!=50139:
		return
	var fields := text.split(":")
	if fields.size()<2 or not fields[0].is_valid_int():
		return
	var id := fields[0].to_int()
	match code:
		50139:
			if fields.size()==2 and id==me and me>=0 and fields[1].is_valid_int():
				var other := fields[1].to_int()
				if other>0 and other<=2147483647:
					attackers.append(other)
		50034:
			notify(50034,id,fields[1],prompts,tips)
		50036:
			notify(50036,id,fields[1],prompts,tips)
			opponent = id
			result = {}
		50037:
			if fields.size()<3 or not fields[1].is_valid_int():
				return
			opponent = -1
			result = {} if id==-1 else {"winner":id,"opponent":fields[1].to_int()}
			notify(50037,id,fields[2],prompts,tips)
		50053:
			hostile[id] = true
		50054:
			hostile.erase(id)

func take_result() -> Dictionary:
	var value := result
	result = {}
	return value

func request(data:Dictionary,peers:Dictionary,tips:Array) -> Array:
	if data.has("accepted"):
		return [50035,"%d:%d"%[data.role,int(data.accepted)]]
	if not peers.has(data.role):
		tips.append("Không tìm thấy người chơi tương ứng xung quanh!")
		return []
	return [50034,str(data.role)]

static func notify(code:int,id:int,label:String,prompts:Array,tips:Array):
	match code:
		50034: prompts.append({1:0,2:0,3:"Mời thách đấu",4:"Người chơi [%s] muốn tỷ thí với bạn, đồng ý không?"%label,5:["1"],"duel":id})
		50036: tips.append("Bắt đầu tỷ thí với %s!"%label)
		50037: tips.append("Kết thúc tỷ thí với %s!"%label)

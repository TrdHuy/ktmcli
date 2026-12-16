extends RefCounted

const Core = preload("res://game/draw_core.gd")
var bridge := Core.create()

const SIZE := 28
var rows := []
var stop := -1
var begin := false
var claim := false
var choices := true
var remaining := 0
var index := -1
var pause := 0.0
var elapsed := 0.0
var history := []
var warning := ""

func named(data:Dictionary,items:Dictionary) -> Dictionary:
	var item:Dictionary = items.get(str(data[1]),{})
	var preview := {}
	if item:
		preview = {1:-1,2:data[1],3:-1,4:0,7:0,9:1,10:0,11:-1,12:100,13:int(item.get("Series",0))}
	return {"source":preview,"name":item.get("Name",""),"qty":data[2],"effect":data[3],
		"icon":[],"count":1,"color":Color.WHITE}

func wheel() -> Array:
	return [stop,begin,claim,choices,remaining,index,pause,elapsed,warning]

func restore(state:Array):
	stop = state[0]
	begin = state[1]
	claim = state[2]
	choices = state[3]
	remaining = state[4]
	index = state[5]
	pause = state[6]
	elapsed = state[7]
	warning = state[8]

func receive(data:Dictionary,items:Dictionary,rounds:int) -> bool:
	if not bridge:
		return script_receive(data,items,rounds)
	var reply:Array = bridge.receive(data,items,rounds)
	var opened:Array = reply[2]
	var award:int = reply[3]
	if Core.mode=="native":
		restore(reply[1])
		if opened:
			rows.clear()
			rows.append_array(opened)
			history.clear()
		if award>=0:
			history.append(rows[award])
		return reply[0]
	var previous := history.size()
	var accepted := script_receive(data,items,rounds)
	Core.compare("receive",reply[0],accepted)
	Core.compare("state",reply[1],wheel())
	if accepted and data[3][0]==0:
		Core.compare("cells",opened,rows)
	Core.compare("award",award,data[2] if history.size()>previous else -1)
	return accepted

func script_receive(data:Dictionary,items:Dictionary,rounds:int) -> bool:
	warning = ""
	var fields = data[3]
	if not fields:
		return false
	var pos:int = data[2]
	if fields[0]!=0 and not rows:
		return false
	match fields[0]:
		0:
			if not data[1] or data[1].size()!=SIZE:
				warning = "Thông tin vòng quay bị lỗi!"
				return false
			rows.clear()
			history.clear()
			for row in data[1]:
				rows.append(named(row,items))
			stop = pos
			remaining = 0
			index = pos if pos>=0 and pos<SIZE else -1
			claim = index>=0 and not rows[index].source.is_empty()
			begin = not claim
			choices = true
		1:
			if fields.size()<2 or pos<0 or pos>=SIZE or fields[1]<0:
				return false
			begin = false
			claim = false
			stop = pos
			remaining = SIZE*rounds+pos
			pause = float(fields[1])/remaining
			elapsed = 0
			index = 0
		2:
			if pos>=0 and pos<SIZE and rows[pos].qty>0 and rows[pos].source:
				history.append(rows[pos])
			stop = -1
			begin = true
			claim = false
			choices = true
		3:
			if fields.size()<3:
				return false
			begin = fields[1]==1
			claim = fields[2]==1
			choices = begin
		_:
			return false
	return true

func request(action:int,method:int) -> Dictionary:
	if not bridge:
		return script_request(action,method)
	var reply:Array = bridge.request(action,method)
	if Core.mode=="native":
		restore(reply[1])
		return reply[0]
	var order := script_request(action,method)
	Core.compare("request",reply[0],order)
	Core.compare("request state",reply[1],wheel())
	return order

func script_request(action:int,method:int) -> Dictionary:
	warning = ""
	var pending := stop>=0 and stop<SIZE
	if not rows:
		warning = "Thông tin vòng quay bị lỗi!"
	elif action==1 and begin and pending:
		warning = "Hãy nhận vật phẩm trước rồi mới tiến hành quay tiếp!"
	elif action==2 and claim and not pending:
		warning = "Không có vật phẩm nào chưa nhận!"
	if warning:
		return {}
	if action==1 and begin and not pending and method in [1,2,3]:
		begin = false
	elif action==2 and claim and pending:
		claim = false
	else:
		return {}
	choices = false
	return {"op":"draw","action":action,"method":method}

func step(delta:float) -> bool:
	if remaining<=0:
		return false
	if not bridge:
		return script_step(delta)
	var reply:Array = bridge.advance(delta)
	if Core.mode=="native":
		restore(reply[1])
		return reply[0]
	var moved := script_step(delta)
	Core.compare("step",reply[0],moved)
	Core.compare("step state",reply[1],wheel())
	return moved

func script_step(delta:float) -> bool:
	elapsed += delta
	if elapsed<pause:
		return false
	elapsed = 0.0
	remaining -= 1
	index = (index+1)%SIZE
	if remaining==0:
		index = stop
		claim = true
		begin = false
	return true

func view() -> Dictionary:
	return {"rows":rows,"index":index,"running":remaining>0,"begin":begin,"claim":claim,
		"choices":choices,"history":history}

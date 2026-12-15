extends RefCounted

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

func receive(data:Dictionary,items:Dictionary,rounds:int) -> bool:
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

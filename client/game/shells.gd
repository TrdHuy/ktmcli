extends RefCounted

const CELLS := 22
const OPTIONS := [2,10,50]
var enabled := [false,false,false,false]
var storage := 0
var stage := -1
var cleared := false
var pos := -1
var bet := 2
var left := 0
var interval := 0.0
var elapsed := 0.0
var pending := {}
var history := []
var stage_version := 0
var played := false
var shell_name := ""
var stage_labels := []
var warning := ""
const Tasks = preload("res://game/tasks.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
const FIELDS := ["enabled","storage","stage","pos","bet","left","cleared","played","interval","elapsed","history",
	"stage_version","shell_name","stage_labels","warning"]
# ktmcore/gameplay: bets, turns, history and reward labels come from ktmcore
# gameplay/shells Shells. The host copies its fields after each step.
var mirror := Core.create("gameplay",&"KtmShells")

func native() -> bool:
	return mirror!=null and Core.mode("gameplay")=="native"

# Names for the items a step can mention: the chest, the shell, a won item
# and the item cells of the wheel.
static func names(items:Dictionary,ids:Array) -> Dictionary:
	var result := {}
	for id in ids:
		var key := str(int(id))
		if items.has(key):
			result[int(id)] = str(items[key].get("Name",""))
	return result

static func config_items(config:Dictionary) -> Array:
	var ids := [745,746]
	for row in config.get("Cells",[]):
		if int(row.get("Type",-1))==3:
			ids.append_array(row.get("ValuesByStage",[]))
	return ids

func script_state() -> Dictionary:
	var result := {}
	for name in FIELDS:
		result[name] = get(name)
	return result

func adopt():
	var value:Dictionary = mirror.state()
	for name in FIELDS:
		set(name,value[name])
	if left<=0:
		pending = {}

func compare(part:String,actual,expected):
	Core.check("gameplay","shells "+part,[actual,mirror.state()],[expected,script_state()])

static func item_name(items:Dictionary,id:int) -> String:
	return Core.route("gameplay",&"KtmShells","shells item name",func(core): return core.item_name(names(items,[id]),id),
		script_item_name.bind(items,id))

static func script_item_name(items:Dictionary,id:int) -> String:
	var title:String = items.get(str(id),{}).get("Name","")
	return "[lb]"+title.replace("[","[lb]")+"]"

func record(color:String,verb:String,value:String,what:String):
	if history.size()==20:
		history.pop_front()
	history.append("[color=#%s]%s [color=green]%s[/color] [color=yellow]%s[/color].[/color]"%[color,verb,value,what])

func finish(data:Dictionary):
	stage = data.stage
	stage_version += 1
	played = true
	cleared = false
	if data.success and data.first:
		record("2aceef","Cược",str(bet),shell_name)

func request(action:int,amount:int) -> Dictionary:
	if not mirror:
		return script_request(action,amount)
	var intent:Dictionary = mirror.request(action,amount)
	var result := {"op":"shells","action":intent.action,"bet":intent.bet} if intent else {}
	if native():
		adopt()
		return result
	var expected := script_request(action,amount)
	compare("request",result,expected)
	return expected

func script_request(action:int,amount:int) -> Dictionary:
	warning = ""
	if action==0:
		return {"op":"shells","action":0,"bet":-1}
	if action not in [1,2,3] or not enabled[action] or left>0:
		return {}
	if action==1:
		if amount not in OPTIONS:
			warning = "Hãy đặt cược số vỏ sò của bạn!"
			return {}
		bet = amount
	enabled.fill(false)
	return {"op":"shells","action":action,"bet":bet if action==1 else -1}

func receive(data:Dictionary,items:Dictionary,already_open:=false):
	if not mirror:
		script_receive(data,items,already_open)
		return
	mirror.receive(data,names(items,[745,746,data.get("item",0)]),already_open)
	if native():
		adopt()
		if left>0:
			pending = data
		return
	script_receive(data,items,already_open)
	compare("receive",null,null)

func script_receive(data:Dictionary,items:Dictionary,already_open:=false):
	# A repeated open only updates controls, including during a turn.
	if data.kind==0 and already_open:
		enabled = data.enabled.duplicate()
		return
	left = 0
	pending = {}
	shell_name = script_item_name(items,746)
	match data.kind:
		0:
			cleared = false
			played = false
			stage_labels.clear()
			stage_version += 1
			history.clear()
			storage = data.storage
			stage = data.stage
			pos = data.pos
			bet = data.bet if data.bet in OPTIONS else 2
		1:
			if data.success:
				storage = data.storage
				pos = data.pos if data.pos>=0 and data.pos<CELLS else 0
				if data.count>0:
					pending = data
					left = data.count
					interval = data.ms/1000.0/left
					elapsed = 0
					enabled.fill(false)
					return
			finish(data)
		2,3:
			if data.success:
				cleared = true
				stage_version += 1
				if data.kind==3:
					record("ff8438","Đổi được",str(data.number),shell_name)
				elif data.type==0:
					record("ff52ab","Nhận","%d cái"%data.number,script_item_name(items,data.item))
				elif data.type in [1,2,3]:
					var names := ["Tinh hoạt lực","Bạc","Đồng khóa"]
					var value := str(data.number) if data.type==1 else Tasks.money(data.number)
					record("ff52ab","Nhận",value,names[data.type-1])
	enabled = data.enabled.duplicate()

func advance(delta:float) -> bool:
	if not mirror:
		return script_advance(delta)
	var moved:bool = mirror.advance(delta)
	if native():
		adopt()
		return moved
	var expected := script_advance(delta)
	compare("advance",moved,expected)
	return expected

func script_advance(delta:float) -> bool:
	if left<=0:
		return false
	elapsed += delta
	if elapsed<interval:
		return false
	elapsed = 0
	pos = (pos+1)%CELLS
	left -= 1
	if not left:
		finish(pending)
		enabled = pending.enabled.duplicate()
		pending = {}
	return true

func cell(config:Dictionary) -> Dictionary:
	for row in config.Cells:
		for point in row.Position_1+row.Position_2+row.Position_3:
			if int(point)==pos:
				return row
	return {}

func valid_stage(config:Dictionary) -> bool:
	return stage>=0 and stage<6 and stage<config.ExchangeSeashells.size() and pos>=0 and pos<CELLS

func treasure(config:Dictionary) -> bool:
	for point in config.TreasurePosition:
		if int(point)==pos:
			return true
	return false

func reward(config:Dictionary,items:Dictionary) -> String:
	if not mirror:
		return script_reward(config,items)
	var text:String = mirror.reward(config,names(items,config_items(config)))
	if native():
		return text
	var expected := script_reward(config,items)
	compare("reward",text,expected)
	return expected

func script_reward(config:Dictionary,items:Dictionary) -> String:
	if cleared or left>0:
		return ""
	var chest := treasure(config)
	if not valid_stage(config):
		if not played:
			return ""
		return "Chúc mừng bạn nhận được Bảo rương!" if chest else "Thật đáng tiếc, cần chút may mắn nữa thôi!"
	var factor:int = config.BetRates["Bet_%d"%bet]
	var template := "Nhận được [color=green]%s[/color] [color=yellow]%s[/color]"
	if chest:
		return template%["%d cái"%factor,script_item_name(items,745)]
	var row := cell(config)
	if row.is_empty() or stage>=row.ValuesByStage.size():
		return ""
	var value:int = row.ValuesByStage[stage]
	var number := str(value*factor)
	var title := ""
	match int(row.Type):
		0:
			title = "Tinh hoạt lực"
		1,2:
			title = "Bạc khóa" if int(row.Type)==1 else "Đồng khóa"
			number = Tasks.money(value*factor)
		3:
			title = script_item_name(items,value)
			number = "%d cái"%factor
		_:
			return ""
	var amount := int(config.ExchangeSeashells[stage].Value*bet/100.0)
	return template%[number,title]+" hoặc đổi được [color=green]%d[/color] [color=yellow]%s[/color]"%[amount,shell_name]

func stages(config:Dictionary,items:Dictionary) -> Array:
	if not mirror:
		return script_stages(config,items)
	var labels:Array = mirror.stages(config,names(items,config_items(config)))
	if native():
		adopt()
		return labels
	var expected := script_stages(config,items)
	compare("stages",labels,expected)
	return expected

func script_stages(config:Dictionary,items:Dictionary) -> Array:
	if cleared or left>0 or not valid_stage(config):
		return []
	# A valid treasure stage changes the selection without rewriting stage labels.
	if treasure(config):
		return stage_labels if stage_labels else ["","","","","",""]
	var row := cell(config)
	var labels := []
	for amount in row.get("ValuesByStage",[]):
		var value := int(amount)
		match int(row.Type):
			3:
				labels.append(items.get(str(value),{}).get("Name",""))
			0:
				labels.append("%d %s"%[value,row.Name])
			_:
				labels.append("%s %s"%[Tasks.money(value),row.Name])
	stage_labels = labels
	return labels

extends RefCounted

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
static var shells_core := KtmShells.new()
const FIELDS := ["enabled","storage","stage","pos","bet","left","cleared","played","interval","elapsed","history",
	"stage_version","shell_name","stage_labels","warning"]
# ktmcore/gameplay: bets, turns, history and reward labels come from ktmcore
# gameplay/shells Shells. The host copies its fields after each step.
var mirror := KtmShells.new()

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

func adopt():
	var value:Dictionary = mirror.state()
	for name in FIELDS:
		set(name,value[name])
	if left<=0:
		pending = {}

static func item_name(items:Dictionary,id:int) -> String:
	return shells_core.item_name(names(items,[id]),id)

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
	var intent:Dictionary = mirror.request(action,amount)
	var result := {"op":"shells","action":intent.action,"bet":intent.bet} if intent else {}
	adopt()
	return result

func receive(data:Dictionary,items:Dictionary,already_open:=false):
	mirror.receive(data,names(items,[745,746,data.get("item",0)]),already_open)
	adopt()
	if left>0:
		pending = data

func advance(delta:float) -> bool:
	var moved:bool = mirror.advance(delta)
	adopt()
	return moved

func cell(config:Dictionary) -> Dictionary:
	for row in config.Cells:
		for point in row.Position_1+row.Position_2+row.Position_3:
			if int(point)==pos:
				return row
	return {}

func reward(config:Dictionary,items:Dictionary) -> String:
	return mirror.reward(config,names(items,config_items(config)))

func stages(config:Dictionary,items:Dictionary) -> Array:
	var labels:Array = mirror.stages(config,names(items,config_items(config)))
	adopt()
	return labels

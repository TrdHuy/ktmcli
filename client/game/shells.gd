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

func request(action:int,amount:int) -> Dictionary:
	if action==0:
		return {"op":"shells","action":0,"bet":-1}
	if action not in [1,2,3] or not enabled[action] or left>0:
		return {}
	if action==1:
		if amount not in OPTIONS:
			return {}
		bet = amount
	enabled.fill(false)
	return {"op":"shells","action":action,"bet":bet if action==1 else -1}

func receive(data:Dictionary,items:Dictionary):
	left = 0
	match data.kind:
		0:
			cleared = false
			history.clear()
			storage = data.storage
			stage = data.stage
			pos = data.pos
			bet = data.bet if data.bet in OPTIONS else 2
		1:
			cleared = false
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
			stage = data.stage
		2:
			if data.success:
				stage = -1
				cleared = true
				var names := [items.get(str(data.item),{}).get("Name",""),"Tinh hoạt lực","Bạc","Đồng khóa"]
				if data.type in [0,1,2,3]:
					history.append("%s × %d"%[names[data.type],data.number])
		3:
			if data.success:
				stage = -1
				cleared = true
				history.append("Vỏ sò × %d"%data.number)
	enabled = data.enabled.duplicate()

func advance(delta:float) -> bool:
	if left<=0:
		return false
	elapsed += delta
	if elapsed<interval:
		return false
	elapsed = 0
	pos = (pos+1)%CELLS
	left -= 1
	if not left:
		stage = pending.stage
		enabled = pending.enabled.duplicate()
		if pending.first:
			history.append("Vỏ sò −%d"%bet)
		pending = {}
	return true

func reward(config:Dictionary,items:Dictionary) -> String:
	if cleared or pos<0 or pos>=CELLS or left>0:
		return ""
	var factor:int = config.BetRates["Bet_%d"%bet]
	for point in config.TreasurePosition:
		if int(point)==pos:
			return "%s × %d"%[items.get("745",{}).get("Name",""),factor]
	if stage<0 or stage>=config.ExchangeSeashells.size():
		return ""
	var amount := int(config.ExchangeSeashells[stage].Value*bet/100.0)
	for row in config.Cells:
		for point in row.Position_1+row.Position_2+row.Position_3:
			if int(point)==pos:
				var value:int = row.ValuesByStage[stage]
				var name:String = row.Name
				if int(row.Type)==3:
					name = items.get(str(value),{}).get("Name","")
					value = 1
				elif int(row.Type)==1:
					name = "Bạc khóa"
				return "%s × %d · Đổi %d vỏ sò"%[name,value*factor,amount]
	return ""

func stages(config:Dictionary,items:Dictionary) -> Array:
	if cleared or left>0 or stage<0 or stage>=config.ExchangeSeashells.size() or pos<0 or pos>=CELLS:
		return []
	for row in config.Cells:
		for point in row.Position_1+row.Position_2+row.Position_3:
			if int(point)!=pos:
				continue
			var labels := []
			for amount in row.ValuesByStage:
				var value := int(amount)
				match int(row.Type):
					3:
						labels.append(items.get(str(value),{}).get("Name",""))
					0:
						labels.append("%d %s"%[value,row.Name])
					_:
						labels.append("%s %s"%[preload("res://game/tasks.gd").money(value),row.Name])
			return labels
	return []

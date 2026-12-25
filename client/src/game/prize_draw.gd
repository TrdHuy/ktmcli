extends RefCounted

var bridge := KtmDraw.new()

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
	var reply:Array = bridge.receive(data,items,rounds)
	var opened:Array = reply[2]
	var award:int = reply[3]
	restore(reply[1])
	if opened:
		rows.clear()
		rows.append_array(opened)
		history.clear()
	if award>=0:
		history.append(rows[award])
	return reply[0]

func request(action:int,method:int) -> Dictionary:
	var reply:Array = bridge.request(action,method)
	restore(reply[1])
	return reply[0]

func step(delta:float) -> bool:
	if remaining<=0:
		return false
	var reply:Array = bridge.advance(delta)
	restore(reply[1])
	return reply[0]

func view() -> Dictionary:
	return {"rows":rows,"index":index,"running":remaining>0,"begin":begin,"claim":claim,
		"choices":choices,"history":history}

extends RefCounted

var data := {}
var items := {}
var skills := {}
var goods := []
var energy := [0,0]
var gene := 1
var category := -1
var kind := -1
var level := -1
var recipe := {}
var ready := false
var selected := false
var sufficient := false
var displayed_skill := -1
var pending := false
var automatic := false
var duration := -1.0
var elapsed := 0.0
var percent := 0

var core := KtmCrafting.new()
var configured := false

# One crafting panel owns one model. Tables are assigned by the host on open.
func bridge() -> RefCounted:
	if not configured and not data.is_empty():
		core.configure(data,items)
		configured = true
	return core

func sync_selection():
	var state:Dictionary = bridge().selection()
	for key in state:
		set(key,state[key])

func reset(tab:int):
	bridge().reset(tab)
	sync_selection()

func choose(group:int,type:int=-1,rank:int=-1):
	bridge().choose(group,type,rank)
	sync_selection()

func rank() -> int:
	return bridge().rank(skills)

func preview(id:int,count:int=1) -> Dictionary:
	return bridge().preview(id,count,items)

func components() -> Dictionary:
	return bridge().components()

func choices() -> Dictionary:
	return bridge().choices(skills)

func select(id:int):
	bridge().select(id,skills,energy)
	sync_selection()

func quantity(id:int) -> int:
	return bridge().quantity(id,goods)

func request() -> Dictionary:
	var result:Dictionary = bridge().request(automatic,goods)
	automatic = result.automatic
	sync_selection()
	return result.order

func begin():
	if recipe:
		percent = 0
		elapsed = 0.0
		duration = bridge().begin()

func advance(delta:float):
	if duration>=0:
		var progress:Array = core.advance(delta)
		elapsed = progress[0]
		duration = progress[1]
		percent = progress[2]

func finish():
	bridge().finish()
	sync_selection()

func details() -> String:
	return bridge().details(goods)

func observe(session:Dictionary):
	energy = session.energy
	goods = session.goods if session.goods is Array else []
	skills = session.trades if session.trades is Dictionary else {}
	for event in session.production:
		if event==50058:
			begin()
		elif event==50059:
			finish()

func status() -> Dictionary:
	return bridge().status(skills,energy,automatic)

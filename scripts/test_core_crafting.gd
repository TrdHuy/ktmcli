extends SceneTree

const Craft = preload("res://src/game/crafting.gd")
const Session = preload("res://src/infra/network/session.gd")
const View = preload("res://src/ui/crafting.gd")

func _initialize():
	await process_frame
	preload("res://tests/crafting.gd").run(root,Craft,View,Session)
	var model := Craft.new()
	var first := {"ID":21,"Belong":4,"Kind":9,"SkillLevel":1,"MakeTime":18,"Cost":5,"ExpGain":80,
		"ListProduceOut":[{"ItemTemplateID":35,"Rate":100}],"ListStuffRequest":[{"ItemTemplateID":37,"Number":2}]}
	var second := first.duplicate(true)
	second.ID = 22
	second.MakeTime = 0
	model.data = {"TotalRecipe":[first,second],"TotalSkill":[{"Gene":1,"Name":"Test","Belong":4}],
		"TotalExp":[{"Level":2,"Exp":500}],"TotalRecipeDesc":[{"KindId":9,"Name":"A"}]}
	model.items = {"35":{"Name":"Áo","Series":1,"DetailType":3,"IsEquip":true},"37":{"Name":"Vải"}}
	var state := {"energy":[0,5],"goods":[{2:37,9:1},{2:37,9:1}],"trades":{4:{2:1,3:50}},"production":[]}
	model.observe(state)
	assert(model.request().has("warning"))
	model.choose(4,9,1)
	assert(model.rows_of(4).map(func(row): return row.ID)==[21,22] and model.trade_level(4)==1)
	assert(model.preview(37,2).source[9]==2 and model.stock[37]==2)
	model.select(21)
	assert(is_same(model.recipe,first) and model.components().materials[0].owned==2)
	assert(model.request()=={"op":"craft","id":21})
	state.production = [50058]
	model.observe(state)
	model.advance(0.5)
	assert(model.percent==50 and model.status().pending)
	model.select(22)
	assert(is_same(model.recipe,second) and not model.ready and model.request().is_empty())
	model.advance(0.5)
	assert(model.percent==100 and model.pending)
	state.production = [50059]
	state.energy[1] = 0
	model.observe(state)
	assert(model.ready and not model.pending)
	model.automatic = true
	state.goods.clear()
	assert(model.request().has("warning") and not model.automatic)
	state.goods.append({2:37,9:2})
	assert(model.request()=={"op":"craft","id":22})
	state.production = [50058,50059]
	model.observe(state)
	model.advance(0)
	assert(model.ready and model.percent==100 and model.duration<0)
	print("PASS crafting ","native")
	quit()

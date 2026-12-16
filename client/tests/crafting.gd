extends RefCounted

class Capture extends Node:
	var frames := []
	func send_text(code:int,message:String):
		frames.append([code,message])
		return true

static func run(root,Model,View,Session):
	var craft = Model.new()
	var ui = View.new()
	root.add_child(ui)
	ui.show()
	ui.panel.show()
	var recipe := {"ID":31,"Belong":2,"Kind":4,"SkillLevel":2,"MakeTime":36,"Cost":7,"ExpGain":80,
		"ListProduceOut":[{"ItemTemplateID":15,"Rate":65},{"ItemTemplateID":16,"Rate":35}],
		"ListStuffRequest":[{"ItemTemplateID":18,"Number":2},{"ItemTemplateID":404,"Number":2}]}
	var locked := recipe.duplicate(true)
	locked.SkillLevel = 5
	locked.ID = 32
	var missing := recipe.duplicate(true)
	missing.ID = 33
	missing.ListProduceOut[0].ItemTemplateID = 404
	craft.data = {"TotalSkill":[{"Gene":1,"Belong":1,"Name":"A"},{"Gene":0,"Belong":2,"Name":"B"}],
		"TotalRecipe":[recipe,locked,missing],"TotalRecipeDesc":[{"KindId":4,"Name":"Type"}],
		"TotalExp":[{"Level":3,"Exp":900}]}
	craft.items = {"15":{"Name":"Áo","Series":1,"DetailType":3,"IsEquip":true},
		"16":{"Name":"B"},"18":{"Name":"C"}}
	var state := {"energy":[6,999],"trades":{2:{2:2,3:180}},"goods":[],"production":[]}
	craft.observe(state)
	ui.refresh(craft.choices(),0)
	ui.update_status(craft.status())
	assert(ui.summary.text.contains("Tinh lực 999") and ui.experience.report.text=="N/A")
	assert(ui.menus[1].text=="--- Danh mục ---" and ui.menus[2].disabled and not ui.cost.visible)
	ui.changed(ui.menus[1].item_count-1,1)
	assert(ui.events.pop_front().id==-1)
	craft.reset(0)
	craft.choose(2)
	ui.refresh(craft.choices(),1)
	assert(not ui.menus[2].disabled and ui.menus[3].disabled)
	craft.choose(2,4)
	ui.refresh(craft.choices(),2)
	assert(ui.menus[3].get_item_text(0)=="Cấp độ 2" and ui.menus[3].item_count==2)
	craft.choose(2,4,2)
	var choices:Dictionary = craft.choices()
	assert(choices.recipes.keys()==[31] and choices.cards[0].element=="Hệ Thủy")
	assert(choices.cards[0].hue==Color("8abdff"))
	ui.refresh(choices,3)
	ui.recipes.get_child(0).pressed.emit()
	assert(ui.events.pop_front()=={"op":"production","id":31,"action":"select"})
	craft.select(31)
	ui.update_status(craft.status())
	assert(ui.summary.text.contains("Hoạt lực 6") and ui.experience.report.text=="180/900")
	assert(ui.cost.get_theme_color("font_color")==Color.RED and ui.once.disabled)
	craft.energy[0] = 7
	craft.select(31)
	ui.update_status(craft.status())
	assert(ui.cost.get_theme_color("font_color")==Color.GREEN and not ui.once.disabled)
	assert(ui.gain.text.contains("80"))
	var components:Dictionary = craft.components()
	assert(components.products.size()==2 and components.materials.size()==1)
	assert(components.products[0].source[13]==1 and components.products[0].source[12]==100)
	components.products[0].color = Color.YELLOW
	ui.display_components(components,{})
	var product = ui.products.get_child(0)
	assert(product.get_child(1).get_theme_color("font_color")==Color.YELLOW)
	assert(product.get_child(2).text=="65%" and ui.products.get_child(1).get_child(2).text=="35%")
	ui.materials.get_child(0).get_child(0).pressed.emit()
	var inspect:Dictionary = ui.events.pop_front()
	assert(inspect.op=="inspect_item" and inspect.row[2]==18 and inspect.row[9]==2)
	craft.automatic = true
	assert(craft.request().warning=="Số lượng C không đủ!" and not craft.automatic)
	craft.goods = [{2:18,9:1},{2:18,9:1}]
	craft.automatic = true
	var session = Session.new()
	session.driver.free()
	session.driver = Capture.new()
	root.add_child(session)
	session.phase = "playing"
	session.perform("craft",craft.request())
	assert(session.driver.frames==[[50058,"31"]])
	ui.update_status(craft.status())
	assert(ui.close.disabled and not ui.all.visible and ui.stop.visible and not ui.menus[0].disabled)
	ui.stop.pressed.emit()
	assert(ui.events.pop_front().action=="stop")
	craft.automatic = false
	craft.begin()
	craft.advance(1)
	assert(craft.percent==50 and craft.request().is_empty())
	craft.advance(1)
	assert(craft.percent==100 and craft.pending)
	state.production = [50059]
	state.trades[2][2] = 3
	state.energy[0] = 0
	craft.observe(state)
	ui.update_status(craft.status())
	# Unity FinishProgress re-enables both craft buttons even if points changed.
	assert(not ui.close.disabled and ui.all.visible and not ui.once.disabled)
	assert(ui.experience.report.text=="Cấp tối đa")
	craft.choose(-1)
	ui.refresh(craft.choices(),1)
	ui.update_status(craft.status())
	assert(not ui.cost.visible and ui.once.disabled and not ui.products.get_child_count())
	session.free()
	ui.free()
	print("PASS craft choices, product previews, series, materials, point colors, stop, limits and 50058")

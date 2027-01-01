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
	# Nghề A không có công thức nào nên không hiện ra.
	assert(ui.menus[1].disabled and ui.menus[1].text=="Trống" and ui.reason.text=="Chưa có công thức nào." and not ui.cost.visible)
	craft.reset(0)
	craft.arrange()
	assert([craft.category,craft.kind,craft.level,int(craft.recipe.ID)]==[2,4,2,31] and craft.selected)
	ui.refresh(craft.choices(),0)
	assert(ui.menus.map(func(menu): return menu.text)==["Chế tạo","B","Type","Cấp độ 2"])
	assert(ui.recipes.get_child(0).button_pressed and not ui.reason.text and ui.menus[3].item_count==1)
	ui.changed(0,1)
	assert(ui.events.pop_front()=={"op":"production","id":2,"action":"category"})
	# Nghề chưa tới bậc thấp nhất của loại.
	craft.skills = {2:{2:1,3:0}}
	craft.arrange(2)
	ui.refresh(craft.choices(),1)
	assert(not craft.selected and ui.reason.text=="Loại này cần nghề cấp 2. Nghề của bạn cấp 1.")
	assert(ui.menus[3].disabled and ui.menus[3].text=="Chưa mở")
	# Nhiệm vụ cần món chưa mở, rồi món đã mở.
	craft.wanted = [999,16]
	assert(craft.seek() and craft.note=="Nhiệm vụ cần B: nghề B phải đạt cấp 2, hiện cấp 1." and craft.status().hint==craft.note)
	craft.skills = state.trades
	assert(craft.seek() and craft.recipe.ID==31 and not craft.note)
	craft.wanted = []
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
	assert(ui.cost.text=="Tốn 7 hoạt lực (có 6)" and ui.hint.text=="Thiếu hoạt lực: cần 7, đang có 6.")
	craft.energy[0] = 7
	craft.select(31)
	ui.update_status(craft.status())
	assert(ui.cost.get_theme_color("font_color")==Color.GREEN and ui.once.disabled)
	assert(ui.hint.text=="Thiếu C: có 0/2. Chạm vào món để xem mô tả.",ui.hint.text)
	assert(ui.gain.text=="Kinh nghiệm nghề +80")
	var components:Dictionary = craft.components()
	assert(components.products.size()==2 and components.materials.size()==1)
	assert(components.products[0].source[13]==1 and components.products[0].source[12]==100)
	components.products[0].color = Color.YELLOW
	ui.display_components(components,{})
	var product = ui.products.get_child(0)
	assert(product.get_child(1).get_theme_color("font_color")==Color.YELLOW)
	assert(product.get_child(2).text=="65%" and ui.products.get_child(1).get_child(2).text=="35%")
	var short = ui.materials.get_child(0).get_child(2)
	assert(short.text=="Có 0/2" and short.get_theme_color("font_color")==Color.RED)
	ui.materials.get_child(0).get_child(0).pressed.emit()
	var inspect:Dictionary = ui.events.pop_front()
	assert(inspect.op=="inspect_item" and inspect.row[2]==18 and inspect.row[9]==2)
	craft.automatic = true
	assert(craft.request().warning=="Số lượng C không đủ!" and not craft.automatic)
	craft.goods = [{2:18,9:1},{2:18,9:1}]
	craft.count()
	ui.update_status(craft.status())
	assert(not ui.once.disabled and ui.hint.text.begins_with("Đủ nguyên liệu."))
	ui.display_components(craft.components(),{})
	assert(ui.materials.get_child(0).get_child(2).text=="Có 2/2")
	craft.wanted = [15]
	assert(craft.status().hint.begins_with("Nhiệm vụ đang cần món này."))
	craft.wanted = []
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
	# Unity mở lại hai nút chế dù đã hết hoạt lực. Ở đây nút khóa và nói thiếu gì, hồi đủ thì tự mở (KiemTheMobile#465).
	assert(not ui.close.disabled and ui.all.visible and ui.once.disabled and ui.hint.text=="Chế xong, món mới đã vào túi. Muốn làm thêm thì gom đủ nguyên liệu và hoạt lực.")
	assert(ui.hint.get_theme_color("font_color")==Color.GREEN)
	var button = ui.once
	state.production = []
	state.energy[0] = 7
	state.goods = [{2:18,9:2}]
	craft.observe(state)
	ui.update_status(craft.status())
	assert(not ui.once.disabled and ui.once==button)
	# Server từ chối giữa lúc Chế tất cả: dừng, nói rõ, không tính là chế xong (KiemTheMobile#485).
	craft.automatic = true
	assert(craft.request()=={"op":"craft","id":31} and craft.automatic)
	state.production = [-50059]
	craft.observe(state)
	ui.update_status(craft.status())
	assert(not craft.automatic and not craft.pending and not craft.finished() and craft.refused)
	assert(ui.all.visible and not ui.close.disabled and ui.hint.text.begins_with("Chưa chế được") and ui.hint.get_theme_color("font_color")==Color.RED)
	craft.full = true
	ui.update_status(craft.status())
	assert(ui.once.disabled and ui.hint.text=="Túi đầy, cần 1 ô trống để nhận món.")
	craft.full = false
	state.production = []
	craft.observe(state)
	assert(craft.request().id==31 and not craft.refused)
	state.production = [50059]
	craft.observe(state)
	craft.full = true
	assert(craft.status().hint=="Chế xong, món mới đã vào túi. Túi đã đầy, dọn 1 ô trống để làm tiếp.")
	craft.full = false
	state.production = []
	ui.events = []
	ui.guide.pressed.emit()
	assert(ui.events==[{"op":"guide_start","name":"crafting"}])
	assert(ui.experience.report.text=="Cấp tối đa")
	craft.choose(2,77)
	ui.refresh(craft.choices(),1)
	ui.update_status(craft.status())
	assert(not ui.cost.visible and ui.once.disabled and not ui.products.get_child_count())
	session.free()
	ui.free()
	print("PASS craft choices, product previews, series, materials, point colors, stop, limits and 50058")

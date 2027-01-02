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
	locked.ListProduceOut = [{"ItemTemplateID":17,"Rate":100}]
	var missing := recipe.duplicate(true)
	missing.ID = 33
	missing.ListProduceOut[0].ItemTemplateID = 404
	craft.data = {"TotalSkill":[{"Gene":1,"Belong":1,"Name":"A"},{"Gene":0,"Belong":2,"Name":"B"}],
		"TotalRecipe":[recipe,locked,missing],"TotalRecipeDesc":[{"KindId":4,"Name":"Type"}],
		"TotalExp":[{"Level":3,"Exp":900}]}
	craft.items = {"15":{"Name":"Áo","Series":1,"DetailType":3,"IsEquip":true},
		"16":{"Name":"B"},"17":{"Name":"Giáp dài"},"18":{"Name":"C"}}
	var show := func(depth:int):
		var choices:Dictionary = craft.choices()
		choices.rows = craft.rows_of(craft.category).map(craft.listing).filter(func(row): return not row.is_empty())
		ui.refresh(choices,depth)
		ui.display_components(craft.components(),{})
		ui.update_status(craft.status())
	var state := {"energy":[6,999],"trades":{2:{2:2,3:180}},"goods":[],"production":[]}
	craft.observe(state)
	show.call(0)
	# Nghề A không có công thức nào nên không hiện ra.
	assert(ui.energies.map(func(node): return node.text)==["Tinh lực  999","Hoạt lực  6"])
	assert(ui.empty.visible and ui.empty.text=="Chưa có công thức nào." and not ui.cost.visible and ui.once.disabled and not ui.trades)
	craft.reset(0)
	craft.arrange()
	assert([craft.category,craft.kind,craft.level,int(craft.recipe.ID)]==[2,4,2,31] and craft.selected)
	show.call(0)
	# Món máy chưa có dữ liệu (33) không lên danh sách, món nghề chưa tới thì có khóa.
	assert(ui.trades.map(func(node): return node.text)==["B"] and ui.trades[0].button_pressed and ui.modes[1].button_pressed)
	assert(ui.list.rows.map(func(row): return row.id)==[31,32] and ui.list.lines[0].node.button_pressed)
	assert(ui.list.rows[0].note=="Cấp 2 · Hệ Thủy" and ui.list.rows[1].note=="Cần nghề cấp 5" and ui.list.lines[1].lock.visible)
	assert(ui.title.text=="Áo" and ui.about.text=="Type · Cấp 2 · Hệ Thủy" and ui.rank.text=="B cấp 2" and ui.tally.text=="EXP 180/900")
	# Tìm không cần dấu, lọc theo cấp, theo hệ, theo đủ nguyên liệu.
	for pair in [["giap",[32]],["ÁO",[31]],["zz",[]],["",[31,32]]]:
		ui.search.text = pair[0]
		ui.filter(false)
		assert(ui.list.rows.map(func(row): return row.id)==pair[1],pair[0])
		assert(ui.empty.visible==pair[1].is_empty())
	ui.levels.select(2)
	ui.filter(false)
	assert(ui.levels.item_count==3 and ui.list.rows.map(func(row): return row.id)==[32])
	ui.levels.select(0)
	ui.series.select(1)
	ui.filter(false)
	assert(ui.series.item_count==2 and ui.list.rows.map(func(row): return row.id)==[31])
	ui.clear_filters()
	ui.show_enough([])
	ui.only.button_pressed = true
	assert(ui.list.rows.is_empty() and ui.empty.text=="Chưa món nào đủ nguyên liệu.")
	ui.show_enough([31])
	assert(ui.list.rows.size()==1)
	ui.only.button_pressed = false
	# Chọn nhóm, nghề, món: chỉ gửi yêu cầu, sáng hay không do game đáp lại.
	ui.modes[0].pressed.emit()
	assert(ui.events.pop_front()=={"op":"production","id":1,"action":"tab"} and ui.modes[1].button_pressed)
	ui.trades[0].pressed.emit()
	assert(ui.events.is_empty(),"bấm nghề đang mở thì thôi")
	ui.list.lines[1].node.pressed.emit()
	assert(ui.events.pop_front()=={"op":"production","id":32,"action":"select"} and not ui.list.lines[1].node.button_pressed)
	# Món nghề chưa tới: xem được, không chế được, nói rõ cần cấp mấy.
	craft.inspect(32)
	show.call(2)
	assert(craft.locked and not craft.selected and craft.request().is_empty() and craft.components().materials.size()==1)
	assert(ui.once.disabled and ui.all.disabled and ui.note.text=="Cần nghề B cấp 5, hiện cấp 2." and ui.note.get_theme_color("font_color")==View.BAD)
	assert(ui.about.text=="Type · Cấp 5" and ui.list.lines[1].node.button_pressed)
	# Nhiệm vụ cần món chưa mở, rồi món đã mở.
	craft.skills = {2:{2:1,3:0}}
	craft.wanted = [999,16]
	assert(craft.seek() and craft.note=="Nhiệm vụ cần B: nghề B phải đạt cấp 2, hiện cấp 1." and craft.status().hint==craft.note)
	craft.skills = state.trades
	assert(craft.seek() and craft.recipe.ID==31 and not craft.note and craft.status().hint.begins_with("Thiếu"))
	craft.wanted = []
	# Thiếu cả hoạt lực lẫn nguyên liệu thì nói đủ cả hai.
	show.call(2)
	assert(ui.cost.text=="Hoạt lực 7 · EXP +80" and ui.once.disabled and ui.most.disabled and ui.more.disabled)
	assert(ui.note.text=="Thiếu hoạt lực: cần 7, đang có 6.\nThiếu C: có 0/2. Chạm vào món để xem mô tả.",ui.note.text)
	craft.energy[0] = 7
	craft.select(31)
	ui.update_status(craft.status())
	assert(ui.once.disabled and ui.note.text=="Thiếu C: có 0/2. Chạm vào món để xem mô tả.",ui.note.text)
	var components:Dictionary = craft.components()
	assert(components.products.size()==2 and components.materials.size()==1)
	assert(components.products[0].source[13]==1 and components.products[0].source[12]==100)
	assert(ui.chances.get_parsed_text()=="Thành phẩm: Áo 65% · B 35%",ui.chances.get_parsed_text())
	var short = ui.materials.get_child(0).get_meta("figure")
	assert(short.text=="0/2" and short.get_theme_color("font_color")==View.BAD)
	# Chạm nguyên liệu: nói lấy ở đâu. Món không có công thức thì không có nút sang công thức.
	ui.materials.get_child(0).pressed.emit()
	assert(ui.bubble_shade.visible and "Có 0, cần 2." in ui.bubble_text.text and not ui.bubble_go.visible and ui.bubble_look.visible)
	ui.bubble_look.pressed.emit()
	var inspect:Dictionary = ui.events.pop_front()
	assert(inspect.op=="inspect_item" and inspect.row[2]==18 and inspect.row[9]==2 and not ui.bubble_shade.visible)
	ui.energies[1].pressed.emit()
	assert("Hoạt Khí Tán" in ui.bubble_text.text and not ui.bubble_look.visible)
	ui.bubble_shade.hide()
	craft.automatic = true
	assert(craft.request().warning=="Số lượng C không đủ!" and not craft.automatic)
	# Đủ cho ba lần: chọn số lần, số có/cần và tiêu hao đổi theo.
	craft.goods = [{2:18,9:1},{2:18,9:6}]
	craft.energy[0] = 30
	craft.count()
	show.call(2)
	assert(craft.times(recipe)==3 and craft.times(locked)==0 and 31 in craft.enough() and 32 not in craft.enough())
	assert(not ui.once.disabled and ui.note.text=="Đủ nguyên liệu" and ui.mark.visible and ui.note.get_theme_color("font_color")==View.GOOD)
	ui.change(2)
	assert(ui.figure.text=="2" and ui.materials.get_child(0).get_meta("figure").text=="7/4" and ui.cost.text=="Hoạt lực 14 · EXP +160")
	ui.most.pressed.emit()
	assert(ui.amount==3 and ui.more.disabled and ui.most.disabled==false)
	ui.change(9)
	assert(ui.amount==3)
	ui.once.pressed.emit()
	assert(ui.events.pop_front()=={"op":"production","action":"make","times":3})
	ui.all.pressed.emit()
	assert(ui.events.pop_front()=={"op":"production","action":"make","times":0})
	craft.wanted = [15]
	assert(craft.status().hint=="Nhiệm vụ đang cần món này.")
	craft.wanted = []
	# Một đợt ba lần, món thật vào túi trước lời báo của server.
	craft.start(5)
	assert(craft.total==3 and craft.automatic)
	var session = Session.new()
	session.driver.free()
	session.driver = Capture.new()
	root.add_child(session)
	session.phase = "playing"
	session.perform("craft",craft.request())
	assert(session.driver.frames==[[50058,"31"]])
	ui.update_status(craft.status())
	assert(not ui.all.visible and ui.stop.visible and ui.note.text=="Đang làm 1/3" and ui.progress.visible and ui.once.disabled)
	assert(ui.modes[0].mouse_filter==Control.MOUSE_FILTER_IGNORE and ui.trades[0].mouse_filter==Control.MOUSE_FILTER_IGNORE)
	ui.stop.pressed.emit()
	assert(ui.events.pop_front().action=="stop")
	craft.begin()
	craft.advance(1)
	assert(craft.percent==50 and craft.request().is_empty())
	craft.advance(1)
	assert(craft.percent==100 and craft.pending)
	state.energy = [23,999]
	state.goods = [{2:18,9:5},{2:16,9:1}]
	craft.observe(state)
	assert(craft.delivery.take().is_empty(),"server chưa báo xong thì chưa nhận món")
	state.production = [50059]
	craft.observe(state)
	var got:Array = craft.delivery.take()
	assert(got==[{"turn":1,"items":{16:1}}],str(got))
	assert(craft.automatic and craft.turn==1 and craft.total==3)
	ui.receive([{"id":16,"name":"B","count":1,"color":Color.WHITE}],1)
	ui.update_status(craft.status())
	assert(ui.note.text=="Đang làm 2/3" and ui.outcome[0]=="Nhận 1 B")
	# Lần hai: bấm dừng thì làm nốt rồi thôi. Món vào túi sau lời báo.
	craft.request()
	craft.stop()
	ui.update_status(craft.status())
	assert(craft.stopping and ui.stop.disabled and ui.note.text=="Làm nốt lần này rồi dừng.")
	craft.observe(state)
	assert(craft.delivery.take().is_empty() and craft.total==0 and craft.turn==2 and craft.finished())
	ui.update_status(craft.status())
	assert(ui.note.text=="Dừng ở 2/3." and ui.all.visible and not ui.once.disabled)
	state.production = []
	state.goods.append({2:15,9:1})
	craft.observe(state)
	got = craft.delivery.take()
	assert(got==[{"turn":2,"items":{15:1}}],str(got))
	ui.receive([{"id":15,"name":"Áo","count":1,"color":Color.WHITE}],2)
	assert(ui.note.text=="Dừng ở 2/3.")
	# Chế một lần cuối cùng rồi hết nguyên liệu: là chế xong, không phải dừng giữa chừng.
	state.goods = [{2:18,9:4}]
	craft.observe(state)
	ui.make(false)
	ui.events.clear()
	craft.start(2)
	for i in 2:
		craft.request()
		ui.update_status(craft.status())
		state.goods = [{2:18,9:2-2*i}]
		state.production = [50059]
		craft.observe(state)
		ui.update_status(craft.status())
	assert(craft.total==0 and craft.turn==2 and not ui.outcome,str(ui.outcome))
	craft.advance(2)
	craft.observe(state.merged({"production":[]},true))
	assert(craft.delivery.take()[0]["items"].is_empty(),"không thấy món nào mới thì không đoán")
	ui.receive([],1)
	assert(ui.note.text=="Chế xong, món mới đã vào túi.")
	# Hồi đủ hoạt lực thì nút tự mở (KiemTheMobile#465).
	state.production = []
	state.energy = [0,999]
	craft.select(31)
	craft.observe(state)
	ui.update_status(craft.status())
	assert(ui.once.disabled)
	state.energy = [7,999]
	state.goods = [{2:18,9:2}]
	craft.observe(state)
	ui.update_status(craft.status())
	assert(not ui.once.disabled)
	# Server từ chối giữa lúc Chế tất cả: dừng, nói rõ, không tính là chế xong (KiemTheMobile#485).
	craft.start(0)
	ui.make(true)
	assert(craft.request()=={"op":"craft","id":31} and craft.automatic)
	state.production = [-50059]
	craft.observe(state)
	ui.update_status(craft.status())
	assert(not craft.automatic and not craft.pending and not craft.finished() and craft.refused)
	assert(ui.all.visible and ui.note.text.begins_with("Chưa chế được") and ui.note.get_theme_color("font_color")==View.BAD)
	craft.full = true
	craft.select(31)
	ui.update_status(craft.status())
	assert(ui.once.disabled and ui.note.text=="Túi đầy, cần 1 ô trống để nhận món.")
	craft.full = false
	state.production = []
	craft.observe(state)
	assert(craft.request().id==31 and not craft.refused)
	# Mất mạng: server không trả lời thì bảng tự mở lại sau một lúc.
	craft.advance(2)
	assert(craft.pending)
	craft.advance(13)
	assert(not craft.pending and craft.refused and craft.status().hint.begins_with("Server chưa trả lời."))
	ui.events = []
	ui.guide.pressed.emit()
	assert(ui.events==[{"op":"guide_start","name":"crafting"}])
	state.trades[2][2] = 3
	craft.observe(state)
	ui.update_status(craft.status())
	assert(ui.tally.text=="Cấp tối đa" and ui.rank.text=="B cấp 3")
	session.free()
	ui.free()
	print("PASS bảng Kỹ Năng Sống: tìm, lọc, khóa, số lần, đợt, món nhận được, dừng, từ chối và 50058")

extends "test_hud_effects.gd"
# Bố cục màn chính theo ảnh của KiemTheMobile#409: nút ở đúng chỗ thì chạm phải ăn, có hay chưa có 13 hình mới đều phải đủ mảnh.
const NEW := ["hud/nen_vai","hud/bang_nhiem_vu","hud/bang_chat","hud/nen_ten_ban_do","hud/bt_mau","hud/bt_noi","hud/bt_the",
	"hud/nut_hao_huu","hud/nut_bang_hoi","hud/vong_phu"]

# Không có server: gói gửi đi coi như đã gửi, không thì lưu thiết lập làm phiên bị coi là mất mạng.
class Mute extends "res://src/infra/network/driver.gd":
	func write_frame(_packet:PackedByteArray) -> Error:
		return OK

func pull(point:Vector2,finger:int):
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = root.get_final_transform()*point
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func enter(art:Dictionary):
	scene = Scene.new()
	scene.link.driver.free()
	scene.link.driver = Mute.new()
	root.add_child(scene)
	var look := old_art()
	for key in ["Avarta_Class","Background_Level","Joytick","Joytick_Click"]:
		look[key] = look.Male_1
	scene.view.open(look,{},art)
	scene.view.startup.hide()
	scene.link.driver.character = {5:87,9:300,12:6,16:640,17:800,18:120,19:300,20:50,21:100,44:1000}
	scene.enter_phase("playing")
	scene.view.cover.hide()
	bar = scene.view.hud.skill_bar
	scene.data = SCREEN.duplicate(true)
	scene.data.bar = [timed(),timed(),timed(),timed(),timed(),timed(),timed(),timed()]
	scene.view.profile.update_mode(0,0,scene.view.hud.textures)
	scene.paint()

func run():
	root.size = Vector2i(1280,720)
	DirAccess.make_dir_recursive_absolute(base)
	# Nút đánh do game nhận, thanh nút do ui vẽ: hai bên phải cùng một chỗ.
	var pad = preload("res://src/game/pad.gd")
	var skills = preload("res://src/ui/skill_bar.gd")
	check(pad.ATTACK==skills.HUB and pad.ATTACK_REACH==skills.HUB_REACH,"game và ui đặt nút đánh khác chỗ")
	var plain := main_art()
	var full := main_art("",NEW)
	for drawn in [false,true]:
		enter(full if drawn else plain)
		await process_frame
		scene.paint()
		check_art(drawn)
		await check_touch()
		await check_ring()
		await check_small()
		await check_fight()
		await check_route()
		check_links()
		await check_fold()
		scene.free()
	await check_zoom()
	for name in DirAccess.get_files_at(base):
		DirAccess.remove_absolute(base+"/"+name)
	DirAccess.remove_absolute(base)
	print("FAIL hud layout %d"%failures if failures else "PASS hud layout: art with and without the new pieces, portrait press, links, zoomed frames")
	quit(mini(failures,1))

func shows(node,key:String) -> bool:
	return node==scene.view.hud.kit.image(key)

func check_art(drawn:bool):
	var ui = scene.view
	var hud = ui.hud
	check(hud.kit!=null and hud.kit.ready([NEW[0]])==drawn,"gói thử không đúng")
	check((hud.paper.material==null)==drawn and (hud.town_paper.material==null)==drawn,"giấy sau tên phải theo gói hình, có mới %s"%drawn)
	check(hud.icons.all(func(picture): return (picture!=null)==drawn),"hình đầu ba thanh, có mới %s"%drawn)
	check(bar.ring==("hud/vong_phu" if drawn else "hud/vong_ky_nang"),"vòng nút phụ, có mới %s"%drawn)
	check(shows(ui.bottom.skins.friends.picture,"hud/nut_hao_huu" if drawn else "hud/menu_hao_huu")
		and shows(ui.bottom.skins.guild.picture,"hud/nut_bang_hoi" if drawn else "hud/menu_bang_hoi"),"hình Hảo Hữu, Bang Hội, có mới %s"%drawn)
	var chat = ui.chat.preview
	check(shows(chat.paper.get_theme_stylebox("panel").picture,"hud/bang_chat" if drawn else "chung/o_nhap_toi"),"nền khung chat, có mới %s"%drawn)
	check(chat.background.get_rect().encloses(chat.scroll.get_rect()) and (chat.background.size.x-chat.scroll.get_rect().end.x+chat.background.position.x>150)==drawn,"chữ chat phải chừa lầu các, có mới %s"%drawn)
	check(shows(ui.team.mini.frame.get_theme_stylebox("panel").picture,"hud/bang_nhiem_vu" if drawn else "chung/khung_hop_thoai"),"khung nhiệm vụ, có mới %s"%drawn)
	check(ui.quick_items.bar.position.is_equal_approx(root.get_visible_rect().size-Vector2(608,126)*1280/2230),"hai ô vật phẩm nhanh sai chỗ")

# Chân dung phải nhúc nhích ngay lúc chạm.
func check_touch():
	var portrait:Control = scene.view.hud.portrait
	var spot:Vector2 = scene.view.profile.portrait_hit.get_global_rect().get_center()
	check(portrait.get_global_rect().has_point(spot),"chỗ chạm chân dung lệch hình")
	send(spot,true)
	await wait(0.15)
	check(portrait.offset_transform_scale.x<0.99,"chạm chân dung không thấy gì")
	send(spot,false,0,true)
	await wait(0.5)
	check(is_equal_approx(portrait.offset_transform_scale.x,1.0),"chân dung không trở lại")

# Cụm nút theo ảnh của KiemTheMobile#509: khinh công là chỗ cuối của cung trong, nút thiết lập ở dưới nút đánh,
# vòng sáng chỉ hiện khi đã đặt.
func check_ring():
	var ui = scene.view
	var hub:Vector2 = bar.cells[0][0]
	var setup = ui.bottom.get("setup")
	if not setup:
		check(false,"chưa có nút thiết lập kỹ năng")
		return
	var aura:Dictionary = scene.data.aura
	scene.data.aura = {}
	scene.paint()
	var jump:Vector2 = ui.bottom.jump.get_global_rect().get_center()
	var place:Vector2 = (jump-hub)/bar.factor
	check(place.distance_to(Vector2(191,-161))<2,"khinh công chưa ở chỗ cuối của cung trong: %s"%place)
	place = (setup.get_global_rect().get_center()-hub)/bar.factor
	check(place.distance_to(Vector2(0,163))<2,"nút thiết lập chưa ở dưới nút đánh: %s"%place)
	ui.drain()
	for row in [[jump,{"op":"jump"}],[setup.get_global_rect().get_center(),{"op":"tree","action":"keys"}]]:
		check(bar.at(row[0])<0 and scene.ui.actions().hit(row[0]).slot<0,"chỗ của %s còn là ô kỹ năng"%row[1].op)
		send(row[0],true,3)
		await wait(0.05)
		send(row[0],false,3)
		await wait(0.05)
		check(ui.drain().filter(func(event): return event.op in ["jump","tree"])==[row[1]],"bấm không ra %s"%row[1])
	# Góc khung của nút tròn là chỗ của ô bên cạnh.
	var corner:Vector2 = ui.bottom.jump.size*0.06
	check(not ui.bottom.jump._has_point(corner) and ui.bottom.jump._has_point(ui.bottom.jump.size/2),"khinh công nhận chạm ở góc khung")
	check(ui.guide.spots.seek("hud.jump")[1].get_center().is_equal_approx(jump),"hướng dẫn chỉ sai nút khinh công")
	# Chỗ nút thoi cũ: trống tới khi có vòng sáng.
	var old:Vector2 = hub+Vector2(-239,-295)*bar.factor
	check(bar.at(old)<0 and not bar.slots[8].visible,"chưa đặt vòng sáng mà chỗ nút thoi cũ còn nhận chạm")
	for on in [false,true]:
		scene.data.aura = {"id":31,"icon":TILES["708-1"],"active":on}
		scene.paint()
		check(bar.slots[8].visible and bar.slots[8].look.chosen==on and scene.ui.actions().hit(old).slot==8,"đã đặt vòng sáng mà không bật tắt được, đang bật %s"%on)
	scene.data.aura = {}
	scene.paint()
	check(not bar.slots[8].visible and bar.at(old)<0,"gỡ vòng sáng mà nút còn lại")
	scene.data.aura = aura
	scene.paint()

# Ba ô kỹ năng sát cạnh phải (KiemTheMobile#509): bấm như các ô khác, ô trống ẩn và không nhận chạm, nút đánh luôn hiện.
func check_small():
	var kept:Array = scene.data.bar
	var row:Dictionary = kept[0]
	scene.data.bar = [row,row,{},{},{},row,{},row]
	scene.paint()
	var corner := root.get_visible_rect().size
	for i in [[5,Vector2(78,262)],[6,Vector2(78,160)],[7,Vector2(78,58)]]:
		check(bar.cells[i[0]][0].distance_to(corner-i[1]*bar.factor)<1,"ô %d sai chỗ"%i[0])
	for i in 8:
		var shown:bool = i in [0,1,5,7]
		var hit = scene.ui.actions().hit(bar.cells[i][0])
		check(bar.slots[i].visible==shown and (hit.slot==i)==shown and (bar.at(bar.cells[i][0])==i)==shown,"ô %d: trống thì ẩn, có chiêu thì hiện"%i)
	scene.data.bar = [{},{},{},{},{},{},{},{}]
	scene.paint()
	check(bar.slots[0].visible and bar.at(bar.cells[0][0])==0,"nút đánh phải luôn hiện")
	scene.data.bar = kept
	scene.paint()

# Trọn đường từ ngón tay tới game: ui, flow rồi game. Gọi thẳng controls().handle() thì không thấy flow chặn (KiemTheMobile#509).
func check_route():
	var ui = scene.view
	var fight = ui.auto_panel.launch
	var skills = scene.field.skill_buttons
	scene.take_frame()
	scene.field.online = true
	scene.field.alive = true
	scene.game.desk.context = {"aura":"-1_0","faction":0,"route":0,"level":87,"points":0,"learned":[]}
	scene.field.spells = preload("res://src/game/spells.gd").new({"skills":{},"curves":{}})
	scene.field.effect_tables = {"icons":{}}
	scene.game.desk.options = preload("res://src/infra/network/preferences.gd").defaults()
	var spot:Vector2 = fight.get_global_rect().get_center()
	var tap := func(place:Vector2):
		send(place,true,3)
		await wait(0.05)
		send(place,false,3)
		scene.flush()
		scene.data.skill_mode = scene.field.combat_indicator()
		scene.paint()
	skills.mode = 0
	fight.last = fight.TRAIN
	for mode in [fight.TRAIN,0]:
		await tap.call(spot)
		check(skills.mode==mode,"chạm nút tự đánh: game ở chế độ %d, cần %d"%[skills.mode,mode])
	for i in 3:                                                   # Train, PK, Tắt trong bảng chọn
		fight.menu.show()
		await tap.call(fight.options[i].get_global_rect().get_center())
		check(skills.mode==[fight.TRAIN,fight.PK,0][i],"bảng chọn dòng %d: game ở chế độ %d"%[i,skills.mode])
	# Ngón đầu đang giữ cần điều khiển: ngón hai vẫn mở được bảng và chọn được từng dòng.
	var pad = scene.field.pad
	var stick:Vector2 = pad.presentation(root.get_visible_rect().size,0.0).center
	send(stick,true,0)
	await wait(0.05)
	pull(stick+Vector2(60,0),0)
	check(pad.owner_finger==0 and pad.intent.x>0,"chạm cần điều khiển không ăn")
	for i in 3:
		send(spot,true,1)
		await wait(0.6)
		send(spot,false,1)
		var place:Vector2 = fight.options[i].get_global_rect().get_center()
		send(place,true,1)
		await wait(0.05)
		send(place,false,1)
		scene.flush()
		check(skills.mode==[fight.TRAIN,fight.PK,0][i] and not fight.menu.visible,"đang giữ cần thì ngón hai không chọn được dòng %d, game ở chế độ %d"%[i,skills.mode])
		check(pad.owner_finger==0 and pad.intent.x>0,"chọn dòng %d làm rơi cần điều khiển (KiemTheMobile#530)"%i)
		skills.mode = 0
		fight.menu.hide()
	send(stick,false,0)
	check(pad.owner_finger==-1 and pad.intent==Vector2.ZERO,"nhả ngón mà cần không về giữa")
	for on in [true,false]:
		scene.data.directional = skills.directional
		scene.paint()
		scene.act({"op":"auto_panel"})
		check(ui.auto_panel.panel.visible and ui.auto_panel.aim.button_pressed!=on,"bảng Tự Đánh không mở, hoặc hiện sai cách nhắm")
		ui.auto_panel.aim.button_pressed = on
		ui.auto_panel.finish(true)
		scene.flush()
		check(skills.directional==on,"đổi cách nhắm trong bảng Tự Đánh mà game không đổi")
	# Xem bot: chỉ người đang giữ quyền điều khiển mới bật được.
	var rules = scene.flow.rules
	rules.spectating = true
	for grip in rules.Grip.values():
		rules.grip = grip
		var mine:bool = grip==rules.Grip.MINE
		skills.mode = 0
		skills.directional = false
		scene.route("auto_fight",{"mode":"pk"})
		scene.route("aim",{"directional":true})
		scene.settle()
		check((skills.mode==fight.PK)==mine and skills.directional==mine,"xem bot, quyền %d: tự đánh và cách nhắm %s"%[grip,"phải chạy" if mine else "phải bị chặn"])
	rules.spectating = false
	rules.grip = rules.Grip.NONE
	skills.mode = 0
	skills.directional = false
	scene.data.skill_mode = 0
	scene.paint()

# Nút tự đánh (KiemTheMobile#509): chạm bật tắt theo chế độ chọn gần nhất, giữ nửa giây mở bảng chọn.
func check_fight():
	var ui = scene.view
	var fight = ui.auto_panel.launch
	var fresh = fight.get_script().new()                       # nút vừa dựng, chưa ai chạm
	root.add_child(fresh)
	await wait(0.7)
	check(not fresh.menu.visible,"chưa ai chạm mà bảng chọn đã mở")
	fresh.menu.free()
	fresh.free()
	var spot:Vector2 = fight.get_global_rect().get_center()
	var corner := root.get_visible_rect().size
	check(spot.distance_to(corner-Vector2(657.5,240)*bar.factor)<1.5,"nút tự đánh sai chỗ: %s"%((corner-spot)/bar.factor))
	check(ui.guide.spots.seek("hud.auto")==[fight],"hướng dẫn chưa chỉ vào nút tự đánh")
	var orders := func(): return ui.drain().filter(func(event): return event.op in ["auto_fight","auto_panel"])
	orders.call()
	for step in [[0,"train","Tắt"],[7,"","Train"],[8,"","PK"],[0,"pk","Tắt"],[7,"","Train"],[0,"train","Tắt"]]:
		scene.data.skill_mode = step[0]
		scene.paint()
		check(fight.NAMES[fight.mode]==step[2] and scene.view.clicks.lit.get(fight,false)==(step[0]!=0),"chế độ %d: sai chữ hoặc sai sáng"%step[0])
		send(spot,true,3)
		await wait(0.05)
		send(spot,false,3)
		check(orders.call()==[{"op":"auto_fight","mode":step[1]}] and not fight.menu.visible,"chạm lúc chế độ %d không ra '%s'"%step.slice(0,2))
	for i in 4:
		send(spot,true,3)
		await wait(0.4)
		check(not fight.menu.visible,"chưa giữ đủ nửa giây mà bảng chọn đã mở")
		await wait(0.2)
		check(fight.menu.visible,"giữ nửa giây mà bảng chọn không mở")
		send(spot,false,3)
		check(orders.call().is_empty() and fight.menu.visible,"nhấc tay sau khi giữ không được bật tắt tự đánh")
		check(root.get_visible_rect().encloses(fight.menu.get_global_rect()) and not fight.menu.get_global_rect().intersects(fight.get_global_rect()),"bảng chọn ra ngoài màn hoặc đè nút")
		var place:Vector2 = fight.options[i].get_global_rect().get_center()
		send(place,true)
		send(place,false)
		await wait(0.05)
		check(orders.call()==[fight.ROWS[i][1]] and not fight.menu.visible,"bảng chọn: dòng %d không ăn"%i)
	send(spot,true,3)
	await wait(0.6)
	send(spot,false,3)
	send(Vector2(corner.x/2,corner.y/3),true)
	send(Vector2(corner.x/2,corner.y/3),false)
	check(not fight.menu.visible,"chạm ra ngoài mà bảng chọn còn mở")
	scene.data.skill_mode = 0
	scene.paint()

func check_links():
	var ui = scene.view
	for key in ["friends","guild"]:
		var hits := []
		var source:Button = {"friends":ui.friends.launch,"guild":ui.guild.launch}[key]
		source.pressed.connect(func(): hits.append(key))
		ui.bottom.quick[key].pressed.emit()
		check(hits==[key],"nút %s hàng dưới không mở gì"%key)

func tap(node:Control):
	var spot := node.get_global_rect().get_center()
	send(spot,true)
	await wait(0.05)
	send(spot,false)
	await wait(0.45)
	scene.view.profile.update_mode(0,0,scene.view.hud.textures)
	scene.paint()

# Thu gọn cụm nhân vật (KiemTheMobile#429): bấm nút thật, mọi thứ chạm được vẫn ăn ở cả hai trạng thái, qua đổi map và đăng nhập lại thì giữ nguyên.
func check_fold():
	var ui = scene.view
	var hud = ui.hud
	if not ui.has_method("fold_role"):
		check(false,"chưa có nút thu gọn cụm nhân vật")
		return
	var buffs := func(n): return range(n).map(func(i): return {"icon":TILES.buff,"timer":"1:00","id":i+1,"name":"Buff","level":1,"attributes":"Sát thương"})
	scene.data.effects = buffs.call(1)
	scene.paint()
	var opened:Vector2 = hud.cluster().size
	var mini_top:float = ui.team.mini.position.y
	for compact in [false,true]:
		if compact:
			await tap(ui.profile.fold)
		check(hud.compact==compact and hud.band.visible==compact and hud.paper.visible!=compact and ui.team.launcher.visible!=compact,"trạng thái thu gọn %s không đổi đủ mảnh"%compact)
		check(ui.team.mini.visible,"thu gọn %s làm mất bảng nhiệm vụ"%compact)
		var life:Rect2 = hud.gauge_box(0)
		check(hud.trails[0].size.is_equal_approx(life.size) and hud.trails[0].cot[-1].x<=life.size.x and is_equal_approx(hud.trails[0].position.y,life.position.y*hud.trails[0].scale.y),"lớp phủ thanh máu lệch thanh, thu gọn %s"%compact)
		check(hud.portrait.get_global_rect().is_equal_approx(ui.profile.portrait_hit.get_global_rect()),"chỗ chạm chân dung lệch hình, thu gọn %s"%compact)
		ui.profile.events.clear()
		await tap(ui.profile.portrait_hit)
		check(ui.profile.events==[{"op":"profile"}],"chạm chân dung không mở bảng, thu gọn %s"%compact)
		ui.profile.events.clear()
		await tap(ui.profile.mode)
		check(ui.profile.modes.visible and ui.profile.modes.position.y>=ui.profile.mode.get_rect().end.y,"nút PK không mở bảng, thu gọn %s"%compact)
		ui.profile.modes.hide()
		await tap(hud.strip.slots[0].button)
		check(hud.popup.visible,"chạm hiệu ứng không hiện chi tiết, thu gọn %s"%compact)
		hud.popup.hide()
	check(hud.cluster().size.y<opened.y*0.7 and ui.team.mini.position.y<mini_top and hud.cluster().end.y<ui.team.mini.position.y,"bảng nhiệm vụ chưa dời lên: %s, %s"%[hud.cluster(),ui.team.mini.position])
	check(ui.board.origin.y<200*ui.team.launcher.scale.y,"bảng sự kiện chưa dời lên")
	var width:float = hud.band.size.x
	scene.data.effects = buffs.call(3)
	scene.paint()
	check(is_equal_approx(hud.band.size.x-width,hud.strip.WIDTH*2),"dải phải dài theo số hiệu ứng")
	for phase in ["loading_region","playing","reconnecting","playing","guest","roster","loading_region","playing"]:
		scene.enter_phase(phase)
	scene.view.cover.hide()
	scene.paint()
	check(hud.compact and hud.band.visible and ui.team.mini.lift>0,"đổi map, đăng nhập lại thì phải giữ thu gọn")
	await tap(ui.profile.fold)
	check(not hud.compact and hud.cluster().size.is_equal_approx(opened) and is_equal_approx(ui.team.mini.position.y,mini_top) and ui.team.launcher.visible,"mở lại không về như cũ")

class Probe extends "res://src/ui/ink_box.gd":
	var seen := []
	func _draw(item:RID,rect:Rect2):
		seen.append([base,rect])
		super(item,rect)

# Cụm nhân vật vẽ theo khung 2230x1080 đang phóng: khung 9 mảnh phải biết phép phóng đó, vẽ xong thì bỏ.
func check_zoom():
	enter(main_art())
	var hud = scene.view.hud
	var probe := Probe.new()
	for key in ["picture","sides","glow","spread","ratio"]:
		probe.set(key,hud.skins.level.get(key))
	hud.skins.level = probe
	hud.queue_redraw()
	await process_frame
	await process_frame
	check(probe.seen.size()>0 and probe.seen[0][0].is_equal_approx(Transform2D(0,Vector2.ONE*1280/2230,0,Vector2.ZERO)) and probe.seen[0][1]==hud.LEVEL,"biển cấp vẽ sai chỗ: %s"%[probe.seen])
	check(probe.base==Transform2D.IDENTITY,"vẽ xong mà còn giữ phép phóng")
	scene.free()

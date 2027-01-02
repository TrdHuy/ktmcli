extends "test_interface_kit.gd"
# Phản hồi của nút kỹ năng và cần điều khiển (KiemTheMobile#409), chạm qua đúng đường của client.
const Desk = preload("res://src/game/skill_desk.gd")
const Quickbar = preload("res://src/game/quickbar.gd")

class Scene extends "parts/client_scene.gd":
	var data := {}
	var fighting := false
	func _init():
		super()
		link.driver.set_process(false)
	func paint():
		take_frame()
		ui.screen().layout(Vector2(1280,720),0.0)
		var next := Ui.Scene.new()
		next.state = data.duplicate(true)
		next.fighting = fighting
		next.radar = {"focus":Vector2(640,360),"rows":[],"allowed":false,"tasks":{},"sources":{}}
		ui.screen().draw(next)

var scene:Scene
var bar

func timed(left:=0.0,duration:=0.0,extra:={}) -> Dictionary:
	return {"id":1,"icon":TILES["708-1"],"timer":{"duration":duration,"left":left}}.merged(extra,true)

func send(point:Vector2,down:bool,finger:=0,canceled:=false):
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = root.get_final_transform()*point
	event.pressed = down
	event.canceled = canceled
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func value(index:int,key:String) -> float:
	return bar.slots[index].light.material.get_shader_parameter(key)

func wait(seconds:float):
	await create_timer(seconds).timeout

# Màn chính đã mặc bộ hình mới và đang chơi.
func begin(art:Dictionary,sounds:Array):
	root.size = Vector2i(1280,720)
	scene = Scene.new()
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
	for sound in sounds:
		scene.view.clicks.voices[sound] = {}
	scene.data = SCREEN.duplicate(true)

func finish(name:String,parts:String):
	scene.free()
	for file in DirAccess.get_files_at(base):
		DirAccess.remove_absolute(base+"/"+file)
	DirAccess.remove_absolute(base)
	print("FAIL %s %d"%[name,failures] if failures else "PASS %s: %s"%[name,parts])
	quit(int(failures>0))

func run():
	DirAccess.make_dir_recursive_absolute(base)
	begin(main_art(),["antique_metal","wooden_knock","qi_release","energy_recharge"])
	scene.data.bar = [timed(),timed(),timed(5.0,10.0),timed(0.0,0.0,{"short":true}),timed(0.0,0.0,{"blocked":true}),timed(),timed(),{}]
	scene.paint()
	check(bar.slots.size()==9 and bar.cells.size()==9,"thanh nút phải theo bộ mới")
	check_gains()
	await check_press()
	await check_refusal()
	await check_cooldown()
	await check_casts()
	await check_swing()
	await check_calm()
	await check_bars()
	await check_quiet()
	await check_stick()
	check_judge()
	finish("hud effects","press, second finger, refusal, cooldown, cast sounds, cast wave, calm, health trail, idle, joystick, mana")

# Tiếng và nhịp rung từ lúc hỏi lần trước.
func heard() -> Array:
	return [Array(scene.view.clicks.take()),scene.view.clicks.take_buzz()]

# Server báo ai vừa ra chiêu nào.
func casts(rows:Array):
	scene.link.driver.skill_events = rows.map(func(row): return {1:row[0],2:0,3:row[1],4:0,5:0,6:false})
	scene.paint()

# Chỗ của dòng "Tự động đánh" tới được chữ thưởng qua đúng đường vẽ của client (KiemTheMobile#422).
func check_gains():
	var gains = scene.view.gains
	gains.play({"text":"Kinh nghiệm +1062","money":false})
	for on in [true,false]:
		scene.fighting = on
		scene.paint()
		gains._process(0.0)
		var strip = scene.view.caption.duel
		check(strip.visible==on,"dòng tự động đánh không theo cảnh")
		check(not on or not gains.active[0].label.get_global_rect().intersects(scene.view.caption.shown()[0]),"chữ thưởng đè dòng tự động đánh")
	gains.clear()

func check_press():
	var place:Vector2 = bar.cells[0][0]
	scene.data.aura = {"id":31,"icon":TILES["708-1"],"active":false}
	scene.paint()
	heard()
	send(place,true,2)
	check(heard()==[[],12],"chạm nút đánh phải rung một lần và chưa kêu")
	send(bar.cells[8][0],true,3)
	check(heard()==[["antique_metal"],12],"chạm vòng sáng phải kêu và rung")
	await wait(0.25)
	check(is_equal_approx(bar.slots[0].body.scale.x,0.9) and value(0,"giu")==1.0 and bar.slots[0].light.visible,"giữ nút mà không lún hoặc không sáng")
	check(bar.slots[8].body.scale.x<0.96 and bar.slots[1].body.scale.x==1,"ngón thứ hai: sai nút lún")
	check(bar.slots[0].position==place and bar.at(place)==0,"vùng chạm bị dời theo hiệu ứng")
	send(bar.cells[0][0],true,4)
	check(heard()==[[],0],"ngón thứ hai chạm cùng nút thì không rung lại")
	send(place,false,4)
	check(bar.slots[0].held,"nhả ngón thứ hai mà nút nhả theo")
	send(place,false,2)
	check(bar.slots[8].held and not bar.slots[0].held,"nhả ngón này làm nhả nút của ngón kia")
	send(Vector2(640,300),false,3)
	await wait(0.6)
	check(bar.slots[0].body.scale==Vector2.ONE and bar.slots[8].body.scale==Vector2.ONE and not bar.slots[0].light.visible and not bar.slots[0].light.is_processing(),"nhả ra mà nút chưa về như cũ")
	check(heard()==[[],0],"nhả ra không được kêu hay rung thêm")
	send(place,true,2)
	send(place,false,2,true)
	check(not bar.slots[0].held,"hủy chạm mà nút còn lún")
	heard()
	scene.view.dialogue.show()
	send(place,true,2)
	check(not bar.slots[0].held and heard()==[[],0],"hộp thoại đang mở mà nút vẫn lún, kêu hoặc rung")
	send(place,false,2)
	scene.view.dialogue.hide()
	await wait(0.6)

func check_refusal():
	for row in [[1,false,"dùng được"],[2,true,"đang hồi"],[3,true,"thiếu nội lực"],[4,true,"sai vũ khí"]]:
		send(bar.cells[row[0]][0],true)
		check(heard()==([["wooden_knock"],0] if row[1] else [[],12]),"nút %s: sai tiếng hoặc sai rung"%row[2])
		var shaken := 0.0
		for i in 8:
			await process_frame
			shaken = maxf(shaken,absf(bar.slots[row[0]].body.position.x))
		check((value(row[0],"loi")>0)==row[1] and (shaken>0.2)==row[1],"nút %s: báo từ chối sai"%row[2])
		check((value(row[0],"giu")>0)!=row[1],"nút %s: sáng sai"%row[2])
		send(bar.cells[row[0]][0],false)
	check(bar.slots[3].look.dim and not bar.slots[1].look.dim,"thiếu nội lực mà hình không mờ")
	await wait(0.6)

func check_cooldown():
	var slot = bar.slots[2]
	check(is_equal_approx(value(2,"con"),0.5) and slot.seconds==5,"đang hồi mà không quét hoặc sai số giây")
	scene.data.bar[2].timer.left = 0.4
	scene.paint()
	check(slot.seconds==1 and value(2,"loe")==1,"còn 0,4 giây phải hiện 1 và chưa lóe")
	scene.data.bar[2].timer.left = 0.0
	scene.paint()
	check(slot.seconds==0 and value(2,"con")==0 and value(2,"loe")==0,"hồi xong phải lóe và hết số")
	check(heard()==[[],0],"hồi xong chiêu không do ngón tay bấm thì phải im")
	await wait(0.8)
	check(not slot.light.visible,"lóe xong lớp sáng còn hiện")
	scene.data.bar[2].timer.left = 10.0
	scene.paint()
	check(value(2,"khi")<0.1 and slot.light.visible,"ra chiêu mà không có vòng khí")
	scene.data.bar[2] = timed(7.0,10.0,{"id":9})
	slot.light.nghi()
	scene.paint()
	check(value(2,"khi")==1 and value(2,"loe")==1,"đổi sang chiêu khác đang hồi mà tưởng vừa ra chiêu")
	scene.data.bar[2] = timed(0.0,10.0,{"id":10})
	scene.paint()
	check(value(2,"loe")==1 and value(2,"con")==0,"đổi sang chiêu đã sẵn sàng mà tưởng vừa hồi xong")
	scene.data.bar[2].timer = {"duration":1.0,"left":0.9}
	scene.paint()
	check(slot.seconds==0,"hồi chiêu ngắn thì không hiện số")
	scene.data.bar[2] = timed()
	scene.paint()
	await wait(0.8)

# Tiếng ra chiêu theo tin của server, một lần cho mỗi cú bấm. Hồi xong chỉ kêu cho chiêu vừa bấm và hồi lâu.
func check_casts():
	scene.data.bar[1] = timed(0.0,10.0,{"id":21,"quiet":true})
	scene.data.bar[2] = timed(0.0,0.0,{"id":22})
	scene.paint()
	heard()
	casts([[1,21]])
	check(heard()==[[],0],"tự đánh ra chiêu thì phải im")
	send(bar.cells[1][0],true)
	heard()
	casts([[5,21],[1,99]])
	check(heard()==[[],0],"chiêu của người khác, chiêu khác của mình không được tính cho nút vừa bấm")
	casts([[1,21]])
	check(heard()==[["qi_release"],0],"server nhận chiêu thì kêu, không rung thêm")
	casts([[1,21],[1,21]])
	check(heard()==[[],0],"giữ nút thì chỉ lần đầu kêu")
	send(bar.cells[1][0],false)
	scene.data.bar[1].timer.left = 5.0
	scene.paint()
	scene.data.bar[1].timer.left = 0.0
	scene.paint()
	check(heard()==[["energy_recharge"],0],"chiêu vừa bấm hồi xong phải kêu")
	scene.data.bar[1].timer.left = 5.0
	scene.paint()
	scene.data.bar[1].timer.left = 0.0
	scene.paint()
	check(heard()==[[],0],"lần hồi sau của tự đánh phải im")
	send(bar.cells[1][0],true)
	send(bar.cells[1][0],false)
	casts([[1,21]])
	heard()
	scene.data.bar[1].timer = {"duration":1.0,"left":0.9}
	scene.paint()
	scene.data.bar[1].timer.left = 0.0
	scene.paint()
	check(heard()==[[],0],"chiêu hồi ngắn không được kêu khi hồi xong")
	send(bar.cells[2][0],true)
	send(bar.cells[2][0],false)
	heard()
	casts([[1,22]])
	check(heard()==[[],0],"chiêu đã có tiếng riêng thì không chồng thêm")
	send(bar.cells[1][0],true)
	send(bar.cells[1][0],false)
	heard()
	await wait(bar.ECHO/1000.0+0.1)
	scene.paint()
	casts([[1,21]])
	check(heard()==[[],0],"tin tới sau cú bấm quá lâu là của tự đánh")
	var full:Dictionary = scene.data.bar[1]
	scene.data.bar[1] = {}
	scene.data.aura = {"id":0,"icon":[],"active":false}
	scene.paint()
	for index in [1,7,8]:
		send(bar.cells[index][0],true)
		send(bar.cells[index][0],false)
	check(heard()==[[],0],"chạm ô trống không được rung hay kêu")
	scene.data.bar[1] = full
	scene.data.aura = {"id":31,"icon":TILES["708-1"],"active":false}
	scene.paint()
	send(bar.cells[8][0],true)
	send(bar.cells[8][0],false)
	check(heard()==[["antique_metal"],12],"bật vòng sáng phải kêu và rung")
	scene.data.bar[1] = timed()
	scene.data.bar[2] = timed()
	scene.paint()
	await wait(0.8)

# Chiêu không hồi: vòng khí ở đúng ô mỗi lần server báo mình ra chiêu, không cần ngón tay bấm (KiemTheMobile#432).
func check_swing():
	var slot = bar.slots[0]
	for i in 3:
		scene.data.bar[i].id = 11+i
	scene.data.bar[2].timer = {"duration":10.0,"left":0.0}
	scene.paint()
	await wait(0.6)
	casts([[5,11]])
	check(value(0,"khi")==1,"người khác ra chiêu mà ô của mình lan")
	casts([[1,11]])
	check(value(0,"khi")<0.1 and slot.light.visible,"tự đánh bằng chiêu ở ô chính mà ô không lan")
	check(value(0,"chem")<0.1 and value(1,"khi")==1,"vệt kiếm và vòng khí chỉ có ở ô ra chiêu")
	slot.light._process(0.0)
	check(value(0,"giu")>0.6 and slot.body.scale.x<0.97 and not slot.held,"ô chính phải nháy sáng và nhún theo nhát đánh")
	casts([[1,13]])
	check(value(2,"khi")==1,"chiêu có hồi phải lan theo đồng hồ, không lan hai lần")
	await wait(0.6)
	check(not slot.light.visible and slot.body.scale==Vector2.ONE,"lan xong lớp sáng còn hiện hoặc nút chưa về cỡ cũ")
	casts([[1,12]])
	check(value(1,"khi")<0.1 and value(1,"chem")==1,"ô phụ có vòng khí, không có vệt kiếm")
	send(bar.cells[0][0],true)
	await wait(0.2)
	casts([[1,11]])
	await process_frame
	check(value(0,"giu")==1 and is_equal_approx(slot.body.scale.x,0.9),"đang giữ nút mà nhát đánh làm nút bật lên")
	send(bar.cells[0][0],false)
	await wait(0.6)
	heard()
	scene.ui.state.spectator = true
	casts([[1,11]])
	check(value(0,"khi")<0.1 and heard()==[[],0],"xem bot đánh thì ô phải lan và im")
	scene.ui.state.spectator = false
	await wait(1.1)

func check_calm():
	scene.ui.feel(true,true)
	scene.data.aura.active = true
	scene.data.skill_mode = 8
	scene.paint()
	send(bar.cells[1][0],true)
	send(bar.cells[3][0],true,1)
	await wait(0.12)
	check(bar.slots[1].body.scale==Vector2.ONE and bar.slots[3].body.position==Vector2.ZERO,"giảm chuyển động mà nút còn co hoặc lắc")
	check(value(1,"giu")>0.5 and value(3,"loi")>0,"giảm chuyển động vẫn phải đổi màu")
	bar.slots[1].cast()
	check(value(1,"khi")==1,"giảm chuyển động mà còn vòng khí")
	check(not (bar.slots[8].pulse and bar.slots[8].pulse.is_valid()) and not scene.view.auto_panel.launch.material,"giảm chuyển động mà nút đang bật còn nhịp hoặc viền chạy")
	send(bar.cells[1][0],false)
	send(bar.cells[3][0],false,1)
	var view = scene.view
	var moving := [view.top_functions,view.radar,view.local_map,view.quest_layer(),view.life_trail]
	check(moving.all(func(piece): return piece.calm),"giảm chuyển động mà vệt sáng hoặc huy hiệu nhiệm vụ còn chạy")
	check(not view.hurt_edge,"rìa đỏ phải chưa có trước đòn đầu")
	view.feel([{"leader":true,"taken":true,"kind":5,"amount":50}],{"level":87,"values":[50,1,1,0],"limits":[100,1,1,1]},1000)
	check(view.hurt_edge and view.hurt_edge.calm and not view.hurt_edge.visible,"rìa đỏ tạo lúc đang giảm chuyển động mà vẫn ửng theo đòn")
	moving.append(view.hurt_edge)
	scene.ui.feel(true,false)
	check(not moving.any(func(piece): return piece.calm),"bật lại chuyển động mà vệt sáng hoặc huy hiệu còn đứng yên")
	scene.ui.feel(true,true)
	check(view.hurt_edge.calm,"đổi cài đặt lúc đang chơi mà rìa đỏ không nhận")
	scene.ui.feel(true,false)
	check(bar.slots[8].pulse.is_valid() and scene.view.auto_panel.launch.material!=null,"bật lại chuyển động mà nút đang bật đứng yên")
	scene.data.aura.active = false
	scene.data.skill_mode = 0
	scene.paint()
	check(not scene.view.auto_panel.launch.material,"tắt tự đánh mà viền còn chạy")
	heard()
	await wait(0.6)

func hurt(health:int,mana:=50):
	scene.data.vitals = {"level":87,"values":[health,mana,100,0],"limits":[100,100,100,1]}
	scene.paint()

# Vệt máu mất chậm, ánh hồi máu, nhịp đỏ khi máu thấp.
func check_bars():
	var hud = scene.view.hud
	var blood = hud.trails[0]
	var mana = hud.trails[1]
	scene.data.vitals = {}
	scene.paint()
	hurt(90)
	await wait(0.1)
	check(not blood.visible and not mana.visible,"vừa vào game mà thanh đã báo mất hoặc hồi máu")
	for j in 2:
		var box:Rect2 = hud.gauge_box(j)
		check(hud.trails[j].size.is_equal_approx(box.size) and hud.trails[j].cot[-1].x<=box.size.x and is_equal_approx(hud.trails[j].position.y,box.position.y*hud.trails[j].scale.y),"lớp phủ lệch thanh %d"%j)
	hurt(60)
	await process_frame
	check(blood.visible and blood.tre>0.85 and is_equal_approx(blood.day,0.6) and not mana.visible,"mất máu mà không có vệt trễ")
	await wait(1.6)
	check(not blood.visible and not blood.is_processing(),"vệt trễ rút xong mà lớp phủ còn chạy")
	hurt(80)
	await process_frame
	check(blood.visible and blood.hoi>0.5,"hồi máu mà không có ánh")
	hurt(20,10)
	await wait(1.6)
	check(blood.visible and blood.material.get_shader_parameter("nguy")>0 and not mana.visible,"máu thấp phải có nhịp đỏ, nội lực thấp thì không")
	hurt(0,10)
	await wait(1.6)
	check(not blood.visible,"chết rồi mà còn nhịp đỏ")
	scene.data.vitals = {}
	scene.paint()
	hurt(20)
	await wait(0.1)
	check(blood.visible,"vào game lúc máu thấp mà không có nhịp đỏ")
	hurt(100)
	await wait(0.8)
	check(not blood.visible,"đầy máu mà lớp phủ còn hiện")
	scene.data.vitals = {"level":87,"values":[100,100,100,0],"limits":[125,125,100,1]}
	scene.paint()
	for bar in hud.trails:
		check(is_equal_approx(bar.hien,0.8) and is_equal_approx(bar.tre,0.8),"mức tối đa đổi mà thanh chạy như vừa mất")
	await wait(0.1)
	check(not blood.visible and not mana.visible,"mức tối đa đổi mà lớp phủ còn hiện")

func check_quiet():
	var drawn := [0]
	for slot in bar.slots:
		for part in [slot.body,slot.rim,slot.count]:
			part.draw.connect(func(): drawn[0] += 1)
	scene.view.auto_panel.launch.draw.connect(func(): drawn[0] += 1)
	for i in 10:
		scene.paint()
		await process_frame
	check(drawn[0]==0,"đứng yên mà vẽ lại %d lần"%drawn[0])
	check(bar.slots.all(func(slot): return not slot.light.visible and not slot.light.is_processing()),"đứng yên mà lớp sáng còn hiện")
	check(not scene.view.hud.pad.arc.visible or scene.view.hud.pad.held,"đứng yên mà cung sáng của cần còn hiện")
	scene.data.skill_mode = 8
	scene.paint()
	await process_frame
	check(drawn[0]==1,"bật tự đánh chỉ được vẽ lại một nút, đã vẽ %d"%drawn[0])

func check_stick():
	var pad = scene.view.hud.pad
	var home := Vector2(170,560)
	var stick := {"center":home,"diameter":160.0,"alpha":0.3,"offset":Vector2.ZERO,"handle":80.0}
	scene.data.stick = stick
	scene.paint()
	await wait(0.8)
	check(pad.position==home and is_equal_approx(pad.modulate.a,pad.REST) and not pad.arc.visible,"cần lúc nghỉ sai chỗ hoặc sai độ rõ")
	stick.merge({"center":Vector2(260,500),"alpha":1.0},true)
	scene.paint()
	stick.offset = Vector2(0,-60)
	scene.paint()
	await wait(0.15)
	check(pad.position==Vector2(260,500) and pad.modulate.a==1 and pad.knob.position==Vector2(0,-60),"núm không theo ngón tay hoặc cần chưa hiện rõ")
	check(pad.arc.visible and pad.arc.material.get_shader_parameter("aim").is_equal_approx(Vector2(0,-0.75)),"cung sáng sai hướng")
	stick.merge({"center":home,"alpha":0.3,"offset":Vector2.ZERO},true)
	scene.paint()
	check(pad.position==Vector2(260,500) and pad.modulate.a==1,"thả ra mà cần nhảy ngay về chỗ cũ")
	await wait(0.9)
	scene.paint()
	check(pad.position==home and is_equal_approx(pad.modulate.a,pad.REST) and pad.knob.position==Vector2.ZERO and not pad.arc.visible,"thả xong cần chưa về chỗ nghỉ")
	stick.center = Vector2(200,600)
	scene.paint()
	check(pad.position==stick.center,"đổi cỡ màn mà cần đứng yên")

# Game chấm từng nút: tiêu hao so với nội lực đang có, vũ khí đang cầm.
func check_judge():
	var field = scene.field
	field.spells = load("res://src/game/spells.gd").new({"curves":{"c":{"1281":{"1":[0,1,range(100).map(func(i): return 10*(i+1))]}}},"skills":{
		"5":{"ID":5,"Type":1,"WeaponLimit":0,"FactionID":0,"SubID":0,"SkillCostType":1,"RawPropertiesConfig":"c"},
		"6":{"ID":6,"Type":1,"WeaponLimit":3,"FactionID":0,"SubID":0,"SkillCostType":1,"RawPropertiesConfig":"none"}}})
	var silent := {"CastActionID":11,"MaleCastSound":"","FemaleCastSound":"","TargetType":"self"}
	check(Quickbar.quiet(silent),"chiêu tự thân không có tiếng nào phải tính là im")
	for change in [{"CastActionID":9},{"MaleCastSound":"a"},{"FemaleCastSound":"a"},{"TargetType":"enemy"}]:
		check(not Quickbar.quiet(silent.merged(change,true)),"chiêu đã có tiếng riêng: %s"%[change])
	var desk = scene.game.world.skills
	desk.desk.session.learned = [{2:5,3:4,6:0},{2:6,3:1,6:0}]
	for row in [[39,true],[40,false]]:
		desk.desk.session.vitals = {"level":1,"values":[100,row[0],100,0],"limits":[100,100,100,1]}
		var slots:Array = desk.judge([{"id":5},{},{"id":6}])
		check(slots[0].short==row[1] and not slots[0].blocked,"nội lực %d: chấm sai"%row[0])
		check(slots[0].quiet,"nút không ghi chiêu im")
		check(slots[1].is_empty() and slots[2].blocked and not slots[2].short,"ô trống hoặc sai vũ khí: chấm sai")
	check(desk.prices.size()==2,"bảng tiêu hao phải dò một lần cho mỗi chiêu")

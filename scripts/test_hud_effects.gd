extends "test_interface_kit.gd"
# Phản hồi của nút kỹ năng và cần điều khiển (KiemTheMobile#409), chạm qua đúng đường của client.
const Desk = preload("res://src/game/skill_desk.gd")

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

func parameter(node,key:String):
	return node.light.material.get_shader_parameter(key)

func wait(seconds:float):
	await create_timer(seconds).timeout

func run():
	root.size = Vector2i(1280,720)
	DirAccess.make_dir_recursive_absolute(base)
	scene = Scene.new()
	root.add_child(scene)
	var look := old_art()
	for key in ["Avarta_Class","Background_Level","Joytick","Joytick_Click"]:
		look[key] = look.Male_1
	scene.view.open(look,{},main_art())
	scene.view.startup.hide()
	scene.link.driver.character = {5:87,9:300,12:6,16:640,17:800,18:120,19:300,20:50,21:100,44:1000}
	scene.enter_phase("playing")
	scene.view.cover.hide()
	bar = scene.view.hud.skill_bar
	scene.data = SCREEN.duplicate(true)
	scene.data.bar = [timed(),timed(),timed(5.0,10.0),timed(0.0,0.0,{"short":true}),timed(0.0,0.0,{"blocked":true})]
	scene.paint()
	check(bar.slots.size()==9 and bar.cells.size()==9,"thanh nút phải theo bộ mới")
	check_gains()
	await check_press()
	await check_refusal()
	await check_cooldown()
	await check_swing()
	await check_quiet()
	await check_stick()
	check_judge()
	scene.free()
	for name in DirAccess.get_files_at(base):
		DirAccess.remove_absolute(base+"/"+name)
	DirAccess.remove_absolute(base)
	print("FAIL hud effects %d"%failures if failures else "PASS hud effects: press, second finger, refusal, cooldown, cast wave, idle, joystick, mana")
	quit(int(failures>0))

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
	send(place,true,2)
	send(bar.cells[7][0],true,3)
	await wait(0.25)
	check(bar.slots[0].body.scale.x<0.9 and parameter(bar.slots[0],"glow")==1.0 and bar.slots[0].light.visible,"giữ nút mà không lún hoặc không sáng")
	check(bar.slots[7].body.scale.x<0.9 and bar.slots[1].body.scale.x==1,"ngón thứ hai: sai nút lún")
	check(bar.slots[0].position==place and bar.at(place)==0,"vùng chạm bị dời theo hiệu ứng")
	send(place,false,2)
	check(bar.slots[7].held and not bar.slots[0].held,"nhả ngón này làm nhả nút của ngón kia")
	send(Vector2(640,300),false,3)
	await wait(0.5)
	check(bar.slots[0].body.scale==Vector2.ONE and bar.slots[7].body.scale==Vector2.ONE and not bar.slots[0].light.visible,"nhả ra mà nút chưa về như cũ")
	send(place,true,2)
	send(place,false,2,true)
	check(not bar.slots[0].held,"hủy chạm mà nút còn lún")
	scene.view.dialogue.show()
	send(place,true,2)
	check(not bar.slots[0].held,"hộp thoại đang mở mà nút vẫn lún")
	send(place,false,2)
	scene.view.dialogue.hide()
	await wait(0.5)

func check_refusal():
	for row in [[1,false,"dùng được"],[2,true,"đang hồi"],[3,true,"thiếu nội lực"],[4,true,"sai vũ khí"]]:
		send(bar.cells[row[0]][0],true)
		var shaken := 0.0
		for i in 8:
			await process_frame
			shaken = maxf(shaken,absf(bar.slots[row[0]].body.position.x))
		check((bar.slots[row[0]].value("refuse")>0)==row[1] and (shaken>0.2)==row[1],"nút %s: báo từ chối sai"%row[2])
		check((bar.slots[row[0]].value("glow")>0)!=row[1],"nút %s: sáng sai"%row[2])
		send(bar.cells[row[0]][0],false)
	check(bar.slots[3].look.dim and not bar.slots[1].look.dim,"thiếu nội lực mà hình không mờ")
	await wait(0.6)

func check_cooldown():
	var slot = bar.slots[2]
	check(is_equal_approx(parameter(slot,"left"),0.5) and slot.seconds==5,"đang hồi mà không quét hoặc sai số giây")
	scene.data.bar[2].timer.left = 0.4
	scene.paint()
	check(slot.seconds==1 and slot.value("flash")==0,"còn 0,4 giây phải hiện 1 và chưa lóe")
	scene.data.bar[2].timer.left = 0.0
	scene.paint()
	check(slot.seconds==0 and slot.value("left")==0 and slot.value("flash")==1,"hồi xong phải lóe và hết số")
	await wait(0.6)
	check(not slot.light.visible,"lóe xong lớp sáng còn hiện")
	scene.data.bar[2].timer.left = 10.0
	scene.paint()
	check(slot.value("wave")<0.1 and slot.light.visible,"ra chiêu mà không có vòng lan")
	scene.data.bar[2] = timed(7.0,10.0,{"id":9})
	slot.set_light(1.0,"wave")
	slot.moves.erase("wave")
	scene.paint()
	check(slot.value("wave")==1 and slot.value("flash")==0,"đổi sang chiêu khác đang hồi mà tưởng vừa ra chiêu")
	scene.data.bar[2] = timed(0.0,10.0,{"id":10})
	scene.paint()
	check(slot.value("flash")==0 and slot.value("left")==0,"đổi sang chiêu đã sẵn sàng mà tưởng vừa hồi xong")
	scene.data.bar[2].timer = {"duration":1.0,"left":0.9}
	scene.paint()
	check(slot.seconds==0,"hồi chiêu ngắn thì không hiện số")
	scene.data.bar[2] = timed()
	scene.paint()
	await wait(0.6)

# Chiêu không hồi: vòng lan ở đúng ô mỗi lần server báo mình ra chiêu, không cần ngón tay bấm (KiemTheMobile#432).
func check_swing():
	scene.link.driver.role_id = 300
	for i in 3:
		scene.data.bar[i].id = 11+i
	scene.data.bar[2].timer = {"duration":10.0,"left":0.0}
	scene.paint()
	await wait(0.6)
	hear(-5,11)
	check(bar.slots[0].value("wave")==1,"người khác ra chiêu mà ô của mình lan")
	hear(300,11)
	check(bar.slots[0].value("wave")<0.1 and bar.slots[0].light.visible,"tự đánh bằng chiêu ở ô chính mà ô không lan")
	check(bar.slots[0].value("glow")>0.6 and bar.slots[0].body.scale.x<0.97 and not bar.slots[0].held,"ô chính phải nháy sáng và nhún theo nhát đánh")
	check(bar.slots[1].value("wave")==1,"ô không ra chiêu mà cũng lan")
	hear(300,13)
	check(bar.slots[2].value("wave")==1,"chiêu có hồi phải lan theo đồng hồ, không lan hai lần")
	await wait(0.6)
	check(not bar.slots[0].light.visible and bar.slots[0].body.scale==Vector2.ONE,"lan xong lớp sáng còn hiện hoặc nút chưa về cỡ cũ")
	send(bar.cells[0][0],true)
	await wait(0.2)
	hear(300,11)
	check(bar.slots[0].value("glow")==1 and bar.slots[0].body.scale.x<0.9,"đang giữ nút mà nhát đánh làm nút bật lên")
	send(bar.cells[0][0],false)
	await wait(0.6)
	hear(300,11)
	check(bar.slots[0].value("wave")<0.1,"đòn thứ hai mà ô không lan lại")
	await wait(1.1)

func hear(actor:int,skill:int):
	scene.link.driver.skill_events.append({1:actor,2:0,3:skill})
	scene.paint()

func check_quiet():
	var drawn := [0]
	for slot in bar.slots:
		for part in [slot.body,slot.rim,slot.count]:
			part.draw.connect(func(): drawn[0] += 1)
	for i in 10:
		scene.paint()
		await process_frame
	check(drawn[0]==0,"đứng yên mà vẽ lại %d lần"%drawn[0])
	check(bar.slots.all(func(slot): return not slot.light.visible) and not scene.view.hud.pad.arc.visible or scene.view.hud.pad.held,"đứng yên mà lớp sáng còn hiện")
	scene.data.skill_mode = 8
	scene.paint()
	await process_frame
	check(drawn[0]==3,"bật tự đánh chỉ được vẽ lại một nút, đã vẽ %d"%drawn[0])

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
	var desk = scene.game.world.skills
	desk.desk.session.learned = [{2:5,3:4,6:0},{2:6,3:1,6:0}]
	for row in [[39,true],[40,false]]:
		desk.desk.session.vitals = {"level":1,"values":[100,row[0],100,0],"limits":[100,100,100,1]}
		var slots:Array = desk.judge([{"id":5},{},{"id":6}])
		check(slots[0].short==row[1] and not slots[0].blocked,"nội lực %d: chấm sai"%row[0])
		check(slots[1].is_empty() and slots[2].blocked and not slots[2].short,"ô trống hoặc sai vũ khí: chấm sai")
	check(desk.prices.size()==2,"bảng tiêu hao phải dò một lần cho mỗi chiêu")

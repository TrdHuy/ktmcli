extends SceneTree

const Wire = preload("res://src/infra/network/wire.gd")
const Session = preload("res://src/infra/network/session.gd")

class Transport extends "res://src/infra/network/driver.gd":
	var sent := PackedByteArray()
	func write_frame(packet:PackedByteArray) -> Error:
		sent = packet
		return OK

func _initialize():
	verify.call_deferred()

func press(button:Button):
	var point:Vector2 = button.get_global_rect().get_center()*1.5
	tap(roundi(point.x),roundi(point.y))

func tap(x:int,y:int):
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = Vector2(x,y)/1.5
		event.pressed = down
		root.push_input(event,true)

const Board = preload("res://src/ui/event_board.gd")
const Codec = preload("res://src/infra/network/proto.gd")
const Flow = preload("res://src/flow/session_rules.gd")

func receive(board:Board,code:int,data:Dictionary):
	var packet:String = Transport.BOARDS[code]
	var frame := Codec.encode(packet,data)
	board.accept(code,Codec.decode(packet,frame))

func verify():
	var board := Board.new()
	root.add_child(board)
	board.layout(Vector2(1280,720))
	var path := OS.get_environment("EVENT_ART")
	if path:
		var image := Image.load_from_file(path+"/event_board.webp")
		board.apply_images({"event_board":ImageTexture.create_from_image(image)})
		assert(board.team.icon.region==Rect2(576,244,193,53))
	board.enter_map(304)
	assert(board.active and board.panel.visible and not board.launch.visible)
	board.enter_map(6)
	assert(not board.active and not board.panel.visible)
	receive(board,50063,{1:20,2:1})
	var rows := ["<color=#ff0000>Line</color>","[b]text[/b]","3","4","5","6"]
	receive(board,50061,{1:"Board",2:"TIME|86400",3:rows})
	assert(board.label.get_parsed_text()=="Thời gian: 1 ngày")
	assert(board.lines[0].text.get_parsed_text()=="Line" and board.lines[1].text.get_parsed_text()==rows[1])
	board._process(1)
	assert(board.label.get_parsed_text()=="Thời gian: 23 giờ")
	await process_frame
	await process_frame
	assert(board.info.size.y>board.scroll.size.y)
	if path:
		assert(board.lines[0].icon.texture.region==Rect2(771,244,17,20))
	var first:Control = board.lines[0].row
	receive(board,50061,{1:"Second",2:"TIME|3600",3:["One"]})
	assert(board.label.get_parsed_text()=="Thời gian: 1 giờ")
	assert(board.lines[0].row==first and not board.lines[1].row.visible)
	board._process(1)
	assert(board.label.get_parsed_text()=="Thời gian: 59:59")
	receive(board,50061,{2:"TIME|wrong"})
	assert(board.seconds==-1 and board.label.get_parsed_text().ends_with("59:59"))
	receive(board,50061,{2:"TIME|1"})
	board._process(3)
	assert(board.seconds==0 and board.label.get_parsed_text().ends_with("0:00"))
	receive(board,50061,{2:"<color=yellow>Match</color>"})
	assert(board.label.get_parsed_text()=="Match")
	press(board.collapse)
	assert(not board.collapse.visible and not board.expand.visible and board.folded)
	board._process(0.1)
	assert(is_equal_approx(board.panel.position.x,-245*board.panel.scale.x))
	board._process(0.1)
	assert(board.expand.visible and not board.collapse.visible)
	press(board.expand)
	board._process(0.2)
	assert(board.collapse.visible and board.panel.position.x==0)
	board.fold()
	board._process(0.05)
	receive(board,50063,{1:20,2:0})
	receive(board,50063,{1:20,2:1})
	assert(board.folded and board.expand.visible and not board.collapse.visible)
	press(board.expand)
	board._process(0.2)
	assert(not board.folded and board.collapse.visible and board.panel.position.x==0)
	press(board.team)
	assert(board.events.size()==1)
	var intent:Dictionary = board.events.pop_front()
	var flow := Flow.new()
	flow.phase = "playing"
	assert(flow.decide(intent)=="team" and intent.action=="info")
	var session := Session.new()
	session.driver.free()
	var driver := Transport.new()
	session.driver = driver
	root.add_child(session)
	session.phase = "playing"
	session.perform(intent.op,intent)
	preload("res://tests/social_wire.gd").mask_range(driver.sent,0,driver.sent.size(),Wire.MASK)
	assert(driver.sent.decode_u16(4)==50020 and driver.sent.size()==11)
	session.free()
	receive(board,50062,{1:205})
	var streak := board.streak
	assert(streak.digits.size()==3 and streak.text=="205" and streak.visible)
	if path:
		assert(streak.digits[0].texture.region==Rect2(204,369,93,139))
		assert(streak.digits[1].texture.region==Rect2(0,369,95,140))
	board._process(5.5)
	assert(is_equal_approx(streak.background.modulate.a,0.5) and streak.digits[1].modulate.a==1)
	receive(board,50062,{1:0})
	assert(streak.text=="0" and streak.background.modulate.a==1 and not streak.digits[1].visible)
	board._process(5.8)
	board.accept(50062,{1:-1})
	assert(streak.text=="0" and streak.age==0)
	board._process(6)
	assert(not streak.visible)
	receive(board,50062,{1:2})
	receive(board,50063,{1:20,2:0})
	assert(not board.active and streak.visible)
	board.enter_map(6)
	assert(not streak.visible)
	board.free()
	print("PASS event board 50061, 50062, 50063, 50020, timer, rows, slide, map and streak")
	quit()

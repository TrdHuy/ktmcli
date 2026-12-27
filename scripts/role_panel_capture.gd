extends SceneTree
# Chụp bảng Nhân Vật trong chính client (app/main.tscn) với một nhân vật giả, để so với bản Unity. Dữ liệu đi qua kênh
# khán giả trên loopback nên không cần máy chủ game. Cần màn hình và một nguồn nội dung có gói bản đồ:
#   python3 scripts/serve.py out/http &
#   "$G" --path client --resolution 1920x1200 --script "$PWD/scripts/role_panel_capture.gd" -- \
#       --ktm-origin=http://127.0.0.1:41980/ --out=<thư mục> --name=tablet [--watch] [--big]
# Có --watch thì chụp bảng ở chế độ chỉ xem, không có thì chụp bảng của người chơi. Có --big thì mọi số đều dài nhất.
const Proto = preload("res://src/infra/network/proto.gd")
const ROLE := 200108
# db, vật phẩm, ô, độ bền. Ba món đầu giống nhân vật trong ảnh Unity, bộ dự phòng có thêm vài món.
const GOODS := [[1,3767,3,100],[2,3304,4,100],[3,3141,6,100],[4,3768,103,65],[5,3152,101,100],[6,3399,100,20],[7,3459,110,100]]

# Nhóm danh vọng → số danh vọng đang có. Danh hiệu và thuộc tính lấy mã có trong gói nội dung.
const REPUTES := {1:2,2:2,3:12,4:1,5:3,8:1}
const TITLES := [100,1,113,114,115,101,102,103]
const PROPERTIES := {1:10,81:25,82:40,85:350,88:3,100:20,101:21,106:12,110:5,114:18,156:7,170:15,180:1,185:30}
var listener := TCPServer.new()
var peer := WebSocketPeer.new()
var accepted := false
var client
var ui
var out := ""
var title := ""

func option(key:String) -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--"+key+"="):
			return argument.get_slice("=",1)
	return ""

static func frame(command:int,body:PackedByteArray) -> PackedByteArray:
	var head := PackedByteArray([0,0,0,0,0,0])
	head.encode_u32(0,body.size()+2)
	head.encode_u16(4,command)
	return head+body

static func record(kind:int,body:PackedByteArray) -> PackedByteArray:
	var head := PackedByteArray([kind,0,0,0,0])
	head.encode_u32(1,body.size())
	return head+body

static func varint(value:int) -> PackedByteArray:
	var bytes := PackedByteArray()
	while value>127:
		bytes.append(value&127|128)
		value >>= 7
	bytes.append(value)
	return bytes

# Trường của role_data mà bảng khác cần thêm.
func more_role() -> Dictionary:
	return {}

func stream() -> PackedByteArray:
	var big := "--big" in OS.get_cmdline_user_args()
	var reputes := []
	for camp in REPUTES:
		for i in REPUTES[camp]:
			reputes.append({1:camp*100+i+1,2:1+i%5,3:2147483647 if big else 30*(i+1)})
	var goods := GOODS.map(func(row): return {1:row[0],2:row[1],3:row[2],4:0,7:0,9:1,10:1,11:-1,12:row[3],13:1})
	var role := {1:ROLE,2:"Tst8d72ba10",3:0,4:2,5:12,11:0,12:6,13:7800,14:3400,15:2,16:350,17:350,18:101,19:101,20:500,21:500,
		22:0,23:0,24:0,27:goods,46:0,47:0,50:20,60:0,59:reputes,63:TITLES,64:TITLES[0]}
	var stats := {1:110,2:28,3:0,4:12,5:0,6:200,7:54,8:0,9:4,10:0,11:0,12:0,13:20,14:21,15:22,16:23,17:PROPERTIES}
	if big:
		role.merge({16:2147483647,17:2147483647,18:2147483647,19:2147483647,20:2147483647,21:2147483647,22:2147483647,23:2147483647,46:2147483647,47:2147483647,2:"Tên Dài Nhất Có Thể"},true)
		for i in range(1,13):
			stats[i] = 2147483647
	role.merge(more_role(),true)
	var inner:PackedByteArray = Proto.encode("role_attributes",stats)
	var pair := PackedByteArray([10])+varint(inner.size())+inner+PackedByteArray([16,0])
	return record(0,frame(104,Proto.encode("role_data",role)))+record(0,frame(50001,pair))+record(2,PackedByteArray())

func _initialize():
	run.call_deferred()

func step(count:=1):
	for i in count:
		if not accepted and listener.is_connection_available():
			assert(peer.accept_stream(listener.take_connection())==OK)
			accepted = true
		if accepted:
			peer.poll()
		await process_frame

# Trước khi client mở nội dung: đồng ý tải khi máy chưa có gói, và bỏ bố cục mới khi có --old.
func prepare():
	if client.opened:
		return
	if client.frame.update.phase=="confirm" and ui.client_dialog.visible:
		ui.client_dialog.reply(true)
	if "--old" in OS.get_cmdline_user_args():
		client.infra.services.library.peek().get("visuals",{}).erase("panels")

func until(check:Callable,what:String) -> bool:
	var limit := Time.get_ticks_msec()+90000
	while Time.get_ticks_msec()<limit:
		prepare()
		if check.call():
			return true
		await step()
	push_error("SCRIPT ERROR hết giờ chờ "+what)
	quit(1)
	return false

func shoot(name:String):
	# Hình của bộ Thủy Mặc giải nén ở luồng nền, chụp ngay thì còn trong suốt.
	while ui.hud.kit and (ui.hud.kit.waiting or ui.hud.kit.active):
		await process_frame
	await step(12)
	await RenderingServer.frame_post_draw
	var file := out.path_join("%s-%s.png"%[title,name])
	assert(root.get_texture().get_image().save_png(file)==OK)
	print("SHOT ",file)

# Bấm thật vào giữa một Control đang hiện, qua đúng đường nhận chạm của client.
func click(control:Control):
	var point:Vector2 = control.get_global_transform_with_canvas()*(control.size/2)
	point = root.get_final_transform()*point
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		Input.parse_input_event(event)
		await step(3)

# Vào game bằng nhân vật giả. false khi hết giờ chờ.
func enter() -> bool:
	out = option("out")
	title = option("name")
	var viewing := "--watch" in OS.get_cmdline_user_args()
	assert(listener.listen(0,"127.0.0.1")==OK)
	peer.supported_protocols = PackedStringArray(["ktm-watch"])
	peer.outbound_buffer_size = 1048576
	root.add_child(load("res://app/main.tscn").instantiate())
	client = root.get_child(-1).get_child(0)
	ui = client.ui.state.view
	# Trang web chọn chế độ xem trước khi kiểm tra nội dung. Ở đây đặt tay vì không có trang web.
	client.plan.spectate = true
	client.plan.watch_route = "ws://127.0.0.1:%d/watch/qa"%listener.get_local_port()
	client.flow.rules.watch({"route":client.plan.watch_route,"ticket":null})
	client.game.watch()
	if viewing:
		client.ui.read_only()
	if not await until(func(): return accepted and peer.get_ready_state()==WebSocketPeer.STATE_OPEN,"kênh xem"):
		return false
	assert(peer.put_packet(stream())==OK)
	return await until(func(): return client.phase=="playing" and not ui.cover.visible,"vào bản đồ")

func run():
	if not await enter():
		return
	var profile = ui.profile
	profile.events.append({"op":"profile"})
	if not await until(func(): return profile.panel.visible and not profile.gear.waiting_for_pose and not profile.gear.frames.is_empty(),"hình nhân vật"):
		return
	await step(90)
	await shoot("nhan-vat")
	if profile.get("window"):
		var window = profile.window
		for key in ["details","standing","titles","info"]:
			await click(window.tab_button(key))
			assert(window.page==key,"tab "+key)
			if key=="titles":
				await click(window.press(window.rows[window.TITLES][2]))
			if key!="info":
				var label:String = {"details":"thuoc-tinh","standing":"danh-vong","titles":"danh-hieu"}[key]
				await shoot(label)
				var scroll:ScrollContainer = window.scroller({"details":window.PROPERTIES,"standing":window.REPUTES,"titles":window.TITLES}[key])
				scroll.scroll_vertical = 100000
				await shoot(label+"-cuoi")
		await click(window.press(window.RESERVE))
		assert(profile.gear.reserve.button_pressed)
		await until(func(): return not profile.gear.waiting_for_pose,"bộ dự phòng")
		await step(60)
		await shoot("du-phong")
		await click(window.press(window.RESERVE))
		await click(profile.points)
		assert(profile.allocation.visible)
		await shoot("tiem-nang")
		profile.allocation.ask("close")
		await click(profile.gear.equipment[3])
		await shoot("chi-tiet-mon")
	print("PASS captured role panel")
	quit()

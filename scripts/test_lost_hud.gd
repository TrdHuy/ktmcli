extends SceneTree

# Mất kết nối khi đang chơi: Unity giữ nguyên HUD phía sau hộp "Mất Kết Nối" và trong lúc nối lại.
const Codec = preload("res://src/infra/network/proto.gd")
const VIEW := Vector2(1280,720)

class Offline extends "res://src/infra/network/driver.gd":
	signal answered
	func connect_qa() -> bool:
		await answered
		return false
	func write_frame(_packet:PackedByteArray) -> Error:
		return OK

class Scene extends "parts/client_scene.gd":
	func _init():
		super(Offline.new())
	# Một khung hình: đọc phiên, xếp chỗ rồi vẽ. Khi mất kết nối, cảnh của game chỉ còn vị trí và tên, như game_simulation.gd.
	func paint():
		take_frame()
		ui.screen().layout(VIEW,0.0)
		var playing := frame.phase=="playing"
		var next := Ui.Scene.new()
		next.state = {"hero":Vector2(700,300),"title":"An","town":"Giang Tân Thôn","margin":0.0,"armed":playing,"striking":false,
			"fraction":0.0,"trial":{"actors":0,"window":0},"vitals":frame.hero.vitals,"effects":[],"zoom":1.0,"focus":VIEW/2,
			"stick":{"center":Vector2(150,590),"diameter":180.0,"alpha":0.5,"offset":Vector2.ZERO,"handle":80.0},
			"bar":[{"id":5,"timer":{"duration":0.0,"left":0.0}},{"id":0,"timer":{"duration":0.0,"left":0.0}}] if playing else []}
		next.radar = {"focus":VIEW/2,"rows":[],"allowed":false,"tasks":{},"sources":{}} if playing else {}
		ui.screen().draw(next)

func _initialize():
	verify.call_deferred()

func verify():
	var scene := Scene.new()
	root.add_child(scene)
	var hud = scene.view.hud
	for key in ["Avarta_Class","Background_Level","Joytick","Joytick_Click","Bottom_Icon_NhanVat",
			"Bottom_Icon_KyNang","skill_icons"]:
		hud.textures[key] = PlaceholderTexture2D.new()
	var driver = scene.link.driver
	var role:Dictionary = Codec.decode("role_data",Codec.encode("role_data",
		{1:1,2:"An",5:87,9:300,12:6,16:640,17:800,18:120,19:300,20:50,21:100,44:1000}))
	driver.character = role.duplicate(true)
	scene.enter_phase("playing")
	scene.paint()
	check(scene.view,"đang chơi")
	# Mạng rớt thật: driver bỏ dữ liệu nhân vật, phiên chuyển sang disconnected.
	driver.resume_state = {"ticket":"t","user":11,"server":2,"adult":"0"}
	driver.interrupted()
	assert(driver.vitals().is_empty())
	for i in 3:
		scene.paint()
	assert(scene.frame.phase=="disconnected" and scene.view.offline.visible)
	check(scene.view,"sau khi mất kết nối")
	scene.view.offline.again.pressed.emit()
	scene.flush()
	scene.paint()
	assert(scene.frame.phase=="reconnecting")
	check(scene.view,"đang nối lại")
	# Nối lại không được, về đăng nhập: không giữ số liệu của nhân vật cũ.
	driver.answered.emit()
	scene.enter_phase("guest")
	scene.paint()
	assert(not hud.visible and not hud.meters.connected and hud.meters.level==1)
	scene.enter_phase("disconnected")
	scene.paint()
	assert(not hud.meters.connected,"không lấy lại số liệu của phiên trước")
	scene.free()
	come_back(role,6.0,true)
	come_back(role,600.0,false)
	print("PASS HUD keeps the last role data while disconnected and reconnecting")
	quit()

# Rời app một lúc rồi quay lại thì Android đã cắt kết nối (KiemTheMobile#350). Vắng ngắn: tự nối lại một lần, không hiện bảng.
func come_back(role:Dictionary,away:float,joins:bool):
	var scene := Scene.new()
	root.add_child(scene)
	var driver = scene.link.driver
	var offline = scene.view.offline
	driver.character = role.duplicate(true)
	scene.enter_phase("playing")
	scene.paint()
	offline.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	offline.left_at -= away
	offline.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	driver.resume_state = {"ticket":"t","user":11,"server":2,"adult":"0"}
	driver.interrupted()
	for i in 3:
		scene.paint()
		scene.flush()
		assert(offline.visible!=joins,"vắng %d giây"%away)
	assert(scene.frame.phase==("reconnecting" if joins else "disconnected"),"vắng %d giây"%away)
	if joins:
		driver.answered.emit()
		scene.enter_phase("disconnected")
		for i in 3:
			scene.paint()
			scene.flush()
		assert(offline.visible and scene.frame.phase=="disconnected","nối không được thì hỏi như thường, không thử mãi")
	scene.free()

func check(view,when:String):
	var hud = view.hud
	var radar = view.radar
	var meters = hud.meters
	assert(hud.visible and meters.connected,when+": HUD về mặc định")
	assert(hud.skill_bar.keys.size()==2,when+": mất thanh kỹ năng")
	assert(meters.level==87,when+": cấp %d"%meters.level)
	assert(meters.labels==["640/800","120/300","50/100"],when+": %s"%[meters.labels])
	assert(is_equal_approx(meters.bars[3],0.3),when+": kinh nghiệm")
	assert(radar.visible,when+": mất bản đồ nhỏ")

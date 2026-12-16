extends SceneTree

class Refused extends "res://infra/network/driver/session.gd":
	signal refused
	var deferred := false
	var attempts := 0
	func connect_qa() -> bool:
		attempts += 1
		if deferred:
			await refused
		return false

class Scene extends "res://main.gd":
	func _ready():
		infra.connection.driver.free()
		infra.connection.driver = Refused.new()
		add_child(infra)
		add_child(post)
		post.world.add_child(game)
		add_child(ui)
		flow.phase = "disconnected"
		previous = flow.phase
		infra.connection.phase = "disconnected"
		game.display = preload("res://game/display.gd").load_values("",true)
	func _process(_delta):
		pass
	func frame_step():
		for action in ui.drain():
			handle(action)

func _initialize():
	call_deferred("verify")

func verify():
	var scene := Scene.new()
	root.add_child(scene)
	var driver = scene.infra.connection.driver
	driver.resume_state = {"ticket":"fixture","user":11,"role":9,"server":2,"token":12,"adult":"0"}
	var popup = scene.ui.offline
	scene.ui.show_session(scene.infra.session())
	assert(popup.visible and popup.counting)
	popup._process(52.5)
	for attempt in [1,2]:
		popup.again.pressed.emit()
		popup.again.pressed.emit()
		assert(popup.events.size()==1)
		scene.frame_step()
		assert(driver.attempts==attempt and scene.previous=="disconnected")
		assert(popup.visible and popup.counting and popup.elapsed==0)
		popup._process(3.5)
		scene.frame_step()
		assert(popup.elapsed==3.5 and driver.attempts==attempt)
	driver.deferred = true
	popup.again.pressed.emit()
	scene.frame_step()
	assert(not popup.visible and scene.infra.connection.phase=="reconnecting")
	driver.refused.emit()
	assert(scene.infra.connection.phase=="disconnected" and driver.attempts==3)
	assert(popup.visible and popup.counting and popup.elapsed==0)
	popup.leave.pressed.emit()
	assert(popup.events==[{"op":"exit_game"}])
	popup.display("disconnected")
	popup._process(60)
	assert(popup.events.is_empty())
	popup._process(1)
	assert(popup.events==[{"op":"exit_game"}])
	popup.display("disconnected")
	driver.resume_state.clear()
	popup.again.pressed.emit()
	scene.frame_step()
	assert(scene.infra.connection.phase=="guest" and driver.attempts==3 and not popup.visible)
	scene.free()
	print("PASS reconnect prompt after immediate failure, retry and timeout")
	quit()

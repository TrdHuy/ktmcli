extends SceneTree

# Login, server, roster, creation, entry, region, resume and play phases of
# infra/network/session.gd, driven by a scripted driver with seeded outcomes.
# compare: every phase step reports a C++ difference as a mismatch error.
# native: the phases taken from C++ must equal a GDScript-only session fed
# with the same outcomes.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Session = preload("res://infra/network/session.gd")
const OPS := ["login","login","server","server","back_login","role_back","role_exit","new_role","select","select",
	"create","create","enter","enter","leave","reconnect","reconnect","title","snapshot","snapshot","switch",
	"region","region","region","resources"]

var mode := Core.mode("session")
var checks := 0
var phases := {}

class Directory:
	extends "res://infra/network/driver/directory.gd"
	var rng:RandomNumberGenerator
	func select(_id:int,_forwards:Dictionary,_direct:=false) -> Dictionary:
		return {"port":7000,"host":""} if rng.randi_range(0,3) else {"error":"x"}

class Driver:
	extends "res://infra/network/driver/session.gd"
	var rng := RandomNumberGenerator.new()

	func coin(chance:=2) -> bool:
		return rng.randi_range(0,chance-1)==0

	func roll_gate():
		gate.next_check = 0 if coin(3) else -1
		gate.waiting = coin(4)
		gate.message = "Bị từ chối" if coin(4) else ""
		gate.village_error = "Lỗi thôn" if coin(5) else ""

	func roll_account():
		verified_account = {"uid":"7"} if coin() else {}
		directory.groups = [[1,2]] if coin() else []
		directory.failure = "Lỗi danh sách" if coin(3) else ""
		roster = [{"id":5,"sex":0,"name":"QA","level":1,"faction":0}] if coin() else []
		login_wait = "role_list_sent" if coin(3) else "login"
		roll_gate()

	func login(_user:String,_password:String) -> bool:
		roll_account()
		return coin()

	func open_server(_verified:Dictionary) -> bool:
		roll_account()
		return coin()

	func load_villages() -> bool:
		roll_gate()
		return coin()

	func choose(_index:int) -> bool:
		role_id = 5
		return not coin(4)

	func note_server():
		pass

	func create_role(_data:Dictionary) -> bool:
		roll_gate()
		return coin()

	func enter(_in_game:=false) -> bool:
		roll_gate()
		map_id = rng.randi_range(1,3)
		spawn = Vector2(rng.randi_range(1,9),rng.randi_range(1,9))
		return not coin(3)

	func begin_play() -> bool:
		active = not coin(4)
		return not coin(6)

	func resume_role() -> bool:
		resume_state = {"role":5} if coin() else {}
		route.pending = coin(3)
		var resumed := coin()
		fatal = not resumed and coin(3)
		return resumed

	func check_role_connection() -> bool:
		return not coin(4)

	func send_text(_command:int,_body:String) -> bool:
		return not coin(3)

func session(seed_value:int,core:bool) -> Node:
	var result = Session.new()
	result.driver.free()
	var driver := Driver.new()
	driver.rng.seed = seed_value
	driver.settings = {"forwards":{}}
	var listing := Directory.new()
	listing.rng = driver.rng
	driver.directory = listing
	result.driver = driver
	if not core:
		result.life = null
	root.add_child(result)
	return result

func _initialize():
	run.call_deferred()

func run():
	assert((Core.create("session",&"KtmLifecycle")!=null)==(mode!="script"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 9137
	for walk in 60:
		var seed_value := rng.randi()
		var routed := session(seed_value,true)
		var original := session(seed_value,false) if mode=="native" else null
		for step in 120:
			var op:String = OPS[rng.randi_range(0,OPS.size()-1)]
			var options := [rng.randi_range(0,1)==0,rng.randi_range(0,2)==0,rng.randi_range(0,2)==0,
				rng.randi_range(0,3)==0,rng.randi_range(0,4)==0]
			# Prepare the same driver state the step will observe.
			for target in [routed,original]:
				if target:
					target.driver.active = options[0]
					target.driver.transfer = options[1]
					target.driver.route.pending = options[2]
					target.driver.resume_state = {"role":5} if options[3] else {}
					if options[4]:
						target.driver.gate.waiting = true
			await apply(routed,op,options)
			checks += 1
			if original:
				await apply(original,op,options)
				assert(routed.phase==original.phase,"walk %d step %d %s: %s != %s"%[walk,step,op,routed.phase,original.phase])
			phases[routed.phase] = phases.get(routed.phase,0)+1
		routed.queue_free()
		if original:
			original.queue_free()
		await process_frame
	print("phases ",phases)
	for settled in ["guest","lost","servers","roster","creation","role_error","entering","loading_region","playing",
			"disconnected","resource_error"]:
		assert(phases.has(settled),"walks reach "+settled)
	print("PASS lifecycle ",mode," ",checks)
	quit()

func apply(target:Node,op:String,options:Array):
	match op:
		"snapshot":
			target.snapshot()
		"switch":
			target.take_switch()
		"region":
			await target.finish_region(not options[3],options[1],"Lỗi bản đồ" if options[2] else "")
		"resources":
			if target.phase=="playing":
				target.resources_failed()
		"enter":
			# Shortcut to the entry step from the roster.
			await target.perform("select",{"index":0})
		_:
			await target.perform(op,{"user":"qa","password":"pw","id":1,"index":0,"nickname":"ĐườngMôn","village":1,"sex":0})

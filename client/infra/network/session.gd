extends Node
var driver = preload("res://infra/network/driver/session.gd").new()
var phase := "guest"

func _ready():
	add_child(driver)

func snapshot() -> Dictionary:
	if phase=="playing" and not driver.active:
		phase = "lost"
		print("SESSION_LOST")
	return {"villages":driver.villages.duplicate() if phase=="creation" else [],
		"failure":driver.failure,"enabled":true,"choices":driver.choices() if phase=="roster" else [],"vitals":driver.vitals(),"rewards":driver.drain_notices(),"phase":phase,"role":driver.role_id,"spawn":driver.spawn,"name":driver.role_name}

func perform(op:String,data:Dictionary):
	match op:
		"login":
			phase = "authenticating"
			if await driver.login(data.user,data.password):
				phase = "creation" if driver.roster.is_empty() else "roster"
			else:
				phase = "guest"
		"new_role":
			phase = "loading_villages"
			phase = "creation" if await driver.load_villages() else "lost"
		"select","create":
			phase = "entering"
			if op=="select":
				if not driver.choose(data.get("index",-1)):
					phase = "roster"
					return
			elif not await driver.create_role(data):
				driver.drop()
				phase = "lost"
				return
			phase = "playing" if await driver.enter() else "lost"
			if phase=="playing":
				print("ENTER_OK map=",driver.map_id," spawn=",driver.spawn)
		"leave":
			driver.drop()
			phase = "lost"

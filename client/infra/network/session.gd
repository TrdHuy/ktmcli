extends Node
var driver = preload("res://infra/network/driver/session.gd").new()
var phase := "guest"

func _ready():
	add_child(driver)

func snapshot() -> Dictionary:
	if phase=="playing" and not driver.active:
		phase = "lost"
		print("SESSION_LOST")
	return {"enabled":true,"choices":driver.choices() if phase=="roster" else [],"vitals":driver.vitals(),"rewards":driver.drain_notices(),"phase":phase,"role":driver.role_id,"spawn":driver.spawn,"name":driver.role_name}

func perform(op:String,data:Dictionary):
	match op:
		"login":
			phase = "authenticating"
			phase = "roster" if await driver.login(data.user,data.password) else "guest"
		"select":
			phase = "entering"
			if not driver.choose(data.get("index",-1)):
				phase = "roster"
				return
			phase = "playing" if await driver.enter() else "lost"
			if phase=="playing":
				print("ENTER_OK map=",driver.map_id," spawn=",driver.spawn)
		"leave":
			driver.drop()
			phase = "lost"

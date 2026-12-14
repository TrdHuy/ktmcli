extends Node
const DRIVER := "res://infra/network/driver/session.gd"
var driver
var phase := "guest"

func _ready():
	if ResourceLoader.exists(DRIVER):
		driver = load(DRIVER).new()
		add_child(driver)

func snapshot() -> Dictionary:
	if not driver:
		return {"enabled":false,"phase":"guest"}
	if phase=="playing" and not driver.active:
		phase = "lost"
		print("SESSION_LOST")
	return {"enabled":true,"phase":phase,"role":driver.role_id,"spawn":driver.spawn,"name":driver.role_name}

func perform(op:String,data:Dictionary):
	if not driver:
		return
	match op:
		"login":
			phase = "authenticating"
			phase = "roster" if await driver.login(data.user,data.password) else "guest"
		"select":
			phase = "entering"
			phase = "playing" if await driver.enter() else "lost"
			if phase=="playing":
				print("ENTER_OK map=",driver.map_id," spawn=",driver.spawn)
		"leave":
			driver.drop()
			phase = "lost"

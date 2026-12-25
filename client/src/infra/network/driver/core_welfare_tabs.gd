extends "res://infra/network/driver/welfare_tabs.gd"

const Page = preload("res://infra/network/driver/core_welfare_page.gd")
var bridge := KtmWelfare.new()
var announced := {}

func clear():
	super.clear()
	bridge = KtmWelfare.new()

func mark(step:String):
	if not announced.has(step):
		print("KTM_WELFARE native ",step)
		announced[step] = true

func request(intent:Dictionary,role:int) -> Array:
	if intent.action=="close":
		clear()
		return []
	var code:int = intent.kind
	var packet := []
	if code in CODES:
		if intent.action=="open":
			if bridge.open_tab(code):
				waiting = code
				tabs[code] = Page.new(code)
				packet = [code,str(role)]
				mark("OPEN")
		elif tabs.has(code):
			packet = tabs[code].request(intent,role)
	return packet

func receive(code:int,body:PackedByteArray,level:int,tips:Array,now:int=Time.get_ticks_msec()):
	if dismiss:
		return
	var messages := []
	var waiting_for_reply := waiting==code
	var status:Array = bridge.tab_reply(code)
	super.receive(code,body,level,messages,now)
	waiting = status[0]
	if waiting_for_reply:
		replied = status[1]
	tips.append_array(messages)

func snapshot(now:int=Time.get_ticks_msec(),delta:float=-1.0) -> Dictionary:
	var result := super.snapshot(now,delta)
	if result and not result.get("dismiss",false):
		mark("SNAPSHOT")
	return result

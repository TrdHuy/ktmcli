extends "res://infra/network/driver/welfare_tabs.gd"

const Tabs = preload("res://infra/network/driver/welfare_tabs.gd")
const Page = preload("res://infra/network/driver/core_welfare_page.gd")
var mode := str(ProjectSettings.get_setting("ktmcore/welfare","script"))
var bridge:RefCounted
var reference:Tabs
var announced := {}

func _init():
	if mode in ["native","compare"]:
		if ClassDB.class_exists(&"KtmWelfare") and ClassDB.class_exists(&"KtmActivityCodec"):
			bridge = ClassDB.instantiate(&"KtmWelfare")
			if mode=="compare":
				reference = Tabs.new()
		else:
			push_error("KTM_WELFARE missing extension")

func clear():
	super.clear()
	if bridge:
		bridge = ClassDB.instantiate(&"KtmWelfare")
	if reference:
		reference.clear()

func mark(step:String):
	if not announced.has(step):
		print("KTM_WELFARE ",mode," ",step)
		announced[step] = true

func request(intent:Dictionary,role:int) -> Array:
	if not bridge:
		return super.request(intent,role)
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
	if reference:
		var original := reference.request(intent,role)
		if packet!=original or waiting!=reference.waiting:
			push_error("KTM_WELFARE mismatch request "+str(code))
		return original
	return packet

func receive(code:int,body:PackedByteArray,level:int,tips:Array,now:int=Time.get_ticks_msec()):
	if not bridge:
		super.receive(code,body,level,tips,now)
		return
	if dismiss:
		return
	var messages := []
	if reference:
		reference.replied = replied
	var waiting_for_reply := waiting==code
	var status:Array = bridge.tab_reply(code)
	super.receive(code,body,level,messages,now)
	waiting = status[0]
	if waiting_for_reply:
		replied = status[1]
	if reference:
		var original := []
		reference.receive(code,body,level,original,now)
		if messages!=original or replied!=reference.replied or waiting!=reference.waiting or dismiss!=reference.dismiss:
			push_error("KTM_WELFARE mismatch reply "+str(code))
		messages = original
	tips.append_array(messages)

func snapshot(now:int=Time.get_ticks_msec(),delta:float=-1.0) -> Dictionary:
	if not bridge:
		return super.snapshot(now,delta)
	# Read the reference first. A dismiss clears all tabs in both paths.
	var original := reference.snapshot(now,delta) if reference else {}
	var result := super.snapshot(now,delta)
	if reference:
		if result!=original:
			push_error("KTM_WELFARE mismatch snapshot")
		result = original
	if result and not result.get("dismiss",false):
		mark("SNAPSHOT")
	return result

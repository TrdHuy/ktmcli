extends Node

func _ready():
	await get_tree().process_frame
	var page = JavaScriptBridge.get_interface("window")
	await preload("res://journey_fixture.gd").play(get_tree(),int(page.location.port),int(page.peerPort),bool(page.resume))
	page.peerResult = "pass"

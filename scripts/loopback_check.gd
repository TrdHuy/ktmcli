# Một phiên thử qua TCP với scripts/loopback.py đang chạy; scripts/verify.sh gọi.
extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var link = preload("parts/loopback.gd").new()
	root.add_child(link)
	var connected:bool = await link.exchange()
	link.free()
	if not connected:
		push_error("Loopback exchange failed")
		quit(1)
		return
	print("PASS framing and flow")
	quit()

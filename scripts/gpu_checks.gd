# So từng điểm ảnh của vũ khí phát sáng và hậu kỳ. Cần màn hình, nên chạy tay:
# godot --path client --rendering-method gl_compatibility --script "$PWD/scripts/gpu_checks.gd"
extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	if DisplayServer.get_name()=="headless":
		push_error("Bài này cần màn hình")
		quit(1)
		return
	await preload("res://tests/sprite_glow.gd").gpu(root,preload("res://src/game/stage/equipment_glow.gd"))
	await preload("res://tests/mobile_post.gd").gpu(root,preload("res://src/game/camera/mobile.gd").new())
	print("PASS vũ khí phát sáng và hậu kỳ trên GPU")
	quit()

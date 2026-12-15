extends SceneTree

func _initialize():
	verify.call_deferred()

func verify():
	preload("res://tests/nearby.gd").run(root,preload("res://ui/nearby.gd"),preload("res://game/relations.gd"))
	quit()

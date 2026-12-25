extends SceneTree

func _initialize():
	verify.call_deferred()

func verify():
	preload("res://tests/nearby.gd").run(root,preload("res://src/ui/nearby.gd"),preload("res://src/game/relations.gd"))
	quit()

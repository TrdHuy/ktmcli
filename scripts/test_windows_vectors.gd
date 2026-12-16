extends SceneTree

func _initialize():
	if preload("windows_vectors.gd").check(OS.read_string_from_stdin(16384)):
		print("PASS frozen")
		quit()
	else:
		quit(1)

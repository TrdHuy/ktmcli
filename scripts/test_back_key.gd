extends SceneTree

# The Android back key and back gesture leave the game running, as in the
# Unity client, which does not handle the key.
func _initialize():
	assert(ProjectSettings.get_setting("application/config/quit_on_go_back")==false)
	assert(not quit_on_go_back)
	print("PASS back key keeps the game open")
	quit()

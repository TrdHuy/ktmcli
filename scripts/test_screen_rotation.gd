extends SceneTree

# Lật máy 180 độ thì game lật theo, không bao giờ dựng dọc (KiemTheMobile#428). Bản xuất Android và iOS cùng đọc giá trị này.
func _initialize():
	assert(ProjectSettings.get_setting("display/window/handheld/orientation")==DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	print("PASS screen rotation: both landscape sides")
	quit()

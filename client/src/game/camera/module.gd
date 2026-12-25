# Cửa của camera.
const Camera = preload("contract/camera.gd")

static func make() -> Camera:
	return preload("camera_node.gd").new()

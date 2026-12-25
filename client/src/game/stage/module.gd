# Cửa của stage.
const Stage = preload("contract/stage.gd")
const Trail = preload("contract/trail.gd")

static func make() -> Stage:
	return preload("stage.gd").new()

static func make_trail() -> Trail:
	return preload("sprite_trail.gd").new()

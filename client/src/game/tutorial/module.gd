# Cửa của hướng dẫn người chơi mới.
const Tutorial = preload("contract/tutorial.gd")
const Sight = preload("contract/sight.gd")
const Scenario = preload("contract/scenario.gd")

static func make() -> Tutorial:
	return preload("guide_runner.gd").new()

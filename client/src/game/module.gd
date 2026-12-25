# Cửa của game.
const Game = preload("contract/game.gd")
const Simulation = preload("contract/simulation.gd")
const Controls = preload("contract/controls.gd")
const Loads = preload("contract/loads.gd")
const Surface = preload("contract/surface.gd")
const Wanted = preload("contract/wanted.gd")
const Scene = preload("contract/scene.gd")
const Touch = preload("contract/touch.gd")
const Order = preload("contract/order.gd")
const View = preload("contract/view.gd")
const Load = preload("contract/load.gd")
const Snapshot = preload("contract/snapshot.gd")

static func make() -> Game:
	return preload("game_node.gd").new()

# Cửa của một map: terrain.gd giữ ô đi được, map_layers.gd chọn ô nền, coordinates.gd tính chỗ đứng.
extends "contract/ground.gd"

const Coordinates = preload("coordinates.gd")
var grid := preload("terrain.gd").new()

func _init():
	add_child(grid)

func configure(data:Dictionary,definition:Dictionary) -> void:
	grid.configure(data,definition)

func walkable(point:Vector2) -> bool:
	return grid.walkable(point)

func journey(origin:Vector2,target:Vector2,actor:Vector2) -> Dictionary:
	return grid.journey(origin,target,actor)

func joystick_route(origin:Vector2,target:Vector2) -> Dictionary:
	return grid.joystick_route(origin,target)

func approach(hero:Vector2,target:Vector2) -> Vector2:
	return Coordinates.approach(hero,target)

func cells() -> Array:
	return grid.cells()

func zones() -> PackedByteArray:
	return grid.zones

func side() -> int:
	return grid.side

func plan(origin:Vector2,area:Rect2,hero:Vector2,dt:float) -> Array:
	return grid.plan(origin,area,hero,dt)

func margin_tiles(viewport:Rect2,radar:Rect2) -> Array:
	return grid.margin_tiles(viewport,radar)

func slots() -> Array:
	return grid.layers.slots

func entrance(definition:Dictionary,spawn:Vector2,view:Vector2,distance:float) -> Dictionary:
	return grid.layers.entrance(definition,spawn,view,distance)

func reset_window() -> void:
	grid.layers.reset()

func render(sheets:Dictionary) -> void:
	grid.render(sheets)

func tiles() -> Dictionary:
	return grid.tiles

func positions() -> Dictionary:
	return grid.positions

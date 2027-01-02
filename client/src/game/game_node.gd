# Dựng các phần của game và nối chúng. Không có luật chơi ở đây.
extends "contract/game.gd"

var field := preload("field.gd").new()
var camera := preload("camera/module.gd").make()
var desk := preload("desk.gd").new()
var world := preload("game_simulation.gd").new()
var input := preload("game_controls.gd").new()
var tickets := preload("game_loads.gd").new()

func _init():
	desk.field = field
	var pick := preload("monster_pick.gd").new()
	var travel := preload("travel_desk.gd").new(desk)
	var skills := preload("skill_desk.gd").new(desk,pick)
	var targets := preload("target_desk.gd").new(desk,pick)
	var bag := preload("bag_desk.gd").new(desk)
	var events := preload("event_desk.gd").new(desk)
	world.desk = desk
	world.field = field
	world.camera = camera
	world.travel = travel
	world.skills = skills
	world.targets = targets
	world.bag = bag
	world.forge = preload("forge_desk.gd").new(desk)
	world.hero = preload("hero_desk.gd").new(desk)
	world.events = events
	world.dojo = preload("dojo_desk.gd").new(desk,travel)
	world.guide = preload("guide_desk.gd").new(desk)
	world.scenery = preload("scenery.gd").new(desk)
	input.desk = desk
	input.gestures = preload("touch_desk.gd").new(desk,skills,targets)
	world.input = input
	tickets.desk = desk
	tickets.field = field
	tickets.travel = travel
	tickets.skills = skills
	tickets.bag = bag
	tickets.events = events
	tickets.scenery = world.scenery
	place()

# Nơi duy nhất gắn cảnh vào cây.
func place():
	add_child(camera)
	camera.world().add_child(field)

func simulation() -> Simulation:
	return world

func controls() -> Controls:
	return input

func loads() -> Loads:
	return tickets

func watch():
	world.spectator = true
	world.hold(true)

func trace_portals():
	field.trip.trace()

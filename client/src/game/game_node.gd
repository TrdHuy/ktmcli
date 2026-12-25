# Dựng các phần của game và nối chúng. Không có luật chơi ở đây.
extends "contract/game.gd"

var field := preload("field.gd").new()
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
	world.travel = travel
	world.skills = skills
	world.targets = targets
	world.bag = bag
	world.forge = preload("forge_desk.gd").new(desk)
	world.hero = preload("hero_desk.gd").new(desk)
	world.events = events
	input.desk = desk
	input.gestures = preload("touch_desk.gd").new(desk,skills,targets)
	tickets.desk = desk
	tickets.field = field
	tickets.travel = travel
	tickets.skills = skills
	tickets.bag = bag
	tickets.events = events
	place()

# Nơi duy nhất gắn cảnh vào cây. Khi camera/module.gd có make() thì cảnh gắn dưới Camera.world().
func place():
	add_child(field)

func simulation() -> Simulation:
	return world

func controls() -> Controls:
	return input

func loads() -> Loads:
	return tickets

func watch():
	desk.watching = true
	field.spectating = true

func trace(query:String,portals:bool):
	field.quest_trace.configure(query)
	field.trip.diagnostics = portals

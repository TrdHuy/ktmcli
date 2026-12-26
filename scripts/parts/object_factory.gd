extends RefCounted

# Direct prefabs have their own playback lifetime. They do not rent a slot,
# register with the live scene or share a pending load with another instance.
const Display = preload("res://src/game/character_display.gd")
const Action = preload("res://src/game/character_action.gd")
const Player = preload("res://src/game/stage/monster_player.gd")
const Portals = preload("res://src/game/stage/portals.gd")
const Magic = preload("res://src/game/magic.gd")
const Audio = preload("res://src/infra/content/clip_player.gd")

class Character extends Display:
	var action := Action.new()

class Monster extends Player:
	var hostile:bool

	func _init(moving:bool):
		hostile = moving

class Teleport extends Player:
	var visual := {}

	func _init():
		Portals.init_visual(visual)

# Bind one effect at a time. Clearing the previous request also invalidates
# late sprite loads. Motion and rendering use the scene's normal clip rules.
class Bullet:
	var playback := Magic.new()

	func bind(row:Dictionary,points:Dictionary,rate:float,hidden:bool):
		playback.clear()
		playback.spawn(row,points,rate,hidden)

class ExplodeEffect:
	var playback := Magic.new()

	func bind(row:Dictionary,points:Dictionary,rate:float,hidden:bool):
		playback.clear()
		playback.burst(row,points,rate,hidden)

static func make_leader() -> Character:
	return Character.new(true)

static func make_other_role() -> Character:
	return Character.new(false)

static func make_monster() -> Monster:
	return Monster.new(true)

static func make_npc() -> Monster:
	return Monster.new(false)

static func make_teleport() -> Teleport:
	return Teleport.new()

static func make_bullet() -> Bullet:
	return Bullet.new()

static func make_explode_effect() -> ExplodeEffect:
	return ExplodeEffect.new()

# As with any standalone Godot audio node, the caller owns the node.
static func make_standalone_audio_player() -> Audio:
	return Audio.new()

extends SceneTree

# The NPC shortcut from ktmcore gameplay/interactions against the GDScript
# shortcut: nearest label, taps on stale labels, talk range, walking up and
# resuming, joystick take-over, guards, and the scene effects of each click.
const NpcShortcut = preload("res://src/game/npc_shortcut.gd")
const NpcShortcutOld = preload("../out/baseline/game/npc_shortcut.gd")
const RUNS := 120
const STEPS := 220

var mode := "native"
var checks := 0
var failures := 0

class Flags:
	var steer := true
	var action := true
	func steer_allowed() -> bool: return steer
	func action_allowed() -> bool: return action

class Crowd:
	var units := []
	var generation := 0
	var log := []
	func watch(id:int,hero:Vector2,now:int): log.append(["watch",id,hero,now])

# Bản mới hỏi cảnh qua hàm, bản cũ đọc thẳng crowd.
class Stage:
	var crowd:Crowd
	func rows() -> Array: return crowd.units
	func generation() -> int: return crowd.generation
	func watch(id:int,hero:Vector2,now:int): crowd.watch(id,hero,now)

class Terrain:
	const SIDE := 64
	var mask := PackedByteArray()
	var blocked := {}:
		set(cells):
			blocked = cells
			mask.resize(SIDE*SIDE)
			mask.fill(1)
			# A blocked cell covers two by two map cells.
			for cell in cells:
				for i in 4:
					mask[(cell.x*2+i%2)*SIDE+cell.y*2+i/2] = 0
	func cells() -> Array: return [mask,SIDE,Vector2i(SIDE,SIDE)]
	func ground() -> Array: return cells()
	func walkable(point:Vector2) -> bool:
		return KtmNavigation.new().walkable(ground(),point)

# The scene a shortcut step reads and acts on.
class Game:
	var sprites := {"crowd":Crowd.new()}
	var stage := Stage.new()
	func _init(): stage.crowd = sprites.crowd
	var display_queue := {"npcs":{"ids":[]}}
	var hero := Vector2.ZERO
	var pad := {"intent":Vector2.ZERO}
	var online := true
	var frozen := false
	var alive := true
	var flying := false
	var striking := false
	var ready := true
	var conditions := Flags.new()
	var terrain := Terrain.new()
	var motion := {"path":[]}
	var ground := self
	var sprite_index := self
	var log := []
	var reachable := true
	func is_flying() -> bool: return flying
	func ready_to_move(_now:int) -> bool: return ready
	func interrupt_activity(): log.append("interrupt")
	func mark_target(now:int): log.append(["mark",now])
	func select_npc(id:int): log.append(["select",id])
	func walk_to(goal:Vector2) -> Dictionary:
		log.append(["walk",goal])
		if not reachable:
			return {"warning":"blocked"}
		motion.path = [(hero+goal)/2,goal]
		return {"path":motion.path.duplicate()}

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("shortcut %s: %s != %s"%[label,actual,expected])

# Apply the same scene change to both games.
func both(games:Array,change:Callable):
	for game in games:
		change.call(game)

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 9406
	seed(9406)
	for run in RUNS:
		var tested := NpcShortcut.new()
		var plain := NpcShortcutOld.new()
		var games := [Game.new(),Game.new()]
		var blocked := {}
		for i in 25:
			blocked[Vector2i(rng.randi_range(0,8),rng.randi_range(0,8))] = true
		both(games,func(game): game.terrain.blocked = blocked)
		var now := 0
		for step in STEPS:
			now += rng.randi_range(0,700)
			if rng.randi_range(0,5)==0:
				var units := []
				# Scene ids are unique.
				var ids := range(1,10)
				ids.shuffle()
				for i in rng.randi_range(0,6):
					var row := [ids[i],rng.randi_range(1,3),"NPC %d"%i,rng.randi_range(0,300),rng.randi_range(0,300),0,
						rng.randi_range(0,6)==0]
					if rng.randi_range(0,8)==0:
						row.append(1)
					units.append(row)
				var order := [] if rng.randi_range(0,2) else units.map(func(row): return row[0]).slice(0,3)
				var generation := rng.randi_range(0,2)
				both(games,func(game):
					game.sprites.crowd.units = units.duplicate(true)
					game.sprites.crowd.generation = generation
					game.display_queue.npcs.ids = order)
			var hero := Vector2(rng.randi_range(0,300),rng.randi_range(0,300))
			if tested.approaching and rng.randi_range(0,2):
				hero = tested.destination+Vector2(rng.randf_range(-1.2,1.2),0)
			var path := []
			if rng.randi_range(0,3)==0 and games[0].motion.path:
				path = games[0].motion.path.duplicate()
			elif rng.randi_range(0,6)==0:
				path = [Vector2(rng.randi_range(-9,9),0)]
			var flags := [rng.randi_range(0,12)!=0,rng.randi_range(0,12)!=0,rng.randi_range(0,15)==0,rng.randi_range(0,12)!=0,
				rng.randi_range(0,15)==0,rng.randi_range(0,12)!=0,rng.randi_range(0,10)!=0,rng.randi_range(0,10)!=0,
				Vector2.ZERO if rng.randi_range(0,6) else Vector2(1,0),rng.randi_range(0,8)!=0]
			both(games,func(game):
				game.hero = hero
				game.motion.path = path.duplicate()
				game.online = flags[0]
				game.alive = flags[1]
				game.flying = flags[2]
				game.ready = flags[3]
				game.striking = flags[4]
				game.conditions.steer = flags[5]
				game.conditions.action = flags[6]
				game.frozen = not flags[7]
				game.pad.intent = flags[8]
				game.reachable = flags[9])
			var clicked := 0
			match rng.randi_range(0,3):
				0:
					clicked = tested.target.get("id",0)
				1:
					clicked = rng.randi_range(0,9)
			var playing := rng.randi_range(0,15)!=0
			var selling := rng.randi_range(0,15)==0
			expect(tested.step(games[0],now,clicked,playing,selling),plain.script_step(games[1],now,clicked,playing,selling),"step")
			expect(tested.state(),plain.state(),"state")
			expect(games[0].log,games[1].log,"effects")
			expect(games[0].sprites.crowd.log,games[1].sprites.crowd.log,"watch")
			expect(games[0].motion.path,games[1].motion.path,"path")
			var order = games[0].display_queue.npcs.ids
			expect(NpcShortcut.nearest(games[0].sprites.crowd.units,hero,order if order else null),
				NpcShortcutOld.script_nearest(games[0].sprites.crowd.units,hero,order if order else null),"nearest")
	if failures:
		print("FAIL npc_shortcut %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS npc_shortcut %s %d checks"%[mode,checks])
	quit()

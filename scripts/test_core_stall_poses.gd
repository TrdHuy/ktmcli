extends SceneTree

# Stall poses from ktmcore gameplay/commerce StallPoses against the GDScript
# record: new, renamed and closed stalls, players who left or died, and the
# stops applied to each player's posture and motion.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Poses = preload("res://game/stall_poses.gd")
const RUNS := 3000

class Mover:
	var held := true
	var packet := {"x":1}
	var cancels := 0
	func cancel():
		cancels += 1

class Posture:
	var seated := false
	var cancels := 0
	func cancel():
		cancels += 1
		seated = false

var mode := Core.mode("gameplay")
var checks := 0
var failures := 0

func pick(rng:RandomNumberGenerator,values:Array):
	return values[rng.randi_range(0,values.size()-1)]

func players(rng:RandomNumberGenerator,seed:int) -> Dictionary:
	rng.seed = seed
	var result := {}
	for id in range(1,7):
		if rng.randi_range(0,4):
			var unit := {"hp":pick(rng,[0,5,5,5]),"posture":Posture.new(),"motion":Mover.new()}
			unit.posture.seated = rng.randi_range(0,1)==0
			result[id] = unit
	return result

func record(units:Dictionary) -> Dictionary:
	var result := {}
	for id in units:
		var unit:Dictionary = units[id]
		result[id] = [unit.motion.held,unit.motion.cancels,unit.motion.packet,unit.posture.cancels,unit.posture.seated]
	return result

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 2507
	var stopped := 0
	for run in RUNS:
		var vendors := {}
		for id in range(1,7):
			if rng.randi_range(0,2)==0:
				vendors[id] = pick(rng,["Bán đồ","Shop"])
		var nearby := {}
		for id in range(1,7):
			if rng.randi_range(0,4):
				var row := {1:id}
				if rng.randi_range(0,2):
					row[33] = pick(rng,["Bán đồ","Shop",""])
				nearby[id] = row
		var seed := rng.randi()
		var tested := players(rng,seed)
		var plain := players(rng,seed)
		var copy := vendors.duplicate()
		Poses.update(vendors,nearby,tested)
		Poses.script_update(copy,nearby,plain)
		checks += 1
		var after := record(tested)
		if vendors!=copy or after!=record(plain):
			failures += 1
			if failures<=5:
				push_error("stall_poses %s %s %s"%[nearby,[vendors,after],[copy,record(plain)]])
		for id in after:
			if not after[id][0]:
				stopped += 1
	if stopped<RUNS:
		push_error("stall_poses stopped only %d"%stopped)
		failures += 1
	if failures:
		print("FAIL stall_poses %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS stall_poses %s %d checks %d stops"%[mode,checks,stopped])
	quit()

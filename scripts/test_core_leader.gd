extends SceneTree

# The leader's pixel sample and grid cell from ktmcore gameplay/buffs Leader
# against the GDScript record: fractions, negatives, cell edges, repeats
# and resets.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Leader = preload("res://game/leader.gd")
const STEPS := 20000

var mode := Core.mode("gameplay")
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("leader %s: %s != %s"%[label,actual,expected])

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 1066
	var tested := Leader.new()
	var plain := Leader.new()
	plain.mirror = null
	var point := Vector2.ZERO
	var changes := 0
	for step in STEPS:
		match rng.randi_range(0,9):
			0:
				tested.reset()
				plain.reset()
				continue
			1:
				point = Vector2(rng.randi_range(-3,3)*20+rng.randf_range(-0.99,0.99),rng.randi_range(-3,3)*20+rng.randf_range(-0.99,0.99))
			2:
				pass
			_:
				point += Vector2(rng.randf_range(-15,15),rng.randf_range(-15,15))
		var changed:bool = tested.observe(point)
		expect([changed,tested.grid,tested.sample],[plain.observe(point),plain.grid,plain.sample],"observe %s"%point)
		if changed:
			changes += 1
	if changes<STEPS/10:
		push_error("leader changed cells only %d times"%changes)
		failures += 1
	if failures:
		print("FAIL leader %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS leader %s %d checks %d cell changes"%[mode,checks,changes])
	quit()

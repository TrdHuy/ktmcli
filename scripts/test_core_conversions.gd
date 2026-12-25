extends SceneTree

# Conversions from ktmcore gameplay/conversions against the GDScript record:
# directions, grid and map scales, DateTime ticks, durations and the signed
# and decimal labels. scripts/compare_reference.py also checks them against C#.
const Convert = preload("res://src/game/conversions.gd")
const ConvertOld = preload("../out/baseline/game/conversions.gd")
const RUNS := 3000

var mode := "native"
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("conversions %s: %s != %s"%[label,actual,expected])

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 621355968
	for value in range(-3,18):
		expect(Convert.to_octant(value),ConvertOld.script_to_octant(value),"octant %d"%value)
		expect(Convert.to_sector(value),ConvertOld.script_to_sector(value),"sector %d"%value)
	expect(Convert.decimal_label(null),ConvertOld.script_decimal_label(null),"decimal null")
	for run in RUNS:
		var point := Vector2(rng.randf_range(-5000,5000),rng.randf_range(-5000,5000))
		var cell := Vector2(rng.randi_range(1,40),rng.randi_range(1,40))
		var world := Vector2(rng.randi_range(100,20000),rng.randi_range(100,20000))
		var image := Vector2(rng.randi_range(64,2048),rng.randi_range(64,2048))
		expect(Convert.grid(point,cell),ConvertOld.script_grid(point,cell),"grid")
		expect(Convert.from_grid(point,cell),ConvertOld.script_from_grid(point,cell),"from_grid")
		expect(Convert.map_position(point,world,image),ConvertOld.script_map_position(point,world,image),"map")
		expect(Convert.world_position(point,world,image),ConvertOld.script_world_position(point,world,image),"world")
		var ticks := ConvertOld.EPOCH+rng.randi_range(-1000000,2000000000)*10000000+rng.randi_range(0,9999999)
		var offset := rng.randi_range(-720,840)
		expect(Convert.unix_seconds(ticks,offset),ConvertOld.script_unix_seconds(ticks,offset),"unix")
		var seconds:int = [rng.randi_range(0,59),rng.randi_range(0,4000),rng.randi_range(0,400000),rng.randi_range(-100,100)][run%4]
		for long_names in [true,false]:
			for with_days in [true,false]:
				expect(Convert.duration(seconds,long_names,with_days),ConvertOld.script_duration(seconds,long_names,with_days),
					"duration %d"%seconds)
		expect(Convert.days(seconds),ConvertOld.script_days(seconds),"days")
		var number = [rng.randi_range(-100000,100000),snappedf(rng.randf_range(-1000,1000),0.01),
			float(rng.randi_range(-50,50)),rng.randf_range(-0.01,0.01)][run%4]
		expect(Convert.signed(number),ConvertOld.script_signed(number),"signed %s"%number)
		expect(Convert.decimal_label(number),ConvertOld.script_decimal_label(number),"decimal %s"%number)
	if failures:
		print("FAIL conversions %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS conversions %s %d checks"%[mode,checks])
	quit()

extends SceneTree
const Loader = preload("res://src/infra/content/asset_loader.gd")

# The main pack must load on its own and carry no map. Every map, map 6
# included, comes from its own pack under regions/.
func _initialize():
	call_deferred("run")

func run():
	var base := ProjectSettings.globalize_path("res://../out/http/v2")
	var zip := ZIPReader.new()
	assert(zip.open(base+"/world.zip")==OK)
	for entry in zip.get_files():
		assert(entry not in ["land.bin","zones.bin","town.json","town.webp","town.png"],entry)
		assert(not entry.trim_prefix("t").trim_suffix(".webp").is_valid_int(),entry)
	zip.close()
	var loader := Loader.new()
	var data:Dictionary = await loader.load_set(base+"/world.zip",base+"/actors.zip",{"percent":0})
	assert(data.get("tables",{}).get("maps",{}).has("6"))
	assert(data.textures.login_scene is Texture2D)
	var game = preload("res://src/game/field.gd").new()
	root.add_child(game)
	game.open(data)
	assert(game.map_id==0 and game.region().is_empty() and game.terrain.grid.mask.is_empty())
	assert(game.advance(0.1,{"actors":0},0.0).is_empty() and game.state.town=="")
	game.free()
	var services = preload("res://src/infra/services.gd").new()
	assert(services.loaded_map==0 and services.world_tiles(0,[1],"guest").is_empty())
	services.free()
	print("PASS main pack loads without a map and nothing is drawn before the first region")
	quit()

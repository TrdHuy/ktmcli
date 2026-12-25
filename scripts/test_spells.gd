extends SceneTree

func _initialize():
	call_deferred("verify")

func verify():
	var loader = load("res://src/infra/content/asset_loader.gd").new()
	var updater = load("res://src/infra/content/updater.gd")
	var root_dir := ProjectSettings.globalize_path("res://../out/regions/")
	var index = JSON.parse_string(FileAccess.get_file_as_string(root_dir+"spells.json"))
	if not index is Dictionary or not index:
		quit(1)
		return
	var seen := {}
	var total := 0
	var failed := 0
	var missing := 0
	for row in index.values():
		for phase in ["Fly","FadeOut","Explode"]:
			for direction in row.get(phase,[]).size():
				total += 1
				var item:Dictionary = updater.spell_item(row,phase,direction)
				if not item:
					if row[phase][direction]==null:
						missing += 1
					else:
						failed += 1
					continue
				if seen.has(item.sha256):
					continue
				seen[item.sha256] = true
				var data:Dictionary = loader.unit_clip(root_dir+item.sha256+".zip")
				if data.is_empty():
					failed += 1
					push_error("Unreadable clip "+item.sha256)
				if seen.size()%64==0:
					await process_frame
	print("Checked %d actions, %d slots, %d packages, %d unavailable, %d failures"%[index.size(),total,seen.size(),missing,failed])
	quit(0 if seen and failed==0 else 1)

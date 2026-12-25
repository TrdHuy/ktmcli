extends SceneTree

func _initialize():
	call_deferred("verify")

func verify():
	var loader = load("res://src/infra/content/asset_loader.gd").new()
	var root_dir := ProjectSettings.globalize_path("res://../out/regions/")
	var seen := {}
	var total := 0
	var failed := 0
	for file in DirAccess.get_files_at(root_dir):
		if not file.begins_with("layers-") or not file.ends_with(".json"):
			continue
		var index = JSON.parse_string(FileAccess.get_file_as_string(root_dir+file))
		if not index is Dictionary or not index:
			push_error("Invalid layer index "+file)
			quit(1)
			return
		for group in index.values():
			for item in group.values():
				total += 1
				if not item is Dictionary or not item.get("sha256") is String:
					failed += 1
					continue
				if seen.has(item.sha256):
					continue
				seen[item.sha256] = true
				var data:Dictionary = loader.component(root_dir+item.sha256+".zip")
				if data.is_empty():
					failed += 1
					push_error("Failed to load %s in %s"%[item.sha256,file])
				if seen.size()%64==0:
					await process_frame
	print("Checked %d bundles, %d unique packages, %d failures"%[total,seen.size(),failed])
	quit(0 if total>0 and failed==0 else 1)

extends SceneTree

const Loader = preload("res://src/infra/content/asset_loader.gd")

func _initialize():
	verify()
	quit()

func verify():
	var pixels := PackedByteArray([14,27,33,255,62,94,25,128])
	var source := Image.create_from_data(2,1,false,Image.FORMAT_RGBA8,pixels)
	var path := "user://formats-%d.zip"%OS.get_process_id()
	var pack := ZIPPacker.new()
	assert(pack.open(path)==OK)
	for suffix in ["png","webp"]:
		assert(pack.start_file("sample_"+suffix+"."+suffix)==OK)
		assert(pack.write_file(source.save_png_to_buffer() if suffix=="png" else source.save_webp_to_buffer(false))==OK)
		assert(pack.close_file()==OK)
	assert(pack.close()==OK)
	var reader := ZIPReader.new()
	assert(reader.open(path)==OK)
	var loader := Loader.new()
	for suffix in ["png","webp"]:
		var texture = loader.texture(reader,"sample_"+suffix)
		assert(texture!=null and texture.get_size()==Vector2(2,1))
	reader.close()
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(path))==OK)
	print("PASS legacy PNG and lossless WebP")

extends SceneTree
# PNG -> ASTC 4x4 (header u16 rộng, u16 cao). -- <thư mục>...
func _init():
	for root in OS.get_cmdline_user_args():
		for f in DirAccess.get_files_at(root):
			if not f.ends_with(".png"):
				continue
			var i := Image.load_from_file(root+"/"+f)
			i.fix_alpha_edges()
			var h := PackedByteArray([0,0,0,0])
			h.encode_u16(0,i.get_width())
			h.encode_u16(2,i.get_height())
			if i.compress(Image.COMPRESS_ASTC,Image.COMPRESS_SOURCE_GENERIC,Image.ASTC_FORMAT_4x4)!=OK or i.get_format()!=Image.FORMAT_ASTC_4x4:
				printerr("hỏng ",f)
				quit(1)
			FileAccess.open(root+"/"+f.get_basename()+".astc",FileAccess.WRITE).store_buffer(h+i.get_data())
	quit()

extends RefCounted

const Catalog = preload("res://infra/content/catalog.gd")
const Store = preload("res://infra/content/cache_store.gd")
const BACK := "role_intro_first.png"
const LOGO := "role_intro_logo.png"

# Only inspect an installed pack. The catalog and updater retain sole ownership
# of network access and the user's update decision.
static func cached(version:int) -> Dictionary:
	var store := Store.new()
	var doc = store.previous()
	if not Catalog.valid(doc,version) or not doc.packs.has("intro"):
		return {}
	var item:Dictionary = doc.packs.intro
	return read_pack(store.path(item),item)

static func read_pack(path:String,item:Dictionary) -> Dictionary:
	if not Store.new().verified(path,item):
		return {}
	var archive := ZIPReader.new()
	if archive.open(path)!=OK:
		return {}
	var images := {}
	for key in [BACK,LOGO]:
		if not archive.file_exists(key):
			break
		var raw := archive.read_file(key)
		var image := Image.new()
		if raw.is_empty() or image.load_png_from_buffer(raw)!=OK:
			break
		images[key] = ImageTexture.create_from_image(image)
	archive.close()
	return images if images.size()==2 else {}

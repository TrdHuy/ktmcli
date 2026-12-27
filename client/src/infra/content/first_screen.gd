extends RefCounted
const Buffers = preload("browser_buffers.gd")

const Catalog = preload("catalog.gd")
const Store = preload("cache_store.gd")
const DIALOG := "role_intro_dialog.png"
const SLIDER := ["role_intro_loading_bg.png","role_intro_loading_fill.png","role_intro_loading_thumb.png","role_intro_loading_title.png"]
const BACK := "role_intro_first.png"
const LOGO := "role_intro_logo.png"

# Only inspect an installed pack. The catalog and updater retain sole ownership
# of network access and the user's update decision.
var initial_pack := {}
var retained := {}

# back: nền thay cho nền trong gói, có thì khỏi giải nén nền cũ.
func cached(store:Store,version:int,back:Texture2D=null) -> Dictionary:
	initial_pack = {}
	retained = {}
	var doc = store.previous()
	if not Catalog.valid(doc,version) or not doc.packs.has("intro"):
		return {}
	var item:Dictionary = doc.packs.intro
	var images := read_pack(store.path(item),item,false,back)
	if images:
		initial_pack = item.duplicate()
		for key in [DIALOG,LOGO]:
			if images.has(key):
				retained[key] = images[key]
	return images

# A successful update may have activated a different introduction pack.
# Only reuse controls from the exact pack verified at application startup.
func controls(store:Store,pack:Dictionary) -> Dictionary:
	var same:bool = not initial_pack.is_empty() and pack.get("size")==initial_pack.size \
		and initial_pack.sha256.to_lower()==pack.get("sha256","").to_lower()
	var images := retained
	initial_pack = {}
	retained = {}
	if same:
		return images
	return read_pack(store.path(pack),pack,true) if pack else {}

static func read_pack(path:String,item:Dictionary,controls_only:=false,back:Texture2D=null) -> Dictionary:
	if not preload("bundle_index.gd").matches(path,item.sha256,int(item.size)):
		return {}
	var archive := ZIPReader.new()
	if Buffers.open(archive,path)!=OK:
		return {}
	var images := {}
	for key in [DIALOG,LOGO] if controls_only else [BACK,LOGO,DIALOG]+SLIDER:
		if key==BACK and back:
			images[key] = back
			continue
		if not archive.file_exists(key):
			continue
		var raw := Buffers.read(archive,key)
		var image := Image.new()
		if raw.is_empty() or image.load_png_from_buffer(raw)!=OK:
			continue
		if key==DIALOG and image.get_size()!=Vector2i(700,457):
			continue
		images[key] = ImageTexture.create_from_image(image)
	archive.close()
	if controls_only:
		return images
	return images if images.has_all([BACK,LOGO]) else {}

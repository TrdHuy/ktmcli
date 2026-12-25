# Cổng chờ cảnh đủ hình khi vào map: che màn tới khi nhân vật và quái trong khung nhìn đã có ảnh.
# Bản thay thế actors/map_entry.gd, hiện chỉ app/main.gd dùng; đợt 3b xóa bản đó khi main.gd thôi dùng.
extends RefCounted

const INITIAL_MS := 350
var started := -1
var retry_at := 0
var planned := false
var blocker := ""
var directions := []

func begin(now:int):
	planned = false
	blocker = "initial_window"
	directions.clear()
	started = now
	retry_at = now

func cancel():
	started = -1

# A failed optional clip falls back to the bundled animation, just as in movement.
func prepare(wardrobe,skin:Dictionary,male:bool,walking:bool) -> bool:
	while directions:
		var key:String = wardrobe.select(skin,male,directions[0],"Walk" if walking else "Run")
		if not key and wardrobe.pending:
			blocker = "locomotion_preload"
			return false
		directions.pop_front()
	return true

# Custom outfits contain one record per layer. A head or mount can
# arrive before the armor sprite. Bundled poses use one packed atlas.
static func leader_visible(sprites,state:Dictionary) -> bool:
	if state.outfit:
		for part in state.outfit:
			if part.size()>=4 and part[3]==5 and part[1] is Texture2D and sprites.valid_region(part[2],part[1].get_size()):
				return true
		return false
	var model:Dictionary = state.get("paused_model",state)
	var action:String = model.get("action","")
	var clip:Dictionary = sprites.clips.get(action,{})
	var sheet:Texture2D = sprites.textures.get(action)
	if not sheet or clip.get("count",0)<=0 or not model.has_all(["facing","fraction"]):
		return false
	var frame:int = sprites.leader_frame(model,clip)
	var poses:Array = clip.get("poses",[])
	if frame<0 or frame>=poses.size() or not poses[frame]:
		return false
	for region in poses[frame]:
		if not sprites.valid_region(region,sheet.get_size()):
			return false
	return true

# Camera viewport coordinates include 1.0 at the right and bottom edges.
static func in_view(viewport:Rect2,point:Vector2) -> bool:
	return point.x>=viewport.position.x and point.y>=viewport.position.y and point.x<=viewport.end.x and point.y<=viewport.end.y

func visible_frames(now:int,sprites,monsters:Dictionary,pending:Array=[]) -> bool:
	if started<0 or now-started<INITIAL_MS:
		return false
	if not sprites.is_visible_in_tree() or not sprites.state:
		blocker = "renderer"
		return false
	var state:Dictionary = sprites.state
	if state.display[5]==0 and not leader_visible(sprites,state):
		blocker = "leader_sprite"
		return false
	if state.display[7]==0:
		var viewport:Rect2 = state.viewport
		if not viewport.has_area():
			blocker = "camera"
			return false
		# A living monster may still be waiting for its scene insertion slot.
		for row in pending:
			if row and row[9]>0 and in_view(viewport,state.origin+Vector2(row[6],-row[7])):
				blocker = "monster_sprite"
				return false
		for entry in sprites.onscreen:
			if not entry.hostile or entry.portal or not in_view(viewport,entry.pos):
				continue
			if monsters.get(entry.actor[0],{}).get(9,0)<=0:
				continue
			if not sprites.crowd.frame(entry,state.elapsed).get("image"):
				blocker = "monster_sprite"
				if now>=retry_at and sprites.crowd.unavailable.erase(entry.key):
					retry_at = now+5000
					print("MAP_ENTRY_RETRY missing=monster")
				return false
	return true

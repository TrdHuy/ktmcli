# Cổng chờ cảnh đủ hình khi vào map: che màn tới khi nhân vật và quái trong khung nhìn đã có ảnh.
extends RefCounted

const Stage = preload("stage/module.gd").Stage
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

# Camera viewport coordinates include 1.0 at the right and bottom edges.
static func in_view(viewport:Rect2,point:Vector2) -> bool:
	return point.x>=viewport.position.x and point.y>=viewport.position.y and point.x<=viewport.end.x and point.y<=viewport.end.y

func visible_frames(now:int,stage:Stage,monsters:Dictionary,pending:Array=[]) -> bool:
	if started<0 or now-started<INITIAL_MS:
		return false
	var state:Dictionary = stage.frame()
	if not stage.is_visible_in_tree() or not state:
		blocker = "renderer"
		return false
	if state.display[5]==0 and not stage.leader_drawn():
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
		for entry in stage.onscreen():
			if not entry.hostile or entry.portal or not in_view(viewport,entry.pos):
				continue
			if monsters.get(entry.actor[0],{}).get(9,0)<=0:
				continue
			if not stage.entry_drawn(entry):
				blocker = "monster_sprite"
				if now>=retry_at and stage.retry(entry):
					retry_at = now+5000
					print("MAP_ENTRY_RETRY missing=monster")
				return false
	return true

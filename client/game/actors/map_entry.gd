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

func visible_frames(now:int,sprites,monsters:Dictionary,pending:Array=[]) -> bool:
	if started<0 or now-started<INITIAL_MS:
		return false
	var state:Dictionary = sprites.state
	if state.display[5]==0 and not state.outfit:
		# The bundled avatar is rendered directly without wardrobe layers.
		var model:Dictionary = state.get("paused_model",state)
		var clip:Dictionary = sprites.clips.get(model.action,{})
		if not clip or not sprites.textures.get(model.action) or not clip.poses[sprites.leader_frame(model,clip)]:
			blocker = "leader_sprite"
			return false
	if state.display[7]==0:
		var viewport:Rect2 = state.viewport
		if not viewport.has_area():
			blocker = "camera"
			return false
		# A living monster may still be waiting for its scene insertion slot.
		for row in pending:
			if row and row[9]>0 and viewport.has_point(state.origin+Vector2(row[6],-row[7])):
				blocker = "monster_sprite"
				return false
		for entry in sprites.onscreen:
			if not entry.hostile or entry.portal or not viewport.has_point(entry.pos):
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

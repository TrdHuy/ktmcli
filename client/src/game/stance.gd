# Điều kiện nhảy và ngồi. Bản thay thế actors/stance_request.gd, hiện app/main.gd và app/check.gd dùng;
# đợt 3b xóa bản đó khi hai nơi này đã chuyển.
extends RefCounted

const FLY := 10

static func trained(learned) -> bool:
	if learned is Array:
		for row in learned:
			if row[2]==FLY:
				return row[3]>0
	return false

static func prepare(game,jump:bool,learned,selling:bool,seated:bool,flying:bool) -> Dictionary:
	if not game.online or game.frozen:
		return {}
	if jump and not trained(learned):
		return {"warning":"Bạn chưa học kỹ năng khinh công!"}
	if not game.alive or not game.conditions.action_allowed():
		return {}
	# Both buttons stop the local path without sending a stop packet.
	if game.motion.path or game.motion.held:
		game.motion.cancel()
		game.motion.packet = {}
		game.motion.held = false
		game.seeking = 0
		game.trip.stop()
		game.pad.clear_motion()
	if jump:
		game.casting.chasing = -1
		if flying:
			return {}
		return {"skill":FLY,"target":game.casting.selected,"point":Vector2i(game.hero),"direction":game.motion.facing}
	if seated or selling:
		return {}
	if game.riding:
		return {"warning":"Đang trong trạng thái cưỡi, không thể thực hiện ngồi!"}
	if not game.skill_finished() or flying:
		return {}
	return {"point":game.hero,"direction":game.motion.facing}

# Phiếu tải ra, dữ liệu vào. Mỗi loại phiếu về đúng phần đã xin nó; phần đó tự bỏ phiếu cũ.
extends "contract/loads.gd"

var desk
var field
var travel
var skills
var bag
var events
var scenery

func take() -> Array[Load]:
	return desk.take_loads()

func complete(job:Load,data:Dictionary):
	match job.kind:
		Load.Kind.ACTOR: field.actor_ready(job.request,data)
		Load.Kind.LAYERS: field.wardrobe.complete(job.request,data)
		Load.Kind.SPELL: field.magic.complete(job.request,data)
		Load.Kind.PREVIEW: travel.preview_ready(job.request,data)
		Load.Kind.WORLD_ART: travel.world_ready(job.request,data)
		Load.Kind.OUTFIT: skills.outfit_ready(data)
		Load.Kind.ROLLS: bag.rolls_ready(job.request,data)
		Load.Kind.BONUS_LIST: events.bonus_listed(job.request,data)
		Load.Kind.BONUS_MAP: events.bonus_finished(job,data)
		Load.Kind.SCENERY: scenery.receive(job,data)

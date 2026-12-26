# Cử chỉ trên cảnh và trên thanh nút. Một ngón thuộc về nơi nó đặt xuống: nhấc ở chỗ khác thì bỏ, không chọn gì.
extends RefCounted

const Desk = preload("desk.gd")
const Touch = preload("contract/touch.gd")

var desk:Desk
var field
var skills
var targets

func _init(shared:Desk,skill_desk:RefCounted,target_desk:RefCounted):
	desk = shared
	field = shared.field
	skills = skill_desk
	targets = target_desk

func release_all():
	field.pause()
	field.role_touches.clear()
	field.ground.reset()
	field.loot.touches.clear()
	targets.pick.touches.clear()
	field.skill_buttons.fingers.clear()
	targets.contact.clear()

func forget(index:int):
	field.role_touches.erase(index)
	field.loot.touches.erase(index)
	targets.pick.touches.erase(index)
	targets.contact.touches.erase(index)

func holds(index:int) -> bool:
	return index in targets.contact.touches or index in field.role_touches or index in field.loot.touches or index in targets.pick.touches

func touch(sample:Touch) -> bool:
	if desk.watching:
		return false
	var event := sample.event
	if event is InputEventScreenTouch:
		if track(event,sample):
			return true
	# Nút và bảng của ui giữ phần chạm và phần kéo của mình.
	if sample.where==Touch.Where.CONTROL:
		return false
	if event is InputEventScreenTouch:
		if press(event,sample) if event.pressed else lift(event,sample):
			return true
	field.accept(event)
	return event.get("index")==field.pad.owner_finger

# Phần luôn chạy, kể cả khi ngón tay nằm trên một bảng: nhả cần điều khiển và nút kỹ năng của đúng ngón đó.
func track(event:InputEventScreenTouch,sample:Touch) -> bool:
	if event.index==field.pad.owner_finger and (event.canceled or not event.pressed):
		field.pad.clear_motion()
	field.ground.observe(event)
	if event.index in field.skill_buttons.fingers:
		var cancelled:bool = event.canceled or event.pressed or not field.online or not desk.surface.skills_shown
		skills.press(field.skill_buttons.release(event.index,slot_of(sample),cancelled))
		if not event.pressed:
			return true
	if event.pressed or event.canceled or (holds(event.index) and sample.where==Touch.Where.CONTROL):
		forget(event.index)
	return false

static func slot_of(sample:Touch) -> int:
	return sample.slot if sample.where==Touch.Where.SKILL else -1

func over_controls(event:InputEventScreenTouch,sample:Touch) -> bool:
	return sample.where!=Touch.Where.WORLD or field.pad.over_controls(event.position,field.get_viewport_rect().size,field.pad_margin)

func press(event:InputEventScreenTouch,sample:Touch) -> bool:
	if not field.online:
		return false
	var slot := slot_of(sample)
	if slot>=0 and not event.canceled:
		if slot==0:
			targets.pick.stop()
		field.skill_buttons.press(event.index,slot,skills.on_button(slot))
		return true
	var on_controls := over_controls(event,sample)
	if not on_controls and not field.is_flying() and (field.press_role(event) or field.loot.press(event) or targets.contact.press(field,event)):
		return true
	if targets.pick.press(field,event):
		return true
	if not on_controls:
		field.press_ground(event,Time.get_ticks_msec())
	return false

func lift(event:InputEventScreenTouch,sample:Touch) -> bool:
	if field.online:
		if over_controls(event,sample):
			forget(event.index)
		if targets.contact.release(field,event):
			targets.shortcut.approaching = 0
			return true
		var role:int = field.release_role(event)
		if role>=0:
			targets.focus(role)
			return true
		if field.loot.release(event):
			take_drop(event.position)
			return true
	if targets.pick.release(field,event):
		targets.clear()
		return true
	return false

func take_drop(point:Vector2):
	if not field.alive or field.frozen or field.is_flying():
		return
	if field.loot.selling:
		desk.notice("Trong trạng thái bán hàng không thể thao tác!")
	elif not field.conditions.steer_allowed():
		desk.notice("Đang trong trạng thái bị khống chế, không thể thao tác!")
	else:
		field.touch_drop(point)
		if field.motion.packet.has("stop"):
			desk.move(field.take_movement())

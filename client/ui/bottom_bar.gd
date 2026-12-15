extends Control

# Bottom-right anchors in canvas coordinates. The control group is positioned
# by its lower-right corner, its launchers by the group's upper-left corner.
const CANVAS := Vector2(2230,1080)
const DURATION := 0.2
const PANEL := Vector2(833.8078,487.9756)
const INSIDE := Vector2(-19,-9)
const OUTSIDE := Vector2(0,650)
const SLOTS := {
	"profile":Vector2(660,-108),"bag":Vector2(660,7),"skills":Vector2(782,7),
	"crafting":Vector2(660,116),"guild":Vector2(782,116),
	"family":Vector2(660,225),"friends":Vector2(782,225),
	"book":Vector2(660,331),"people":Vector2(782,331),
	"mail":Vector2(660,439),"settings":Vector2(782,439)
}
const ART := {
	"profile":"NhanVat","bag":"TuiDo","skills":"KyNang","crafting":"KyNangSong",
	"guild":"BangHoi","family":"GiaToc","friends":"HaoHuu","book":"NhiemVu",
	"people":"TimNguoiChoi_2","mail":"HopThu","settings":"CaiDat"
}
var toggle := Button.new()
var emblem := TextureRect.new()
var controls := false
var elapsed := DURATION
var skill_shift := Vector2.ZERO
var cells := {}
var nearby := Rect2()
var available := true

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toggle)
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.pressed.connect(switch)
	toggle.add_child(emblem)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	select(false,true)

func artwork(textures:Dictionary):
	toggle.icon = textures.get("bottom_base")
	toggle.expand_icon = true
	toggle.flat = toggle.icon!=null
	toggle.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	emblem.texture = textures.get("bottom_toggle")
	refresh()

func refresh():
	toggle.tooltip_text = "Kỹ năng" if controls else "Chức năng"
	toggle.text = "" if emblem.texture else ("Đánh" if controls else "Menu")

func switch():
	select(not controls)

func select(menu:bool,instant:=false):
	controls = menu
	elapsed = DURATION if instant else 0.0
	refresh()

func layout(view:Vector2,margin:float,delta:float):
	elapsed = minf(DURATION,elapsed+delta)
	var ratio := elapsed/DURATION if controls else 1.0-elapsed/DURATION
	var factor := minf(view.x/CANVAS.x,view.y/CANVAS.y)
	var side := Vector2.ONE*100*factor
	var right := Vector2(view.x-margin,view.y)
	var corner := right+(OUTSIDE.lerp(INSIDE,ratio)-PANEL)*factor
	for key in SLOTS:
		cells[key] = Rect2(corner+SLOTS[key]*factor-side*0.5,side)
	nearby = Rect2(Vector2(margin,view.y)+Vector2(450,-105)*factor,side)
	toggle.position = right+Vector2(-124,-650)*factor
	toggle.size = side
	skill_shift = Vector2(0,580*ratio*factor)

func showing_menu() -> bool:
	return available and (controls or elapsed<DURATION)

func showing_skills() -> bool:
	return available and (not controls or elapsed<DURATION)

func blocks_attack(point:Vector2,view:Vector2,margin:float) -> bool:
	# The field input layer keeps its primary attack hit circle at rest.
	return visible and (controls or elapsed<DURATION) and point.distance_to(view-Vector2(160+margin,147))<=76

extends HBoxContainer

var caption := Label.new()
var battery := ProgressBar.new()
var displayed := -1
var updated := 0

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_constant_override("outline_size",5)
	add_child(battery)
	battery.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battery.custom_minimum_size = Vector2(51,24)
	battery.add_theme_font_size_override("font_size",15)
	battery.add_theme_constant_override("outline_size",4)
	battery.add_theme_color_override("font_outline_color",Color.BLACK)
	battery.add_theme_color_override("font_color",Color("00ff0a"))
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("00ff49")
	battery.add_theme_stylebox_override("fill",fill)

func dress(kit):
	if not kit.ready(["chung/tien_do_khung","chung/tien_do_ruot"]):
		return
	kit.write(caption,kit.TEXT,19,Color.WHITE)
	battery.add_theme_font_override("font",kit.font(kit.BRIGHT))
	for row in [["background","chung/tien_do_khung"],["fill","chung/tien_do_ruot"]]:
		battery.add_theme_stylebox_override(row[0],kit.box(row[1]))

func refresh(ping:int,responses:int,fps:float,charge:int):
	visible = ping>=0
	if not visible:
		displayed = -1
		return
	if displayed==ping and ping!=9999 and updated==responses:
		return
	updated = responses
	displayed = ping
	var clock := Time.get_time_dict_from_system()
	caption.text = "Ping: %dms | FPS: %.1f | %02d:%02d"%[ping,fps,clock.hour,clock.minute]
	caption.modulate = Color("17e43e" if ping<=300 else ("fac60d" if ping<=800 else "ff0000"))
	# The original slider clamps unavailable device information to its minimum.
	battery.value = charge

extends RefCounted
# Lỗ camera của điện thoại Android, theo điểm của giao diện (KiemTheMobile#427). HUD nằm sát hai mép, mảnh nào bị lỗ che thì riêng mảnh đó lui vào.

# Lỗ giả để thử trên máy không có lỗ, theo điểm của giao diện.
static var pretend := []
# Hỏi lỗ là gọi sang hệ điều hành, layout() lại chạy mỗi khung: hỏi lại mỗi giây hoặc khi đổi cỡ màn, cùng nhịp với Services.margin().
static var found:Array = []
static var asked := []

static func current(view:Vector2) -> Array:
	if pretend:
		return pretend
	if not OS.has_feature("android"):
		return []
	var window := DisplayServer.window_get_size()
	@warning_ignore("integer_division")
	var asking := [Time.get_ticks_msec()/1000,window]
	if asked!=asking:
		asked = asking
		var clear := DisplayServer.get_display_safe_area().size.x
		found = [] if clear<=0 or clear>=window.x else DisplayServer.get_display_cutouts()   # không có lỗ ở cạnh trái hay phải
	return to_view(found,window,view)

static func to_view(holes:Array,window:Vector2,view:Vector2) -> Array:
	return holes.map(func(hole): return Rect2(hole.position*view/window,hole.size*view/window))

# Mảnh `box` phải lui sang phải, hoặc sang trái, bao nhiêu để ra khỏi lỗ.
static func from_left(box:Rect2,holes:Array) -> float:
	return holes.reduce(func(most,hole): return maxf(most,hole.end.x-box.position.x) if hole.intersects(box) else most,0.0)

static func from_right(box:Rect2,holes:Array) -> float:
	return holes.reduce(func(most,hole): return maxf(most,box.end.x-hole.position.x) if hole.intersects(box) else most,0.0)

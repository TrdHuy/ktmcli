extends RefCounted

# One pointer-down cycle per control. Several events may occur in one frame.
const CLICK := 1
const HOVER := 2
const TICK := 4
const END := 8

var limits := Vector2.ZERO
var continuous := false
var interactable := true
var down := false
var hovering := false
var elapsed := Vector2.ZERO

func _init(delay:=1.0,repeat:=false,period:=0.2):
	limits = Vector2(delay,period)
	continuous = repeat

func press():
	if not interactable:
		return
	elapsed = Vector2.ZERO
	down = true
	hovering = false

func advance(delta:float) -> int:
	if not interactable or not down:
		return 0
	# The two clocks use single-precision elapsed time on the original UI.
	elapsed.x += delta
	if elapsed.x<limits.x:
		return 0
	hovering = true
	if not continuous:
		elapsed.x = 0
		down = false
		# Release also emits END; keeping hovering prevents an accidental click.
		return HOVER|END
	# Count the whole threshold frame and dispatch at most one tick per frame.
	elapsed.y += delta
	if elapsed.y>=limits.y:
		elapsed.y = 0
		return HOVER|TICK
	return HOVER

func release() -> int:
	if not interactable:
		return 0
	var event := END if hovering else CLICK
	cancel()
	return event

func stop() -> int:
	return release()

# Hiding a Godot owner cancels delivery, even if button_up follows later.
func cancel():
	down = false
	hovering = false
	elapsed = Vector2.ZERO

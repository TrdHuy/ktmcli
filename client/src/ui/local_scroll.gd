extends RefCounted

# Main Canvas uses Expand. The tab, tab contents and scroll view are anchored
# to the centre, with the bottom 85 units reserved for the coordinate bar.
const CANVAS := Vector2(2230,1080)
const VIEW := Vector2(938.5,829.07-56.494-85.0)
const CENTER := Vector2(-282.7,15.034+54.117-42.5)
const DECELERATION := 0.135
const THRESHOLD := 10.0

var factor := 1.0
# Bật thì hình nhỏ hơn khung được phóng cho kín khung. zoom là số lần phóng thêm.
var cover := false
var zoom := 1.0
var frame := Rect2()
var content := Rect2()
var pointer := -1
var dragging := false
var origin := Vector2.ZERO
var initial := Vector2.ZERO
var previous := Vector2.ZERO
var velocity := Vector2.ZERO

func layout(view:Vector2):
	factor = minf(view.x/CANVAS.x,view.y/CANVAS.y)
	frame = Rect2(view/2+(CENTER-VIEW/2)*factor,VIEW*factor)

func center_on(pixels:Vector2,leader:Vector2,world:Vector2):
	cancel()
	zoom = maxf(1,maxf(frame.size.x/(pixels.x*factor),frame.size.y/(pixels.y*factor))) if cover else 1.0
	content.size = pixels*factor*zoom
	# UIScroll_ViewSize is serialized as zero. The normalized value is the
	# leader's fraction of the *whole* sprite, measured from its bottom left.
	var ratio := (leader/world).clamp(Vector2.ZERO,Vector2.ONE)
	var overflow := (content.size-frame.size).max(Vector2.ZERO)
	content.position = Vector2(frame.position.x,frame.end.y-content.size.y)
	content.position += Vector2(-ratio.x,ratio.y)*overflow

func cancel():
	pointer = -1
	dragging = false
	velocity = Vector2.ZERO

func begin(index:int,point:Vector2) -> bool:
	if pointer!=-1 or not frame.has_point(point) or not content.has_point(point):
		return false
	cancel()
	pointer = index
	origin = point
	initial = content.position
	previous = initial
	return true

func move_to(top_left:Vector2):
	var overflow := (content.size-frame.size).max(Vector2.ZERO)
	var anchor := Vector2(frame.position.x,frame.end.y-content.size.y)
	content.position = top_left.clamp(anchor-Vector2(overflow.x,0),anchor+Vector2(0,overflow.y))

func drag(index:int,point:Vector2,screen_scale:Vector2):
	if index!=pointer:
		return
	var distance := point-origin
	if not dragging and (distance*screen_scale).length()<THRESHOLD:
		return
	dragging = true
	move_to(initial+distance)

func release(index:int,point:Vector2,canceled:bool) -> bool:
	if index!=pointer:
		return false
	var tapped := not dragging and not canceled and frame.has_point(point) and content.has_point(point)
	pointer = -1
	dragging = false
	if canceled:
		cancel()
	return tapped

func advance(dt:float) -> bool:
	if dt<=0:
		return false
	if dragging:
		velocity = velocity.lerp((content.position-previous)/dt,minf(dt*10,1))
		previous = content.position
		return false
	if pointer!=-1 or velocity.is_zero_approx():
		return false
	velocity *= pow(DECELERATION,dt)
	var prior := content.position
	for axis in 2:
		if absf(velocity[axis])<factor:
			velocity[axis] = 0
	move_to(prior+velocity*dt)
	for axis in 2:
		if is_equal_approx(prior[axis],content.position[axis]):
			velocity[axis] = 0
	return prior!=content.position

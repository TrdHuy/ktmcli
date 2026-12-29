extends RefCounted

static var spatial_core := KtmSpatial.new()

var point := Vector2.ZERO
var velocity := Vector2.ZERO
var tracking := false

func reset():
	tracking = false
	velocity = Vector2.ZERO

func advance(target:Vector2,dt:float,smooth:bool=true) -> Vector2:
	var state:Array = spatial_core.camera(point,velocity,tracking,target,dt,smooth)
	point = state[0]
	velocity = state[1]
	tracking = state[2]
	return point

# Chỗ nhân vật đứng trên màn hình sau khi giữ khung nhìn trong map. focus là chỗ đứng khi không giới hạn, extent là cỡ map.
# Chiều nào của map nhỏ hơn khung nhìn thì đặt map ở giữa theo chiều đó. Chưa biết cỡ map thì giữ nguyên.
# Không làm tròn: map phải đứng yên khi nhân vật đi dọc mép. world/map_layers.gd có cùng phép tính lúc sắp vào map.
static func inside(focus:Vector2,hero:Vector2,view:Vector2,zoom:float,extent:Vector2) -> Vector2:
	if extent.x<=0.0 or extent.y<=0.0:
		return focus
	# near: mép trái, mép trên của map trùng mép màn hình. far: mép phải, mép dưới.
	var near := Vector2(hero.x,extent.y-hero.y)*zoom
	var far := near+view-extent*zoom
	for axis in 2:
		focus[axis] = clampf(focus[axis],far[axis],near[axis]) if far[axis]<=near[axis] else (near[axis]+far[axis])/2
	return focus

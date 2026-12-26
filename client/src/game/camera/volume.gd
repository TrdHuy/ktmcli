extends RefCounted

# Global volume in the game scene. The high preset releases the diffusion
# override, which restores the post-processing package's default of 7.
const MEDIUM_DIFFUSION := 3.5
const HIGH_DIFFUSION := 7.0
const INTENSITY := 2.0
const THRESHOLD := 0.9
const KNEE := 0.5

static func layout(pixels:Vector2i,quality:int) -> Dictionary:
	var size := Vector2i(Vector2(pixels)*0.5).max(Vector2i.ONE)
	var diffusion := MEDIUM_DIFFUSION if quality==2 else HIGH_DIFFUSION
	var depth := log(float(maxi(size.x,size.y)))/log(2.0)+diffusion-10.0
	var levels := clampi(floori(depth),1,16)
	var dimensions := [pixels]
	for i in levels:
		dimensions.append(size)
		size = Vector2i(Vector2(size)*0.5).max(Vector2i.ONE)
	for i in range(levels-1,0,-1):
		dimensions.append(dimensions[i])
	return {"levels":levels,"sizes":dimensions,"radius":(0.5+depth-floorf(depth))*0.5}

static func setup(material:ShaderMaterial,plan:Dictionary,index:int,buffers:Array,mobile:bool):
	var count:int = plan.levels
	if index==1:
		var limit := Color(THRESHOLD,0,0).srgb_to_linear().r
		material.set_shader_parameter("threshold",limit)
		material.set_shader_parameter("knee",limit*KNEE+0.00001)
	elif index>count and index<2*count:
		# Store the average rather than the sum to fit the compatibility
		# renderer's normalized color target, undoing it in the final pass.
		material.set_shader_parameter("radius",plan.radius)
		material.set_shader_parameter("weight",1.0/(index-count+1))
		material.set_shader_parameter("detail",buffers[2*count-index].get_texture())
	elif index==2*count:
		material.set_shader_parameter("radius",plan.radius)
		material.set_shader_parameter("gain",count*(pow(2.0,INTENSITY/10.0)-1))
		material.set_shader_parameter("mobile_gamma",mobile)
		material.set_shader_parameter("detail",buffers.front().get_texture())

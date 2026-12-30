extends RefCounted
# Nạp một biến thể. Mọi nhân vật dùng chung texture, mảng part và lưới.
const FRAMES := 18
const RATE := [10,8]
var kind := ""
var textures := []      # [hướng] -> [Texture2D]
var parts := []         # [hướng][frame] -> [[rank, texture, box]]
var meshes := []        # [hướng][frame] -> ArrayMesh
var texture_bytes := 0
var mesh_bytes := 0
var texture_count := 0

static func image(path:String,astc:bool) -> Image:
	if astc:
		var raw := FileAccess.get_file_as_bytes(path+".astc")
		return Image.create_from_data(raw.decode_u16(0),raw.decode_u16(2),false,Image.FORMAT_ASTC_4x4,raw.slice(4))
	var result := Image.new()
	result.load_png_from_buffer(FileAccess.get_file_as_bytes(path+".png.dat"))
	return result

func add_image(path:String,astc:bool) -> Texture2D:
	var picture := image(path,astc)
	texture_bytes += picture.get_data_size()
	texture_count += 1
	return ImageTexture.create_from_image(picture)

static func frames(path:String) -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string(path+".json")).frames

func quads(rows:Array,size:Vector2) -> ArrayMesh:
	var at := PackedVector2Array()
	var uv := PackedVector2Array()
	var index := PackedInt32Array()
	for r in rows:
		var n := at.size()
		var a := Vector2(r[6],r[7])
		var s := Vector2(r[4],r[5])
		var b := Vector2(r[2],r[3])
		at.append_array([a,a+Vector2(s.x,0),a+Vector2(0,s.y),a+s])
		uv.append_array([b/size,(b+Vector2(s.x,0))/size,(b+Vector2(0,s.y))/size,(b+s)/size])
		index.append_array([n,n+1,n+2,n+1,n+3,n+2])
	return mesh(at,uv,index)

func mesh(at:PackedVector2Array,uv:PackedVector2Array,index:PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = index
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	mesh_bytes += at.size()*16+index.size()*2
	return result

# name: S, T, D, A, B, C; hậu tố x là ASTC, hậu tố m là lưới dựng sẵn cho sprite.
func load_variant(name:String):
	kind = name
	var astc := name.contains("x")
	var base := name.left(1)
	var baked := base in ["A","B","C"] or name.contains("m")
	for d in 8:
		var path := "res://poc_360/data/%s/%d" % [base,d]
		var rows := frames(path)
		var sheets := []
		var count := 6 if base=="S" else 1
		for i in count:
			sheets.append(add_image("%s_%d"%[path,i],astc))
		textures.append(sheets)
		if base in ["A","B","C"]:
			var bank := []
			for f in rows:
				var at := PackedVector2Array()
				var uv := PackedVector2Array()
				for i in range(0,f[0].size(),2):
					at.append(Vector2(f[0][i],f[0][i+1]))
					uv.append(Vector2(f[1][i],f[1][i+1]))
				bank.append(mesh(at,uv,PackedInt32Array(f[2])))
			meshes.append(bank)
		elif baked:
			var bank := []
			for f in rows:
				bank.append(quads(f,sheets[0].get_size()))
			meshes.append(bank)
		else:
			parts.append(rows.map(func(f): return sprites(f,sheets)))

static func sprites(rows:Array,sheets:Array) -> Array:
	return rows.map(func(r): return [int(r[0]),sheets[int(r[1])],r.slice(2)])

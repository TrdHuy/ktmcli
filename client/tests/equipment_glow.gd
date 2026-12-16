extends RefCounted

static func run(model):
	var effect = model.new()
	var style := {"threshold":20,"category":11,"star":Color(1,1,1,0.1),"from":Color.RED,"to":Color(0,1,0.5,0.5)}
	var prefs := []
	prefs.resize(15)
	prefs.fill(0)
	var sheet = ImageTexture.create_from_image(Image.create(64,48,false,Image.FORMAT_RGBA8))
	var left := [0,sheet,[2,3,18,20,-4,5],8]
	var right := [3,sheet,[4,7,18,20,4,5],9]
	var body := [9,sheet,[4,7,18,20,4,5],5]
	var data := {"glow":style,"outfit":[left,body,right],"elapsed":0.0,"display":prefs}
	var here := Vector2(12,34)
	assert(effect.begin(data))
	assert(not effect.batch(0,left,here,Color.WHITE))
	data.elapsed = 0.19
	effect.begin(data)
	assert(not effect.batch(0,right,here,Color.WHITE))
	data.elapsed = 0.2
	effect.begin(data)
	var batch = effect.batch(0,left,here,Color.WHITE)
	assert(batch and not effect.batch(0,body,here,Color.WHITE))
	assert(effect.coefficient(style).is_equal_approx(Color(0,2,1,1)))
	if DisplayServer.get_name()!="headless":
		assert(batch.get_instance_custom_data(0).is_equal_approx(Color(0,2,1,1)))
		assert(batch.get_instance_transform_2d(0).origin==Vector2(8,39))
	assert(effect.batch(0,right,here,Color.WHITE)!=batch)
	data.elapsed = 10.5
	effect.begin(data)
	assert(effect.batch(0,left,here,Color.RED)==batch)
	if DisplayServer.get_name()!="headless":
		assert(batch.get_instance_color(0)==Color.RED)
	prefs[13] = 1
	assert(not effect.begin(data) and not effect.batch(0,left,here,Color.WHITE))
	prefs[13] = 0
	data.outfit = []
	effect.begin(data)
	data.elapsed = 11
	data.outfit = [right]
	effect.begin(data)
	assert(not effect.batch(0,right,here,Color.WHITE))
	data.elapsed = 11.3
	effect.begin(data)
	assert(effect.batch(0,right,here,Color.WHITE))
	style.star = Color.TRANSPARENT
	assert(not effect.begin(data))
	style.star = Color.WHITE
	data.outfit = [left,right]
	data.players = [{"id":17,"glow":style.duplicate(),"parts":[left,right]}]
	for category in [11,16,22,23,12]:
		style.category = category
		effect.begin(data)
		data.elapsed += 0.25
		effect.begin(data)
		assert(effect.batch(0,right,here,Color.WHITE))
		assert((effect.batch(0,left,here,Color.WHITE)!=null)==(category!=12))
	assert(effect.batch(17,left,here,Color.WHITE))
	prefs[5] = 1
	effect.begin(data)
	assert(not effect.batch(0,right,here,Color.WHITE) and effect.batch(17,right,here,Color.WHITE))
	data.players[0].prefs = prefs.duplicate()
	prefs[13] = 1
	assert(effect.begin(data) and effect.batch(17,right,here,Color.WHITE))
	data.players[0].prefs[13] = 1
	assert(not effect.begin(data))
	prefs[13] = 0
	assert(not effect.begin(data))
	data.players[0].prefs[13] = 0
	assert(effect.begin(data) and not effect.batch(17,right,here,Color.WHITE))
	data.elapsed += 0.25
	effect.begin(data)
	assert(effect.batch(17,right,here,Color.WHITE) and effect.batch(17,left,here,Color.WHITE))
	data.players.clear()
	assert(not effect.begin(data))
	print("PASS equipment glow delay, layer selection, hide, reset, character isolation")

static func check_hammer(archive:ZIPReader,Presentation,Glow):
	var visuals:Dictionary = JSON.parse_string(archive.read_file("visuals.json").get_string_from_utf8())
	assert(not visuals.glow.has("16") and visuals.parts.MaleWeapon["25"]=="shuangchui01")
	var style:Dictionary = Presentation.style(visuals.glow,16,1,16)
	var fallback:Dictionary = Presentation.style(visuals.glow,-1,1,16)
	assert(style.category==16 and style.threshold==fallback.threshold and style.to==fallback.to)
	var sheet := ImageTexture.create_from_image(Image.create(2,1,false,Image.FORMAT_RGBA8))
	var left := [0,sheet,[0,0,1,1,0,0],8]
	var right := [1,sheet,[1,0,1,1,1,0],9]
	var actor = Glow.new()
	var data := {"glow":style,"outfit":[right],"elapsed":0.0}
	actor.begin(data)
	data.elapsed = 0.25
	data.outfit.append(left)
	actor.begin(data)
	assert(actor.batch(0,right,Vector2.ZERO,Color.WHITE))
	assert(not actor.batch(0,left,Vector2.ZERO,Color.WHITE))
	data.elapsed = 0.5
	actor.begin(data)
	assert(actor.batch(0,left,Vector2.ZERO,Color.WHITE))
	print("PASS dual hammer category independent of fallback palette and delayed left hand")
	check_palettes(visuals.glow,Presentation,Glow,left,right)

static func check_palettes(table:Dictionary,Presentation,Glow,left:Array,right:Array):
	var actor = Glow.new()
	var tested := 0
	for category in table:
		var elements:Dictionary = table[category].EffectsBySeries
		for element in elements:
			var levels:Dictionary = elements[element].EffectsByLevel
			for level in levels:
				var row:Dictionary = levels[level]
				var style:Dictionary = Presentation.style(table,int(category),int(element),int(level))
				actor.clear()
				var data := {"glow":style,"outfit":[left,right],"elapsed":0.0}
				actor.begin(data)
				data.elapsed = 0.2
				actor.begin(data)
				# The star alpha gates both hands, even when the body has a positive alpha.
				var enabled:bool = row.StarAlpha>0
				assert((actor.batch(0,right,Vector2.ZERO,Color.WHITE)!=null)==enabled)
				assert((actor.batch(0,left,Vector2.ZERO,Color.WHITE)!=null)==(enabled and int(category) in [11,16,22,23]))
				var outline:Color = Color(Color.html(row.BodyGlowColorTo),row.BodyAlpha)*float(row.BodyGlowThreshold)
				var expected := outline*(outline.a/100.0)
				assert(Glow.coefficient(style).is_equal_approx(Color(expected,1.0)))
				tested += 1
	assert(tested>0)
	print("PASS equipment palettes, active hands and emission ",tested)

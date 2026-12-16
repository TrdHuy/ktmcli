extends RefCounted

static func run(root,view):
	var ad = view.new()
	root.add_child(ad)
	var item := {"id":33,"name":"Sample","icon":[],"count":4,"source":{1:45,2:33,9:4}}
	var request := {"key":{"site":1,"index":2,"db":45},"action":"share"}
	ad.present(request,item,{},"")
	assert(ad.preview.entry==item and ad.channel.item_count==4 and ad.channel.selected==0)
	assert(ad.preview.mouse_filter!=Control.MOUSE_FILTER_IGNORE)
	assert(ad.content.max_length==100 and not ad.content.text)
	assert(not ad.result() and ad.warning.contains("quảng bá") and ad.visible)
	ad.content.text = "x".repeat(101)
	assert(ad.content.text.length()==100)
	ad.refresh_private("New")
	assert(ad.channel.item_count==4)
	ad.close.pressed.emit()
	assert(not ad.visible and not ad.content.text and not ad.result())
	for i in 5:
		ad.present(request,item,{},"Peer")
		assert(ad.channel.item_count==5 and ad.channel.selected==0)
		ad.channel.select(i)
		ad.content.text = "  <b>Chào</b> bạn!"
		ad.preview.pressed.emit()
		assert(ad.inspection=={"op":"inspect_item","row":item.source} and ad.visible)
		assert(ad.channel.selected==i and ad.content.text=="  <b>Chào</b> bạn!")
		var next:Dictionary = ad.result()
		assert(ad.inspection.is_empty())
		assert(next.key==request.key and next.confirmed)
		assert(next.channel==[5,6,2,8,7][i] and next.content=="  Chào bạn!")
		assert(next.to==("Peer" if i==4 else ""))
		assert(not ad.visible and not ad.result() and not ad.preview.entry)
	ad.present(request,item,{},"Peer")
	ad.channel.select(4)
	ad.refresh_private("New")
	assert(ad.channel.get_item_text(4)=="Mật - [New]" and ad.channel.tooltip_text=="Mật - [New]")
	ad.content.text = "Text"
	assert(ad.result().to=="New")
	ad.present(request,item,{},"Peer")
	ad.channel.select(4)
	ad.refresh_private("")
	ad.content.text = "Text"
	assert(not ad.result() and ad.warning==ad.INVALID and not ad.visible)
	ad.present(request,item,{},"")
	ad.content.text = "<b></b>"
	assert(ad.result().content=="")
	ad.free()
	print("PASS item advertisement preview, 100 character limit, five channels, markup, private target and close")

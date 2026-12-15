extends RefCounted

static func run(panel,identity,codec,catalog:Array):
	var local := {1:9,59:[{1:101,2:1,3:0}],60:0}
	var others := {7:{1:7,60:1}}
	var driver = identity.new()
	driver.apply(50070,"9:9876543210".to_utf8_buffer(),local,others,{})
	driver.apply(50133,"91:92:93:94".to_utf8_buffer(),local,others,{})
	panel.show()
	panel.refresh(catalog,local[59],local[47],local[46],local[60])
	assert(panel.overview.text=="Uy danh 91 · Vinh dự 92 · Tài phú 987654")
	assert(panel.list.item_count==catalog.size()+1 and not panel.list.is_item_selectable(0))
	panel.list.set_item_metadata(1,"keep")
	driver.apply(50133,"+100:0097:7:8".to_utf8_buffer(),local,others,{})
	driver.apply(50070,"7:9223372036854775807".to_utf8_buffer(),local,others,{})
	panel.refresh(catalog,local[59],local[47],local[46],local[60])
	assert(others[7][60]==9223372036854775807 and panel.list.get_item_metadata(1)=="keep")
	assert(panel.overview.text=="Uy danh 100 · Vinh dự 97 · Tài phú 987654")
	for bad in ["1:2:3","1:2:3:2147483648","1:2:-2147483649:0","0:1:x:2"]:
		driver.apply(50133,bad.to_utf8_buffer(),local,others,{})
	assert(local[47]==100 and local[46]==97)
	for bad in ["9:9223372036854775808","9:-9223372036854775809","9:999999999999999999999","9:invalid"]:
		driver.apply(50070,bad.to_utf8_buffer(),local,others,{})
	assert(local[60]==9876543210)
	driver.apply(50122,"7:1:2:3:4:5".to_utf8_buffer(),local,others,{})
	assert(others[7][62]==5 and not local.has(62))
	driver.apply(50069,codec.encode("repute_info",{1:999,2:3,3:25}),local,others,{})
	assert(local[59].size()==1 and local[59][0][3]==0)
	driver.apply(50069,codec.encode("repute_info",{1:101,2:1,3:81}),local,others,{})
	panel.refresh(catalog,local[59],local[47],local[46],local[60])
	assert(panel.list.get_item_text(1).ends_with("81/100"))
	panel.hide()
	assert(panel.list.item_count==0)
	panel.show()
	panel.refresh(catalog,null,1,2,9999)
	assert(panel.list.item_count==catalog.size() and panel.overview.text.ends_with("Tài phú 0"))
	panel.hide()
	print("PASS reputation 50069, wealth 50070, ranks 50122, honor 50133, overflow and tab lifecycle")

extends RefCounted

static func check(path:String,codec) -> int:
	assert(FileAccess.get_md5(path.get_base_dir().path_join("hash.bin"))=="900150983cd24fb0d6963f7d28e17f72")
	var sizes := [136,137,140,255,256,1024]
	var key := "0123456789abcdef".repeat(16).hex_decode()
	var samples := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		var plain := Marshalls.base64_to_raw(row.plain)
		var cipher := Marshalls.base64_to_raw(row.cipher)
		assert(plain.size()==sizes[count] and plain.slice(0,136)==cipher.slice(0,136))
		var writer = codec.new()
		assert(writer.open(plain.duplicate(),key))
		writer.encode()
		assert(writer.block==cipher)
		for budget in [1,31,65536]:
			var reader = codec.new()
			assert(reader.open(cipher.duplicate(),key))
			var status = reader.step(budget)
			while status==ERR_BUSY:
				status = reader.step(budget)
			assert(status==OK and reader.block==plain)
		count+=1
	return count

static func manifest(release):
	var file := '<File ID="7" FileSize="17" Name="Data/Đồng cỏ.unity3d" IsEncryption="true" MD5="abc"/>'
	var zip := '<Zip ID="8" FileSize="23" Name="Map/6.zip" Flag="4" IsMap="true" IsFistDownload="true" MD5="def"/>'
	var xml := "<UpdateList>"+file+zip+zip.replace('Download="true"','Download="false"')+"</UpdateList>"
	var doc:Dictionary = release.parse(xml.to_utf8_buffer(),false)
	assert(doc.File[0]=={"ID":7,"FileSize":17,"Name":"Data/Đồng cỏ.unity3d","IsEncryption":true,"MD5":"abc"})
	assert(doc.Zip[0].IsMap and doc.Zip[0].IsFistDownload and doc.Zip[0].Flag==4)
	assert(release.parse(release.encode(doc).to_utf8_buffer(),false)==doc)
	var snapshot:Dictionary = release.initial(doc)
	assert(snapshot.bytes==40 and snapshot.items.size()==2)
	snapshot.items[0].Name = "other"
	snapshot.items[0].FileSize = 99
	snapshot.items[1].IsFistDownload = false
	assert(doc.File[0].FileSize==17 and doc.File[0].Name=="Data/Đồng cỏ.unity3d" and doc.Zip[0].IsFistDownload)
	assert(snapshot.bytes==40)
	for invalid in [xml.replace("17","oops"),xml.replace("17","2147483648"),xml.replace(' MD5="abc"','')]:
		assert(release.parse(invalid.to_utf8_buffer(),false).is_empty())
	var empty:Dictionary = release.initial(release.parse("<UpdateList/>".to_utf8_buffer(),false))
	assert(empty.bytes==0 and empty.items.is_empty())

extends RefCounted

static func check(service,Proto):
	# Mock both sides of the binary POST in memory. No live endpoint or microphone.
	const STAMP := "11/03/2026 07:08:09"
	const ID := "3B2F221CDAC43EE0F5019E8CD0912EE2"
	var audio := PackedByteArray([0,127,255])
	# The C# hash uses one ASCII replacement per UTF-16 unit in localized timestamps.
	var stamp := STAMP+"\u202fSA🌐"
	var local:Dictionary = service.outgoing(73,5,"An","Bình",7,audio,stamp)
	assert(local.id=="D87CD55D2812F3EE86303470BBBF07F7")
	assert(Proto.decode("chat_voice_data",local.body)[1]==local.id)
	var upload:Dictionary
	for channel in [2,3,4,5,6,7,8,9,10]:
		upload = service.outgoing(73,5,"An","Bình",channel,audio,STAMP)
		var row = Proto.decode("chat_voice_data",upload.body)
		assert(row=={1:ID,2:"An",3:"Bình",4:channel,5:{1:audio}})
		var sent:Dictionary = service.resolve(upload,{"body":PackedByteArray([8,1])})
		assert(sent.chat=={"op":"chat","to":"Bình","channel":channel,"content":"@VOICE_"+ID})
		assert(not sent.chat.has("audio"))
		var packet = Proto.encode("sprite_chat",{1:"An",2:sent.chat.to,3:sent.chat.content,4:channel})
		var delivered = Proto.decode("sprite_chat",packet)
		assert(delivered[3]=="@VOICE_"+ID and delivered[4]==channel)
	var raw:PackedByteArray = upload.body
	assert(raw.slice(0,2)==PackedByteArray([10,32]))
	assert(raw.slice(raw.size()-7)==PackedByteArray([42,5,10,3,0,127,255]))
	for failed in [{},{"error":"HTTP 400"},{"body":PackedByteArray([8,0])},{"body":PackedByteArray([8])}]:
		var answer:Dictionary = service.resolve(upload,failed)
		assert(not answer.has("chat") and answer.has("notice"))
	var download:Dictionary = service.incoming(ID)
	assert(download.body==PackedByteArray([10,32])+ID.to_ascii_buffer())
	var response := PackedByteArray([10,3,0,127,255])
	assert(service.resolve(download,{"body":response})=={"audio":audio})
	assert(service.resolve(download,{"body":response.compress(FileAccess.COMPRESSION_DEFLATE)})=={"audio":audio})
	assert(service.resolve(download,{"body":PackedByteArray([10,4,1])}).has("notice"))
	assert(service.incoming("abc_42").has("body"))
	assert(service.incoming("abc/42").is_empty() and service.incoming("").is_empty())
	assert(service.outgoing(73,5,"An","",0,audio,STAMP).is_empty())
	assert(service.outgoing(73,5,"An","",7,PackedByteArray(),STAMP).is_empty())
	var oversized := PackedByteArray()
	oversized.resize(441001)
	assert(service.outgoing(73,5,"An","",5,oversized,STAMP).is_empty())
	assert(service.resolve(download,{"body":Proto.encode("server_get_audio_chat_data",{1:oversized})}).has("notice"))
	service.clear()
	assert(service.resolve(upload,{"body":PackedByteArray([8,1])}).is_empty())
	assert(service.resolve(download,{"body":response}).is_empty())

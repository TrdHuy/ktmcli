extends RefCounted

static func track(player:AudioStreamPlayer,refs:Array):
	refs.append(weakref(player.stream))
	if player.has_stream_playback():
		refs.append(weakref(player.get_stream_playback()))

static func check(panel,recorder,Wave,PCM):
	var clips := []
	# No device permission request, input device, file export or chat transport.
	panel.browser = true
	panel.launch.pressed.emit()
	assert(not panel.panel.visible and panel.events.pop_front().op=="voice_notice")
	panel.browser = false
	panel.launch.pressed.emit()
	assert(panel.panel.visible and panel.send.disabled and panel.preview.disabled)
	panel.record.button_pressed = true
	assert(panel.events.pop_front()=={"op":"voice_notice","text":"Bắt đầu thu âm!"})
	assert(panel.events.pop_front().op=="voice_begin")
	panel.unavailable()
	assert(not panel.record.button_pressed and panel.events.pop_front().op=="voice_notice")
	panel.record.button_pressed = true
	assert(panel.events.pop_front()=={"op":"voice_notice","text":"Bắt đầu thu âm!"})
	assert(panel.events.pop_front().op=="voice_begin")
	assert(recorder.record(true))
	var samples := PackedFloat32Array([-1,-0.5,0,0.5,1])
	recorder.feed(samples)
	assert(recorder.input==null and recorder.result_data.is_empty())
	recorder.deadline = Time.get_ticks_msec()-1
	recorder.set_process(true)
	recorder._process(0)
	assert(not recorder.is_processing() and recorder.deadline==0)
	panel.submit()
	assert(panel.events.is_empty() and panel.send.disabled and panel.prompt.dialog.visible)
	assert(not panel.prompt.dialog.cancel.visible and panel.prompt.dialog.content.text.begins_with("Không có"))
	panel.prompt.dialog.accept.pressed.emit()
	assert(panel.panel.visible and not panel.prompt.dialog.visible and panel.events.is_empty())
	panel.record.button_pressed = false
	assert(panel.events.pop_front()=={"op":"voice_notice","text":"Ngừng thu âm!"})
	assert(panel.events.pop_front().op=="voice_stop")
	panel.completed(recorder.stop_recording())
	assert(not panel.send.disabled and not panel.preview.disabled)
	assert(recorder.result_data==PackedByteArray([0,63,127,191,255]))
	assert(not recorder.stop_recording())
	panel.preview.pressed.emit()
	assert(panel.events.pop_front().op=="voice_preview")
	recorder.preview()
	track(recorder.player,clips)
	assert(recorder.player.stream.mix_rate==44100 and recorder.player.stream.data.decode_s16(0)==-32768)
	panel.close.pressed.emit()
	assert(panel.prompt.dialog.visible and panel.events.is_empty())
	assert(panel.prompt.dialog.cancel.visible)
	panel.prompt.dialog.cancel.pressed.emit()
	assert(panel.panel.visible and panel.available and panel.events.is_empty())
	panel.send.pressed.emit()
	assert(panel.events==[{"op":"voice_send"},{"op":"voice_release"}])
	assert(not panel.panel.visible and panel.send.disabled)
	panel.events.clear()
	var local:PackedByteArray = recorder.result_data
	recorder.release()
	assert(recorder.player.stream==null and recorder.result_data.is_empty())
	# The active chat path creates a fresh mono clip. No caller returns clips
	# to the optional pool, and the independent WAV export is never sent.
	recorder.play(local)
	track(recorder.player,clips)
	assert(recorder.player.stream.data.decode_s16(0)==-32512 and not recorder.player.stream.stereo)
	assert(recorder.record(true))
	assert(recorder.player.stream==null)
	var frames := PackedVector2Array()
	for i in 480:
		frames.append(Vector2(0.25,0.75))
	recorder.feed_stereo(frames.slice(0,239),48000)
	recorder.feed_stereo(frames.slice(239),48000)
	assert(recorder.stop_recording() and recorder.result_data.size()==441)
	assert(recorder.result_data[440]==191)
	assert(recorder.record(true))
	var silence := PackedFloat32Array()
	silence.resize(441007)
	recorder.feed(silence)
	assert(recorder.samples.size()==441000)
	recorder.release()
	assert(recorder.samples.is_empty() and recorder.result_data.is_empty())
	panel.toggle()
	panel.completed(true)
	panel.ask_close()
	panel.prompt.dialog.accept.pressed.emit()
	assert(not panel.panel.visible and panel.events.pop_front().op=="voice_release")
	panel.toggle()
	panel.completed(true)
	panel.ask_close()
	panel.hide()
	assert(not panel.prompt.dialog.visible and panel.events.pop_front().op=="voice_release")
	panel.prompt.dialog.accept.pressed.emit()
	assert(panel.events.is_empty())
	panel.show()
	panel.toggle()
	panel.record.button_pressed = true
	panel.hide()
	assert(panel.events.pop_front().op=="voice_notice")
	assert(panel.events==[{"op":"voice_begin"},{"op":"voice_release"}])
	assert(not panel.panel.visible and not panel.record.button_pressed)
	var raw:PackedByteArray = Wave.mono16(samples,44100)
	var meta:Dictionary = PCM.inspect(raw)
	assert(meta.rate==44100 and meta.width==2 and meta.channels==1)
	assert(raw.size()==54 and raw.decode_s16(44)==-32767 and raw.decode_s16(46)==-16384)
	assert(raw.decode_s16(50)==16384 and raw.decode_s16(52)==32767)
	assert(PCM.stream(raw).data==raw.slice(44))
	assert(Wave.mono16(PackedFloat32Array(),44100).is_empty())
	# Stopping a player queues work for the mixer. A headless test may finish
	# before the next mix, even when the player no longer holds its stream.
	var deadline := Time.get_ticks_msec()+3000
	while clips.any(func(ref):return ref.get_ref()!=null) and Time.get_ticks_msec()<deadline:
		await recorder.get_tree().process_frame
	assert(clips.all(func(ref):return ref.get_ref()==null),"Voice test retained a WAV stream or playback")
	print("PASS voice preview and received WAV playback released")

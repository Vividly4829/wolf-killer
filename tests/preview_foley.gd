extends SceneTree
## Isolated native audio check. Only newly created nonmusical Foley is played;
## no main game, soundscape/music initialization, profile or save writes.
func _initialize() -> void: call_deferred("run")
func run() -> void:
	if DisplayServer.get_name()=="headless":
		print("FAIL native Foley preview requires the real audio driver"); quit(1); return
	root.size=Vector2i(520,160)
	root.title="Wolf Island — contact sounds only"
	var label:=Label.new(); label.position=Vector2(24,30); root.add_child(label)
	label.text="Contact sound preview\nWood / grass / snow / rock, jumps, falls, gun mechanism"
	var voice:=AudioStreamPlayer.new(); root.add_child(voice)
	voice.stream=AudioStreamWAV.load_from_file(ProjectSettings.globalize_path("res://qa/foley/contact-audition.wav"))
	voice.volume_db=-14
	if voice.stream==null: print("FAIL run test_foley.gd to export the preview first"); quit(1); return
	print("FOLEY_NATIVE driver=",AudioServer.get_driver_name()," duration=",voice.stream.get_length())
	voice.play()
	await create_timer(.15).timeout
	if not voice.playing: print("FAIL native contact playback did not begin"); quit(1); return
	await voice.finished
	voice.stop(); voice.stream=null
	await create_timer(.1).timeout
	print("FOLEY_NATIVE_PASS no music or player saves")
	quit()

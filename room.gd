extends Node3D

const CREAM := Color("#eee7ff")
const INK := Color("#221b32")
const WALL := Color("#302743")
const TRIM := Color("#50425f")
const MINT := Color("#94e7ce")
const STRAW := Color("#ffe0b5")
const TRACK := preload("res://audio/GrooveLoop.wav")
const CAST := [Color("#ff799e"), Color("#f6b968"), MINT, Color("#b49afa"), Color("#76aff6")]

var dance_crew: Node3D
var dancers: Array[GrooveDancer] = []
var curtains: Array[MeshInstance3D] = []
var bars: Array[MeshInstance3D] = []
var surfaces: Dictionary = {}
var music := AudioStreamPlayer.new()
var live := LiveMusic.new()
var picking := false
var using_demo := true
var song_status: Label3D
var track_title := "Demo instrumental"
var play_label: Label3D
var mode_label: Label3D
var aim_ring: MeshInstance3D
var camera: Camera3D
var controller: XRController3D
var beats: Array
var energies: Array
var ambient := false
var xr_active := false
var looking := false
var beat_position := 0.0
var motion := 0.0
var energy := 0.0
var hue := 0.76

func _ready() -> void:
	var cue_map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://audio/GrooveBeats.json"))
	beats = cue_map.beats
	energies = cue_map.energy
	make_view()
	make_room()
	music.stream = TRACK
	music.volume_db = -5
	add_child(music)
	live.connect_to(music)
	music.finished.connect(track_finished)
	if not OS.has_feature("android"):
		get_window().files_dropped.connect(files_dropped)
	music.play()
	if "--ambient" in OS.get_cmdline_user_args():
		toggle_mode()
	if "--capture" in OS.get_cmdline_user_args():
		capture()

func make_view() -> void:
	var xr := XRServer.find_interface("OpenXR")
	if OS.has_feature("android") and xr != null:
		xr_active = xr.is_initialized() or xr.initialize()
	if xr_active:
		get_viewport().use_xr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		var origin := XROrigin3D.new()
		origin.position = Vector3(0, 0, 0.45)
		add_child(origin)
		camera = XRCamera3D.new()
		origin.add_child(camera)
		for hand in ["left_hand", "right_hand"]:
			var remote := XRController3D.new()
			remote.tracker = hand
			origin.add_child(remote)
			if hand == "right_hand":
				controller = remote
			remote.button_pressed.connect(xr_pressed.bind(remote))
	else:
		camera = Camera3D.new()
		camera.fov = 70
		camera.position = Vector3(0, 1.50, 0.90)
		camera.rotation_degrees.x = -8
		add_child(camera)
	camera.near = 0.05
	camera.far = 30
	camera.current = true

func _process(delta: float) -> void:
	var playing := music.playing and not music.stream_paused
	var target_energy := 0.0
	if playing and not using_demo:
		live.sample(delta)
		beat_position = live.beat
		target_energy = live.energy
	elif playing:
		var time := clampf(music.get_playback_position() + AudioServer.get_time_since_last_mix()
			- AudioServer.get_output_latency(), 0.0, TRACK.get_length())
		var beat := maxi(0, beats.bsearch(time, false) - 1)
		var next := beat + 1
		var end: float = beats[next] if next < beats.size() else TRACK.get_length()
		var phase := clampf(inverse_lerp(beats[beat], end, time), 0.0, 1.0)
		beat_position = beat + phase
		target_energy = lerpf(energies[beat], energies[next % energies.size()], phase)
	var dance_amount := 1.0 if using_demo else smoothstep(0.025, 0.32, live.energy)
	motion = move_toward(motion, dance_amount if playing else 0.0, delta * 6.0)
	energy = lerpf(energy, target_energy, 1.0 - exp(-delta * 1.6))
	var color_speed := 0.0 if using_demo else live.bands.y * 0.035
	hue = fposmod(hue + delta * motion * (0.012 + energy * 0.018 + color_speed), 1.0)
	if not ambient:
		for dancer in dancers:
			dancer.pose(beat_position, motion)
	for i in curtains.size():
		var wave := 0.5 + sin(i * 0.32 - hue * TAU) * 0.5
		curtains[i].material_override.set_shader_parameter("tint", Color.from_hsv(fposmod(hue + wave * 0.13, 1.0),
			0.51, 0.55 + wave * 0.12 + energy * 0.06))
	for i in bars.size():
		var wave := 0.5 + sin(floorf(i / 2.0) * 0.46 - hue * TAU * 2.0) * 0.5
		var band := 0.0
		if not using_demo and playing:
			band = live.bands[mini(2, floori(float(i) / 17.0))]
		bars[i].scale.y = 0.12 + wave * (0.19 + energy * 0.22) + band * 0.22
		bars[i].material_override.set_shader_parameter("tint", Color.from_hsv(fposmod(hue + 0.18, 1.0), 0.34,
			0.57 + wave * 0.14 + energy * 0.10))
	if xr_active:
		update_reticle()
	elif not OS.has_feature("android"):
		move_desktop(delta)

func move_desktop(delta: float) -> void:
	var turn := float(Input.is_physical_key_pressed(KEY_LEFT)) - float(Input.is_physical_key_pressed(KEY_RIGHT))
	camera.rotation.y += turn * delta * 1.25
	var forward := float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
	var sideways := float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	var move := Basis(Vector3.UP, camera.rotation.y) * Vector3(sideways, 0, -forward)
	camera.position += move.normalized() * delta * 1.7
	camera.position.x = clampf(camera.position.x, -3.3, 3.3)
	camera.position.z = clampf(camera.position.z, -3.04, 3.05)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE: toggle_play()
			KEY_M: toggle_mode()
			KEY_L: choose_music()
			KEY_R: play_demo()
			KEY_ESCAPE: get_tree().quit()
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			looking = event.pressed
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if looking else Input.MOUSE_MODE_VISIBLE
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var from := camera.project_ray_origin(event.position)
			select_at(from, camera.project_ray_normal(event.position))
	if event is InputEventMouseMotion and looking:
		camera.rotation.y -= event.relative.x * 0.0035
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * 0.0035, -1.12, 1.12)
	if event is InputEventScreenTouch and event.pressed and not xr_active:
		select_at(camera.project_ray_origin(event.position), camera.project_ray_normal(event.position))

func xr_pressed(button: StringName, remote: XRController3D) -> void:
	match button:
		&"trigger_click", &"select_button":
			select_at(remote.global_position, -remote.global_basis.z)
		&"ax_button":
			toggle_play()
		&"by_button", &"menu_button":
			toggle_mode()

func hit_for(from: Vector3, direction: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(from, from + direction * 9.0, 2)
	return get_world_3d().direct_space_state.intersect_ray(ray)

func select_at(from: Vector3, direction: Vector3) -> void:
	var hit := hit_for(from, direction)
	if hit.is_empty():
		return
	if hit.collider.name == "Playback":
		toggle_play()
	elif hit.collider.name == "Mode":
		toggle_mode()
	elif hit.collider.name == "Music":
		choose_music()
	elif hit.collider.name == "Demo":
		play_demo()

func update_reticle() -> void:
	aim_ring.visible = false
	if controller == null or not controller.get_is_active():
		return
	var hit := hit_for(controller.global_position, -controller.global_basis.z)
	if not hit.is_empty():
		aim_ring.global_position = hit.position + hit.normal * 0.014
		aim_ring.visible = true

func toggle_play() -> void:
	if not music.playing:
		start_track(music.stream, track_title)
		return
	music.stream_paused = not music.stream_paused
	play_label.text = "Play" if music.stream_paused else "Pause"

func track_finished() -> void:
	play_label.text = "Replay"

func start_track(stream: AudioStream, title: String) -> void:
	music.stop()
	music.stream = stream
	music.stream_paused = false
	using_demo = stream == TRACK
	live.reset()
	beat_position = 0.0
	motion = 0.0
	energy = 0.0
	track_title = title.left(44)
	song_status.text = track_title
	play_label.text = "Pause"
	music.play()

func play_demo() -> void:
	start_track(TRACK, "Demo instrumental")

func choose_music() -> void:
	if picking:
		return
	picking = true
	if looking:
		looking = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var result := DisplayServer.file_dialog_show("Choose music", "", "", false,
		DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, PackedStringArray([LiveMusic.PICKER_FILTER]), picker_closed)
	if result != OK:
		picking = false
		song_status.text = "File picker unavailable" if OS.has_feature("android") else "Drop an audio file here"

func picker_closed(accepted: bool, paths: PackedStringArray, _filter: int) -> void:
	picking = false
	if accepted and not paths.is_empty():
		open_music(paths[0])

func files_dropped(paths: PackedStringArray) -> void:
	if not paths.is_empty():
		open_music(paths[0])

func open_music(path: String) -> void:
	var song := LiveMusic.read(path)
	if song.has("error"):
		song_status.text = song.error
		return
	start_track(song.stream, song.title)

func toggle_mode() -> void:
	ambient = not ambient
	dance_crew.visible = not ambient
	mode_label.text = "Ambient mode" if ambient else "Dance mode"

func capture() -> void:
	if ambient and not xr_active:
		camera.rotation_degrees.y = 27
	await get_tree().create_timer(1.4).timeout
	var image := get_viewport().get_texture().get_image()
	image.save_png("user://ambient.png" if ambient else "user://dance.png")
	get_tree().quit()

func make_room() -> void:
	part(self, "box", Vector3(0,-0.12,0.10), Vector3(8.4,0.22,8.3), INK)
	part(self, "box", Vector3(0,3.18,0.1), Vector3(8.4,0.18,8.3), WALL)
	for side: float in [-1.0, 1.0]:
		part(self, "box", Vector3(0,1.5,side*4), Vector3(8.4,3.18,0.17), WALL)
		part(self, "box", Vector3(side*4.04,1.5,0), Vector3(0.2,3.18,8.2), WALL)
		part(self, "box", Vector3(side*3.90,0.09,0), Vector3(0.07,0.13,7.9), TRIM)
		part(self, "box", Vector3(side*3.68,2.95,0), Vector3(0.06,0.03,7.35), Color("#b08ec9"))
		part(self, "box", Vector3(side*3.63,2.62,0.11), Vector3(0.09,0.08,4.75), STRAW)
		for i in 36:
			var fold := Vector3(side*(3.79 - 0.095*cos(i*2.1)), 1.38, -2.12+i*0.128)
			curtains.append(part(self, "cylinder", fold, Vector3(0.27,2.43,0.31), TRIM, true))
		for i in 14:
			var fold := Vector3(side*(1.87+i*0.145), 1.38, -3.86+0.055*cos(i*2.1))
			curtains.append(part(self, "cylinder", fold, Vector3(0.27,2.43,0.31), TRIM, true))
		for level in 2:
			part(self, "box", Vector3(side*2.82,1.03+level*0.63,-3.66), Vector3(1.57,0.10,0.59), TRIM)
		part(self, "box", Vector3(side*2.14,0.29,-2.03), Vector3(0.8,0.58,0.79), Color("#67506d"))
		part(self, "box", Vector3(side*2.14,0.60,-2.03), Vector3(0.94,0.1,0.89), Color("#a47799"))
		part(self, "box", Vector3(side*2.84,0.49,0.34), Vector3(1.1,0.17,1.41), Color("#a47197"))
		part(self, "box", Vector3(side*2.84,0.22,0.34), Vector3(0.95,0.42,1.25), TRIM)
		part(self, "cylinder", Vector3(side*3.2,0.2,2.33), Vector3(0.46,0.42,0.46), Color("#ad7286"))
		for i in 6:
			var leaf := part(self, "sphere", Vector3(side*3.2+(i-2.5)*0.07,0.51+i*0.073,2.33),
				Vector3(0.32,0.115,0.21), Color("#62a88c"))
			leaf.rotation_degrees = Vector3(i*9, i*32, (i-2.5)*17)
		part(self, "box", Vector3(side*1.36,0.43,3.36), Vector3(1.60,0.86,0.73), TRIM)
		part(self, "box", Vector3(side*1.36,0.88,3.36), Vector3(1.70,0.055,0.82), Color("#806598"))

	part(self, "box", Vector3(0,0.012,-1.63), Vector3(4.73,0.036,2.65), Color("#533a73"))
	part(self, "box", Vector3(0,0.034,-1.63), Vector3(4.55,0.016,2.46), Color("#684c89"))
	for i in 7:
		part(self, "box", Vector3(-1.77+i*0.59,0.046,-1.63), Vector3(0.024,0.009,2.11), Color("#7b639b"))
	part(self, "box", Vector3(0,0.40,-3.43), Vector3(2.28,0.77,0.60), TRIM)
	part(self, "box", Vector3(0,0.82,-3.43), Vector3(2.41,0.12,0.68), Color("#735987"))
	part(self, "box", Vector3(0,0.43,-3.125), Vector3(1.76,0.34,0.03), INK)
	for i in 16:
		part(self, "box", Vector3(-0.77+i*0.103,0.44,-3.103), Vector3(0.026,0.22,0.028), TRIM)
	part(self, "box", Vector3(0,2.38,-3.885), Vector3(3.41,1.05,0.067), INK)
	part(self, "box", Vector3(0,2.22,3.874), Vector3(3.41,0.83,0.067), INK)
	for i in 25:
		bars.append(part(self, "box", Vector3(-1.42+i*0.118,2.57,-3.82), Vector3(0.056,1.0,0.03), MINT, true))
		bars.append(part(self, "box", Vector3(-1.42+i*0.118,2.22,3.81), Vector3(0.056,1.0,0.03), MINT, true))

	label("SPATIAL GROOVE", Vector3(0,2.19,-3.82), 0.244, CREAM)
	part(self, "box", Vector3(0,1.185,-2.41), Vector3(2.59,0.465,0.09), INK)
	play_label = button("Playback", "Pause", Vector3(-0.93,1.24,-2.345), 0.48)
	mode_label = button("Mode", "Dance mode", Vector3(-0.30,1.24,-2.345), 0.70)
	button("Music", "My music", Vector3(0.42,1.24,-2.345), 0.64)
	button("Demo", "Demo", Vector3(1.01,1.24,-2.345), 0.44)
	song_status = label("Demo instrumental", Vector3(0,1.113,-2.352), 0.052, MINT)
	var controls := "Trigger to select  /  A to pause  /  B to switch mode" if xr_active else "WASD to move  /  Right-drag to look  /  L for music  /  M for mode"
	label(controls, Vector3(0,1.022,-2.352), 0.040, CREAM)

	dance_crew = joint(self, Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			add_dancer(Vector3(side*(0.46+i*0.38),0.052,-0.93-(i%2)*0.53), 0.90, side*14)
		for i in 2:
			add_dancer(Vector3(side*(2.57+i*0.45),1.08,-3.47), 0.78, side*-19)
			add_dancer(Vector3(side*(2.59+i*0.45),1.71,-3.47), 0.72, side*-19)
			add_dancer(Vector3(side*(2.68+i*0.32),0.575,0.1+i*0.40), 0.83, side*-61)
			add_dancer(Vector3(side*(1.05+i*0.53),0.908,3.30), 0.92, 180)
		add_dancer(Vector3(side*0.97,0.88,-3.36), 0.90, side*-10)
		add_dancer(Vector3(side*2.12,0.65,-1.99), 0.94, side*-24)
	aim_ring = part(self, "sphere", Vector3.ZERO, Vector3.ONE*0.028, MINT)
	aim_ring.hide()

func add_dancer(at: Vector3, size: float, facing: float) -> void:
	var dancer := GrooveDancer.new()
	dance_crew.add_child(dancer)
	dancer.position = at
	dancer.scale = Vector3.ONE * size
	dancer.rotation_degrees.y = facing
	dancer.assemble(self, CAST[dancers.size() % CAST.size()], dancers.size())
	dancers.append(dancer)

func button(id: String, caption: String, at: Vector3, width: float) -> Label3D:
	part(self, "box", at, Vector3(width,0.139,0.055), TRIM)
	var collider := StaticBody3D.new()
	collider.name = id
	collider.position = at
	collider.collision_layer = 2
	add_child(collider)
	var hit := CollisionShape3D.new()
	hit.shape = BoxShape3D.new()
	hit.shape.size = Vector3(width,0.159,0.072)
	collider.add_child(hit)
	return label(caption, at + Vector3(0,0,0.034), 0.077, CREAM)

func label(value: String, at: Vector3, size: float, tint: Color) -> Label3D:
	var text := Label3D.new()
	text.text = value
	text.font_size = 72
	text.pixel_size = size / 72.0
	text.modulate = tint
	text.outline_size = 0
	text.position = at
	add_child(text)
	return text

func joint(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	return node

func part(parent: Node3D, shape: String, at: Vector3, size: Vector3, tint: Color, animated := false) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	match shape:
		"box":
			piece.mesh = BoxMesh.new()
			piece.mesh.size = Vector3.ONE
		"cylinder":
			piece.mesh = CylinderMesh.new()
			piece.mesh.top_radius = 0.5
			piece.mesh.bottom_radius = 0.5
			piece.mesh.height = 1
			piece.mesh.radial_segments = 14
			piece.mesh.rings = 1
		_:
			var round_mesh := SphereMesh.new()
			round_mesh.radial_segments = 14
			round_mesh.rings = 7
			round_mesh.radius = 0.5
			round_mesh.height = 1
			piece.mesh = round_mesh
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.position = at
	piece.scale = size
	if animated or not surfaces.has(tint):
		var material := ShaderMaterial.new()
		material.shader = preload("res://soft_surface.gdshader")
		material.set_shader_parameter("tint", tint)
		if animated:
			piece.material_override = material
		else:
			surfaces[tint] = material
	if not animated:
		piece.material_override = surfaces[tint]
	parent.add_child(piece)
	return piece





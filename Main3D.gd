extends Node3D

const MiniMap3D = preload("res://MiniMap3D.gd")

enum GameState { MENU, PLAYING, WIN, CAUGHT }

const MAZE_W = 11
const MAZE_H = 8
const CELL_SIZE = 3.2
const WALL_HEIGHT = 2.8

# colors
const COL_FLOOR := Color(0.12, 0.14, 0.18)
const COL_WALL := Color(0.28, 0.32, 0.38)
const COL_PLAYER := Color(0.2, 0.7, 1.0)
const COL_PLAYER_GLOW := Color(0.3, 0.8, 1.0)
const COL_TREASURE := Color(1.0, 0.75, 0.2)
const COL_TREASURE_GLOW := Color(1.0, 0.85, 0.4)
const COL_EXIT := Color(0.2, 0.95, 0.55)
const COL_EXIT_GLOW := Color(0.3, 1.0, 0.7)
const COL_GUARD := Color(0.9, 0.25, 0.2)
const COL_GUARD_GLOW := Color(1.0, 0.35, 0.25)
const COL_WARNING_RISE := Color(0.95, 0.45, 0.15)
const COL_WARNING_FALL := Color(0.25, 0.85, 0.45)

# player
const PLAYER_SPEED := 9.0
const PLAYER_RADIUS := 0.55
const SMOKE_START := 3
const SMOKE_RADIUS := 6.5
const SMOKE_STUN := 3.0
const SMOKE_DURATION := 7.0
const ASSASSIN_RANGE := 2.4
const ASSASSIN_BACK_DOT := 0.75

# guards
const GUARD_SPEED := 2.6
const GUARD_CHASE_SPEED := 4.2
const GUARD_VIEW_RANGE := 6.0
const GUARD_VIEW_HALF := 0.48
const GUARD_CATCH_DIST := 0.9
const GUARD_PATROL_RADIUS := 6.0
const GUARD_PATH_REFRESH := 0.25
const DETECT_RATE := 1.15
const CALM_RATE := 0.85
const TRACK_PULSE_NORMAL := 5.0
const TRACK_PULSE_ALERT := 2.5
const STONE_SPEED := 16.0
const STONE_ATTRACT_RADIUS := 6.0
const REINFORCE_INTERVAL := 7.0
const REINFORCE_MAX := 4
const SHIFT_PATTERN_WAVE := 0
const SHIFT_PATTERN_SPIRAL := 1
const SHIFT_PATTERN_CAT := 2
const SHIFT_PATTERN_CA := 3

# settings
var setting_shift_from_start := false
var setting_guard_count := 3
var setting_shift_changes := 8
var setting_shift_interval := 1.5
var setting_shift_pattern := 0
var shift_field := []
var ca_grid := []
var ca_prev := []

# game state
var state = GameState.MENU
var maze = []
var maze_w = 0
var maze_h = 0
var player_cell = Vector2i(1, 1)
var treasure_cell = Vector2i(1, 1)
var exit_cell = Vector2i(1, 1)
var has_treasure = false
var detection := 0.0
var shift_timer := 0.0
var shift_count := 0
var shift_warning := false
var next_shift = {"open": [], "close": []}
var origin = Vector3.ZERO
var player_velocity = Vector3.ZERO
var smoke_charges := SMOKE_START
var smokes := []
var effects := []
var guards := []
var tracking_timer := 0.0
var stones := []
var reinforce_timer := 0.0
var reinforcements_spawned := 0
var player_facing := Vector3(0, 0, 1)
var music_normal: AudioStreamPlayer
var music_alarm: AudioStreamPlayer

# nodes
var camera: Camera3D
var world_env: WorldEnvironment
var floor_mesh: MeshInstance3D
var walls_container: Node3D
var player_node: Node3D
var treasure_node: Node3D
var exit_node: Node3D
var warning_markers = []
var anim_walls = {}

# ui
var ui_layer: CanvasLayer
var title_label: Label
var hint_label: Label
var status_label: Label
var det_fill: ColorRect
var minimap: MiniMap3D
var settings_panel: PanelContainer
var settings_box: VBoxContainer
var cb_shift_start: CheckBox
var spin_guards: SpinBox
var spin_changes: SpinBox
var spin_interval: SpinBox


func _ready():
	randomize()
	_build_world()
	_build_ui()
	_build_audio()
	_play_music()
	generate_maze()
	state = GameState.MENU
	set_process(true)

func _build_world():
	world_env = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.06, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.3, 0.38)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_strength = 1.2
	env.glow_bloom = 0.15
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.1, 0.14)
	env.fog_density = 0.015
	world_env.environment = env
	add_child(world_env)

	var main_light = DirectionalLight3D.new()
	main_light.rotation_degrees = Vector3(-60, -30, 0)
	main_light.light_energy = 0.5
	main_light.light_color = Color(0.85, 0.9, 1.0)
	main_light.shadow_enabled = true
	add_child(main_light)

	var fill_light = DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(-45, 120, 0)
	fill_light.light_energy = 0.3
	fill_light.light_color = Color(0.6, 0.7, 0.9)
	add_child(fill_light)

	camera = Camera3D.new()
	camera.position = Vector3(0, 60, 0)
	camera.rotation_degrees = Vector3(-90, 0, 0)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 55
	camera.current = true
	add_child(camera)

	walls_container = Node3D.new()
	walls_container.name = "Walls"
	add_child(walls_container)


func _build_ui():
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	title_label = Label.new()
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 64)
	title_label.add_theme_color_override("font_color", Color(0.3, 0.85, 1.0))
	title_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title_label.position = Vector2(-400, 60)
	title_label.size = Vector2(800, 100)
	ui_layer.add_child(title_label)

	hint_label = Label.new()
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.add_theme_font_size_override("font_size", 20)
	hint_label.add_theme_color_override("font_color", Color(0.85, 0.9, 0.95))
	hint_label.set_anchors_preset(Control.PRESET_CENTER)
	hint_label.position = Vector2(-520, -90)
	hint_label.size = Vector2(760, 300)
	ui_layer.add_child(hint_label)

	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 18)
	status_label.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	status_label.position = Vector2(24, 18)
	ui_layer.add_child(status_label)

	# detection bar
	var det_bg = ColorRect.new()
	det_bg.color = Color(0.1, 0.1, 0.12, 0.9)
	det_bg.position = Vector2(24, 54)
	det_bg.size = Vector2(170, 14)
	ui_layer.add_child(det_bg)

	det_fill = ColorRect.new()
	det_fill.color = Color(1.0, 0.55, 0.2, 0.95)
	det_fill.position = Vector2(26, 56)
	det_fill.size = Vector2(0, 10)
	ui_layer.add_child(det_fill)

	minimap = MiniMap3D.new()
	minimap.position = Vector2(1060, 20)
	ui_layer.add_child(minimap)

	_build_settings_panel()


func _build_settings_panel():
	settings_panel = PanelContainer.new()
	settings_panel.position = Vector2(850, 210)
	settings_panel.size = Vector2(400, 400)
	ui_layer.add_child(settings_panel)

	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.09, 0.12, 0.94)
	style.border_color = Color(0.3, 0.7, 1.0, 0.7)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	settings_panel.add_theme_stylebox_override("panel", style)
	settings_panel.z_index = 100

	settings_box = VBoxContainer.new()
	settings_box.add_theme_constant_override("separation", 12)
	settings_panel.add_child(settings_box)

	var head = Label.new()
	head.text = "设置 SETTINGS"
	head.add_theme_font_size_override("font_size", 24)
	head.add_theme_color_override("font_color", Color(0.4, 0.85, 1.0))
	settings_box.add_child(head)

	cb_shift_start = CheckBox.new()
	cb_shift_start.text = "开局墙体即变化 (Shift from start)"
	cb_shift_start.button_pressed = setting_shift_from_start
	cb_shift_start.toggled.connect(_on_shift_start_toggled)
	settings_box.add_child(cb_shift_start)

	settings_box.add_child(_make_spin_row("守卫数量 Guards", 0, 8, 1, setting_guard_count, _on_guard_count_changed))
	settings_box.add_child(_make_spin_row("每次变化墙数 Walls", 2, 20, 2, setting_shift_changes, _on_changes_changed))
	settings_box.add_child(_make_spin_row("变化间隔(秒) Interval", 0.5, 6.0, 0.1, setting_shift_interval, _on_interval_changed))
	settings_box.add_child(_make_option_row("变换图案 Pattern", _pattern_option_names(), setting_shift_pattern, _on_pattern_changed))

	var note = Label.new()
	note.text = "Q 烟雾弹 | F 背后刺杀\\nEsc 返回菜单"
	note.add_theme_font_size_override("font_size", 15)
	note.add_theme_color_override("font_color", Color(0.65, 0.7, 0.78))
	settings_box.add_child(note)

	
func _make_spin_row(text: String, min_v: float, max_v: float, step_v: float, value: float, cb: Callable) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var lab = Label.new()
	lab.text = text
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lab)
	var spin = SpinBox.new()
	spin.min_value = min_v
	spin.max_value = max_v
	spin.step = step_v
	spin.value = value
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin.value_changed.connect(cb)
	row.add_child(spin)
	return row


func _pattern_option_names() -> Array:
	var opts := []
	opts.append("波浪 Wave")
	opts.append("螺旋 Spiral")
	opts.append("猫映射 Cat map")
	opts.append("元胞 CA")
	return opts


func _make_option_row(text: String, options: Array, selected: int, cb: Callable) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var lab = Label.new()
	lab.text = text
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lab)
	var opt = OptionButton.new()
	for item in options:
		opt.add_item(item)
	opt.selected = selected
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.item_selected.connect(cb)
	row.add_child(opt)
	return row


func _on_shift_start_toggled(on: bool):
	setting_shift_from_start = on
	if state == GameState.PLAYING:
		shift_timer = 0.0


func _on_guard_count_changed(v: float):
	setting_guard_count = int(v)


func _on_changes_changed(v: float):
	setting_shift_changes = int(v)


func _on_interval_changed(v: float):
	setting_shift_interval = v

func _on_pattern_changed(index: int):
	setting_shift_pattern = index

func generate_maze():
	maze_w = MAZE_W * 2 + 1
	maze_h = MAZE_H * 2 + 1
	maze.clear()
	for y in range(maze_h):
		var row = []
		for x in range(maze_w):
			row.append(true)
		maze.append(row)

	var stack = [Vector2i(1, 1)]
	maze[1][1] = false
	var dirs = [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]

	while stack.size() > 0:
		var current = stack[-1]
		var neighbors = []
		for d in dirs:
			var nx = current.x + d.x
			var ny = current.y + d.y
			if nx > 0 and ny > 0 and nx < maze_w - 1 and ny < maze_h - 1 and maze[ny][nx]:
				neighbors.append(Vector2i(nx, ny))
		if neighbors.size() == 0:
			stack.pop_back()
		else:
			var next_cell = neighbors[randi() % neighbors.size()]
			maze[next_cell.y][next_cell.x] = false
			maze[int((current.y + next_cell.y) / 2)][int((current.x + next_cell.x) / 2)] = false
			stack.append(next_cell)

	for i in range(int(MAZE_W * MAZE_H * 0.3)):
		var x = 2 + randi() % (maze_w - 4)
		var y = 2 + randi() % (maze_h - 4)
		if maze[y][x]:
			var h = not maze[y][x - 1] and not maze[y][x + 1]
			var v = not maze[y - 1][x] and not maze[y + 1][x]
			if h or v:
				maze[y][x] = false

	exit_cell = Vector2i(1, 1)
	treasure_cell = Vector2i(maze_w - 2, maze_h - 2)
	maze[treasure_cell.y][treasure_cell.x] = false
	player_cell = Vector2i(1, 1)
	has_treasure = false
	detection = 0.0
	shift_timer = 0.0
	shift_count = 0
	shift_warning = false
	next_shift = {"open": [], "close": []}
	player_velocity = Vector3.ZERO
	smoke_charges = SMOKE_START
	tracking_timer = 0.0

	for s in smokes:
		if is_instance_valid(s.node):
			s.node.queue_free()
	smokes.clear()
	for e in effects:
		if is_instance_valid(e.node):
			e.node.queue_free()
	effects.clear()

	origin = Vector3(-maze_w * CELL_SIZE / 2.0, 0, -maze_h * CELL_SIZE / 2.0)

	for key in anim_walls.keys():
		if is_instance_valid(anim_walls[key].node):
			anim_walls[key].node.queue_free()
	anim_walls.clear()

	_build_floor()
	_build_walls()
	_build_player()
	_build_treasure()
	_build_exit()
	_spawn_guards(setting_guard_count)

	if minimap:
		minimap.update_maze(maze, maze_w, maze_h)
		minimap.player_cell = player_cell
		minimap.treasure_cell = treasure_cell
		minimap.exit_cell = exit_cell
		minimap.has_treasure = has_treasure

	state = GameState.PLAYING


func _cell_center(cell: Vector2i) -> Vector3:
	return origin + Vector3((cell.x + 0.5) * CELL_SIZE, 0, (cell.y + 0.5) * CELL_SIZE)


func _pos_to_cell(pos: Vector3) -> Vector2i:
	var rel = pos - origin
	return Vector2i(int(floor(rel.x / CELL_SIZE)), int(floor(rel.z / CELL_SIZE)))


func _build_floor():
	if floor_mesh:
		floor_mesh.queue_free()
	floor_mesh = MeshInstance3D.new()
	var plane = PlaneMesh.new()
	plane.size = Vector2(maze_w * CELL_SIZE, maze_h * CELL_SIZE)
	floor_mesh.mesh = plane
	var mat = StandardMaterial3D.new()
	mat.albedo_color = COL_FLOOR
	mat.metallic = 0.1
	mat.roughness = 0.9
	floor_mesh.material_override = mat
	floor_mesh.position = Vector3(0, -0.1, 0)
	add_child(floor_mesh)


func _wall_material() -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	mat.albedo_color = COL_WALL
	mat.metallic = 0.3
	mat.roughness = 0.7
	return mat


func _build_walls():
	for child in walls_container.get_children():
		child.queue_free()
	var mat = _wall_material()
	for y in range(maze_h):
		for x in range(maze_w):
			if maze[y][x]:
				if anim_walls.has(Vector2i(x, y)):
					continue
				var wall = MeshInstance3D.new()
				var box = BoxMesh.new()
				box.size = Vector3(CELL_SIZE, WALL_HEIGHT, CELL_SIZE)
				wall.mesh = box
				wall.material_override = mat
				wall.position = _cell_center(Vector2i(x, y))
				wall.position.y = WALL_HEIGHT / 2.0
				walls_container.add_child(wall)


func _build_player():
	if player_node:
		player_node.queue_free()
	player_node = Node3D.new()
	player_node.name = "Player"

	# torso
	var torso = MeshInstance3D.new()
	var torso_mesh = BoxMesh.new()
	torso_mesh.size = Vector3(0.62, 0.75, 0.42)
	torso.mesh = torso_mesh
	var torso_mat = StandardMaterial3D.new()
	torso_mat.albedo_color = COL_PLAYER
	torso_mat.emission_enabled = true
	torso_mat.emission = COL_PLAYER_GLOW
	torso_mat.emission_energy_multiplier = 1.2
	torso.material_override = torso_mat
	torso.position.y = 0.55
	player_node.add_child(torso)

	# head
	var head = MeshInstance3D.new()
	var head_mesh = SphereMesh.new()
	head_mesh.radius = 0.28
	head_mesh.height = 0.56
	head.mesh = head_mesh
	var head_mat = StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.95, 0.85, 0.75)
	head_mat.emission_enabled = true
	head_mat.emission = Color(0.4, 0.5, 0.7)
	head_mat.emission_energy_multiplier = 0.6
	head.material_override = head_mat
	head.position.y = 1.15
	player_node.add_child(head)

	# backpack
	var pack = MeshInstance3D.new()
	var pack_mesh = BoxMesh.new()
	pack_mesh.size = Vector3(0.35, 0.5, 0.2)
	pack.mesh = pack_mesh
	var pack_mat = StandardMaterial3D.new()
	pack_mat.albedo_color = Color(0.1, 0.3, 0.55)
	pack_mat.emission_enabled = true
	pack_mat.emission = Color(0.1, 0.4, 0.7)
	pack.material_override = pack_mat
	pack.position = Vector3(0, 0.6, -0.32)
	player_node.add_child(pack)

	# front indicator (white cone)
	var face = MeshInstance3D.new()
	var face_cone = CylinderMesh.new()
	face_cone.top_radius = 0.0
	face_cone.bottom_radius = 0.2
	face_cone.height = 0.45
	face.mesh = face_cone
	var face_mat = StandardMaterial3D.new()
	face_mat.albedo_color = Color(0.95, 0.95, 1.0)
	face_mat.emission_enabled = true
	face_mat.emission = Color(0.8, 0.85, 1.0)
	face.material_override = face_mat
	face.position = Vector3(0, 0.7, 0.55)
	player_node.add_child(face)

	var light = OmniLight3D.new()
	light.light_color = COL_PLAYER_GLOW
	light.light_energy = 2.0
	light.omni_range = 8.0
	light.omni_attenuation = 1.5
	light.position.y = 1.5
	player_node.add_child(light)

	player_node.position = _cell_center(player_cell)
	add_child(player_node)

func _build_treasure():
	if treasure_node:
		treasure_node.queue_free()
	treasure_node = Node3D.new()
	treasure_node.name = "Treasure"

	var gem = MeshInstance3D.new()
	var prism = PrismMesh.new()
	prism.size = Vector3(0.8, 1.0, 0.8)
	gem.mesh = prism
	var gem_mat = StandardMaterial3D.new()
	gem_mat.albedo_color = COL_TREASURE
	gem_mat.metallic = 0.9
	gem_mat.roughness = 0.1
	gem_mat.emission_enabled = true
	gem_mat.emission = COL_TREASURE_GLOW
	gem_mat.emission_energy_multiplier = 2.5
	gem.material_override = gem_mat
	gem.position.y = 0.8
	treasure_node.add_child(gem)

	var light = OmniLight3D.new()
	light.light_color = COL_TREASURE_GLOW
	light.light_energy = 3.0
	light.omni_range = 10.0
	light.omni_attenuation = 1.2
	light.position.y = 1.5
	treasure_node.add_child(light)

	treasure_node.position = _cell_center(treasure_cell)
	add_child(treasure_node)


func _build_exit():
	if exit_node:
		exit_node.queue_free()
	exit_node = Node3D.new()
	exit_node.name = "Exit"

	var frame = MeshInstance3D.new()
	var box = BoxMesh.new()
	box.size = Vector3(CELL_SIZE * 0.9, 2.5, CELL_SIZE * 0.9)
	frame.mesh = box
	var frame_mat = StandardMaterial3D.new()
	frame_mat.albedo_color = COL_EXIT
	frame_mat.emission_enabled = true
	frame_mat.emission = COL_EXIT_GLOW
	frame_mat.emission_energy_multiplier = 2.0
	frame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	frame_mat.albedo_color.a = 0.7
	frame.material_override = frame_mat
	frame.position.y = 1.25
	exit_node.add_child(frame)

	var light = OmniLight3D.new()
	light.light_color = COL_EXIT_GLOW
	light.light_energy = 2.5
	light.omni_range = 8.0
	light.omni_attenuation = 1.3
	light.position.y = 2.0
	exit_node.add_child(light)

	exit_node.position = _cell_center(exit_cell)
	add_child(exit_node)


func _spawn_guards(count: int):
	for guard in guards:
		if is_instance_valid(guard.node):
			guard.node.queue_free()
	guards.clear()
	for i in range(count):
		_add_guard()


func _add_guard():
	var guard_node = Node3D.new()
	guard_node.name = "Guard" + str(guards.size())

	# torso
	var torso = MeshInstance3D.new()
	var torso_mesh = BoxMesh.new()
	torso_mesh.size = Vector3(0.7, 0.85, 0.5)
	torso.mesh = torso_mesh
	var torso_mat = StandardMaterial3D.new()
	torso_mat.albedo_color = COL_GUARD
	torso_mat.emission_enabled = true
	torso_mat.emission = COL_GUARD_GLOW
	torso_mat.emission_energy_multiplier = 1.1
	torso.material_override = torso_mat
	torso.position.y = 0.55
	guard_node.add_child(torso)

	# shoulder pads
	var pads = MeshInstance3D.new()
	var pads_mesh = BoxMesh.new()
	pads_mesh.size = Vector3(0.9, 0.18, 0.55)
	pads.mesh = pads_mesh
	var pads_mat = StandardMaterial3D.new()
	pads_mat.albedo_color = Color(0.6, 0.12, 0.1)
	pads_mat.emission_enabled = true
	pads_mat.emission = Color(0.9, 0.2, 0.15)
	pads.material_override = pads_mat
	pads.position.y = 0.95
	guard_node.add_child(pads)

	# head
	var head = MeshInstance3D.new()
	var head_mesh = SphereMesh.new()
	head_mesh.radius = 0.27
	head_mesh.height = 0.54
	head.mesh = head_mesh
	var head_mat = StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.5, 0.15, 0.12)
	head_mat.emission_enabled = true
	head_mat.emission = Color(0.8, 0.25, 0.2)
	head.material_override = head_mat
	head.position.y = 1.25
	guard_node.add_child(head)

	# helmet
	var helm = MeshInstance3D.new()
	var helm_mesh = CylinderMesh.new()
	helm_mesh.top_radius = 0.12
	helm_mesh.bottom_radius = 0.34
	helm_mesh.height = 0.4
	helm.mesh = helm_mesh
	var helm_mat = StandardMaterial3D.new()
	helm_mat.albedo_color = Color(0.85, 0.2, 0.15)
	helm_mat.emission_enabled = true
	helm_mat.emission = COL_GUARD_GLOW
	helm.material_override = helm_mat
	helm.position.y = 1.5
	guard_node.add_child(helm)

	# front indicator (yellow cone)
	var face = MeshInstance3D.new()
	var face_cone = CylinderMesh.new()
	face_cone.top_radius = 0.0
	face_cone.bottom_radius = 0.24
	face_cone.height = 0.5
	face.mesh = face_cone
	var face_mat = StandardMaterial3D.new()
	face_mat.albedo_color = Color(1.0, 0.9, 0.4)
	face_mat.emission_enabled = true
	face_mat.emission = Color(1.0, 0.8, 0.3)
	face.material_override = face_mat
	face.position = Vector3(0, 0.8, 0.65)
	guard_node.add_child(face)

	var light = OmniLight3D.new()
	light.light_color = COL_GUARD_GLOW
	light.light_energy = 1.5
	light.omni_range = 6.0
	light.position.y = 1.5
	guard_node.add_child(light)

	var cone = _make_vision_cone()
	guard_node.add_child(cone)

	var guard_cell = _pick_guard_spawn_cell()
	guard_node.position = _cell_center(guard_cell)
	add_child(guard_node)

	var facing = Vector3(randf() * 2.0 - 1.0, 0, randf() * 2.0 - 1.0).normalized()
	guard_node.rotation.y = atan2(facing.x, facing.z)

	guards.append({
		"node": guard_node,
		"cone": cone,
		"cell": guard_cell,
		"target_cell": guard_cell,
		"path": [],
		"state": "patrol",
		"facing": facing,
		"speed_mult": 1.0,
		"stun_timer": 0.0,
		"alive": true,
		"excitement": 0.0,
		"home_cell": guard_cell,
		"patrol_radius": GUARD_PATROL_RADIUS,
		"patrol_index": 0,
		"path_timer": 0.0
	})
	var g = guards[guards.size() - 1]
	g.target_cell = _patrol_target_for(g)


func _make_vision_cone() -> MeshInstance3D:
	var cone = MeshInstance3D.new()
	var im = ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var half = GUARD_VIEW_HALF
	var segs = 10
	for i in range(segs):
		var a1 = -half + (half * 2.0 * float(i) / float(segs))
		var a2 = -half + (half * 2.0 * float(i + 1) / float(segs))
		im.surface_add_vertex(Vector3(0, 0, 0))
		im.surface_add_vertex(Vector3(sin(a1) * GUARD_VIEW_RANGE, 0, cos(a1) * GUARD_VIEW_RANGE))
		im.surface_add_vertex(Vector3(sin(a2) * GUARD_VIEW_RANGE, 0, cos(a2) * GUARD_VIEW_RANGE))
	im.surface_end()

	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.8, 0.25, 0.22)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	cone.mesh = im
	cone.material_override = mat
	cone.position.y = 0.08
	return cone


func _random_open_cell(avoid_player: bool, min_player_dist: float = 0.0) -> Vector2i:
	for attempt in range(150):
		var x = 2 + randi() % (maze_w - 4)
		var y = 2 + randi() % (maze_h - 4)
		var cell = Vector2i(x, y)
		if is_wall(x, y):
			continue
		if cell == exit_cell or cell == treasure_cell:
			continue
		if avoid_player and (cell == player_cell or float(player_cell.distance_to(cell)) < min_player_dist):
			continue
		var ok = true
		for g in guards:
			if g.cell.distance_to(cell) < 6:
				ok = false
				break
		if ok:
			return cell
	return Vector2i(int(maze_w / 2), int(maze_h / 2))


func _pick_guard_spawn_cell() -> Vector2i:
	var candidates := []
	for attempt in range(360):
		var x = 2 + randi() % (maze_w - 4)
		var y = 2 + randi() % (maze_h - 4)
		var cell = Vector2i(x, y)
		if is_wall(x, y) or cell == exit_cell or cell == treasure_cell or cell == player_cell:
			continue
		if float(player_cell.distance_to(cell)) < 7.0:
			continue
		var closest = 100000.0
		for g in guards:
			closest = minf(closest, float(g.cell.distance_to(cell)))
		if closest < 6.0:
			continue
		candidates.append([cell, closest])
	if candidates.is_empty():
		return _random_open_cell(true, 7.0)
	candidates.sort_custom(func(a, b): return a[1] > b[1])
	var top = mini(3, candidates.size())
	var picked = candidates[randi() % top][0]
	return picked


func _nearest_open_cell(origin: Vector2i) -> Vector2i:
	origin.x = clampi(origin.x, 0, maze_w - 1)
	origin.y = clampi(origin.y, 0, maze_h - 1)
	if not is_wall(origin.x, origin.y):
		return origin
	var seen := {origin: true}
	var queue := [origin]
	while queue.size() > 0:
		var cur = queue.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb = cur + d
			if nb.x < 0 or nb.y < 0 or nb.x >= maze_w or nb.y >= maze_h:
				continue
			if seen.has(nb):
				continue
			if is_wall(nb.x, nb.y):
				seen[nb] = true
				queue.append(nb)
			else:
				return nb
	return origin


func _patrol_target_for(guard) -> Vector2i:
	var radius = maxi(2, int(round(guard.patrol_radius)))
	var idx = int(guard.patrol_index)
	var angle = TAU * float(idx) / 8.0
	var off = Vector2i(int(round(cos(angle) * radius)), int(round(sin(angle) * radius)))
	var target = guard.home_cell + off
	target.x = clampi(target.x, 0, maze_w - 1)
	target.y = clampi(target.y, 0, maze_h - 1)
	return _nearest_open_cell(target)


func is_wall(x, y):
	if x < 0 or y < 0 or x >= maze_w or y >= maze_h:
		return true
	return maze[y][x]


func _find_path(from_cell: Vector2i, to_cell: Vector2i) -> Array:
	if from_cell == to_cell or is_wall(to_cell.x, to_cell.y):
		return []
	var came_from = {from_cell: from_cell}
	var queue = [from_cell]
	var head = 0
	while head < queue.size():
		var cur = queue[head]
		head += 1
		if cur == to_cell:
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb = cur + d
			if came_from.has(nb) or is_wall(nb.x, nb.y):
				continue
			came_from[nb] = cur
			queue.append(nb)
	if not came_from.has(to_cell):
		return []
	var path = []
	var cur = to_cell
	while cur != from_cell:
		path.push_front(cur)
		cur = came_from[cur]
	return path


func get_protected():
	var protected = {exit_cell: true, treasure_cell: true, player_cell: true}
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n = player_cell + d
		if not is_wall(n.x, n.y):
			protected[n] = true
	for guard in guards:
		if guard.alive:
			protected[guard.cell] = true
	return protected


func check_connected(protected):
	var target = exit_cell if has_treasure else treasure_cell
	var visited = {target: true}
	var queue = [target]
	var idx = 0
	while idx < queue.size():
		var current = queue[idx]
		idx += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n = current + d
			if visited.has(n) or is_wall(n.x, n.y):
				continue
			visited[n] = true
			queue.append(n)
	for p in protected:
		if is_wall(p.x, p.y) or not visited.has(p):
			return false
	return true

func _compute_shift_field():
	if setting_shift_pattern == SHIFT_PATTERN_CA:
		_advance_ca()
	shift_field = []
	for r in range(maze_h):
		var row := []
		for c in range(maze_w):
			row.append(_shift_field_value(c, r))
		shift_field.append(row)


func _shift_field_value(c: int, r: int) -> float:
	var t := float(shift_count)
	match setting_shift_pattern:
		SHIFT_PATTERN_SPIRAL:
			# golden spiral: concentric golden-angle sweep
			var cx := float(maze_w) / 2.0
			var cy := float(maze_h) / 2.0
			var dx := float(c) - cx
			var dy := float(r) - cy
			var ang := atan2(dy, dx)
			var rad := sqrt(dx * dx + dy * dy)
			return sin(ang * 3.0 + rad * 0.8 - t * 1.2)
		SHIFT_PATTERN_CAT:
			# Arnold cat map: deterministic chaotic, periodic
			var m := maxi(maze_w, maze_h)
			var x := c % m
			var y := r % m
			var iters := shift_count % 10
			for i in range(iters):
				var nx := (2 * x + y) % m
				var ny := (x + y) % m
				x = nx
				y = ny
			return sin(TAU * float(x) / float(m)) + cos(TAU * float(y) / float(m))
		SHIFT_PATTERN_CA:
			return 1.0 if int(ca_grid[r][c]) == 1 else -1.0
		_:
			return sin(0.7 * float(c) + 0.55 * float(r) - t * 1.1)


func _init_ca():
	ca_grid = []
	ca_prev = []
	for r in range(maze_h):
		var row := []
		var prow := []
		for c in range(maze_w):
			row.append(1 if ((c * 5 + r * 3) % 4 == 0) else 0)
			prow.append(0)
		ca_grid.append(row)
		ca_prev.append(prow)


func _advance_ca():
	if ca_grid.size() != maze_h:
		_init_ca()
	var nxt := []
	for r in range(maze_h):
		var row := []
		for c in range(maze_w):
			var cnt := 0
			for dr in [-1, 0, 1]:
				for dc in [-1, 0, 1]:
					if dr == 0 and dc == 0:
						continue
					var rr = r + dr
					var cc = c + dc
					if rr >= 0 and rr < maze_h and cc >= 0 and cc < maze_w:
						cnt += int(ca_grid[rr][cc])
			var b := 1 if (cnt == 2 or cnt == 3 or cnt == 5) else 0
			row.append(b ^ int(ca_prev[r][c]))
		nxt.append(row)
	ca_prev = ca_grid
	ca_grid = nxt


func plan_shift():
	var protected = get_protected()
	var walls = []
	var floors = []
	for y in range(1, maze_h - 1):
		for x in range(1, maze_w - 1):
			var cell = Vector2i(x, y)
			if protected.has(cell):
				continue
			if maze[y][x]:
				walls.append(cell)
			else:
				floors.append(cell)

	var t = shift_count * 1.1
	walls.sort_custom(func(a, b):
		return sin(0.7 * a.x + 0.55 * a.y - t) > sin(0.7 * b.x + 0.55 * b.y - t)
	)
	floors.sort_custom(func(a, b):
		return sin(0.7 * a.x + 0.55 * a.y - t) < sin(0.7 * b.x + 0.55 * b.y - t)
	)

	var per = maxi(1, setting_shift_changes / 2)
	var to_open = []
	var to_close = []
	var open_count = mini(per, walls.size())
	for i in range(open_count):
		to_open.append(walls[i])

	var close_count = per
	for cell in floors:
		if close_count <= 0:
			break
		maze[cell.y][cell.x] = true
		if check_connected(protected):
			to_close.append(cell)
			close_count -= 1
		else:
			maze[cell.y][cell.x] = false

	for c in to_open:
		maze[c.y][c.x] = true
	for c in to_close:
		maze[c.y][c.x] = false

	return {"open": to_open, "close": to_close}


func do_shift():
	var protected = get_protected()

	for marker in warning_markers:
		if is_instance_valid(marker):
			marker.queue_free()
	warning_markers.clear()

	for c in next_shift["open"]:
		if is_wall(c.x, c.y):
			maze[c.y][c.x] = false
			_start_wall_anim(c, false)

	for c in next_shift["close"]:
		if protected.has(c) or is_wall(c.x, c.y):
			continue
		maze[c.y][c.x] = true
		if check_connected(protected):
			_start_wall_anim(c, true)
		else:
			maze[c.y][c.x] = false

	shift_count += 1
	next_shift = {"open": [], "close": []}
	shift_warning = false

	if minimap:
		minimap.shift_close = []
		minimap.shift_open = []
		minimap.queue_redraw()

	_build_walls()


func _start_wall_anim(cell: Vector2i, rising: bool):
	if anim_walls.has(cell):
		var old = anim_walls[cell]
		if is_instance_valid(old.node):
			old.node.queue_free()
		anim_walls.erase(cell)

	var wall = MeshInstance3D.new()
	var box = BoxMesh.new()
	box.size = Vector3(CELL_SIZE, WALL_HEIGHT, CELL_SIZE)
	wall.mesh = box
	wall.material_override = _wall_material()
	wall.position = _cell_center(cell)
	wall.position.y = WALL_HEIGHT / 2.0
	if rising:
		wall.scale = Vector3(1, 0.01, 1)
	add_child(wall)
	anim_walls[cell] = {"node": wall, "rise": rising, "t": 0.0}


func show_warning():
	for marker in warning_markers:
		if is_instance_valid(marker):
			marker.queue_free()
	warning_markers.clear()

	for c in next_shift["close"]:
		var marker = MeshInstance3D.new()
		var box = BoxMesh.new()
		box.size = Vector3(CELL_SIZE * 0.8, 0.1, CELL_SIZE * 0.8)
		marker.mesh = box
		var mat = StandardMaterial3D.new()
		mat.albedo_color = COL_WARNING_RISE
		mat.emission_enabled = true
		mat.emission = COL_WARNING_RISE
		mat.emission_energy_multiplier = 1.5
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		marker.material_override = mat
		marker.position = _cell_center(c)
		marker.position.y = 0.05
		add_child(marker)
		warning_markers.append(marker)

	for c in next_shift["open"]:
		var marker = MeshInstance3D.new()
		var box = BoxMesh.new()
		box.size = Vector3(CELL_SIZE * 0.8, 0.1, CELL_SIZE * 0.8)
		marker.mesh = box
		var mat = StandardMaterial3D.new()
		mat.albedo_color = COL_WARNING_FALL
		mat.emission_enabled = true
		mat.emission = COL_WARNING_FALL
		mat.emission_energy_multiplier = 1.5
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		marker.material_override = mat
		marker.position = _cell_center(c)
		marker.position.y = 0.05
		add_child(marker)
		warning_markers.append(marker)

	if minimap:
		minimap.shift_close = next_shift["close"]
		minimap.shift_open = next_shift["open"]
		minimap.queue_redraw()

func _input(event):
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			if state == GameState.PLAYING:
				state = GameState.MENU
				title_label.visible = true
				hint_label.visible = true
				settings_panel.visible = true
			return
		if state == GameState.MENU:
			if event.keycode in [KEY_ENTER, KEY_SPACE]:
				generate_maze()
				title_label.visible = false
				hint_label.visible = false
				settings_panel.visible = false
		elif state == GameState.WIN or state == GameState.CAUGHT:
			if event.keycode in [KEY_ENTER, KEY_SPACE, KEY_R]:
				generate_maze()
				title_label.visible = false
				hint_label.visible = false
				settings_panel.visible = false
		elif state == GameState.PLAYING:
			if event.keycode == KEY_R:
				generate_maze()
			if event.keycode == KEY_Q:
				_throw_smoke()
			if event.keycode == KEY_F:
				_try_assassinate()


func _circle_hits_wall(pos: Vector3, radius: float) -> bool:
	var rel = pos - origin
	var min_c = int(floor((rel.x - radius) / CELL_SIZE))
	var max_c = int(floor((rel.x + radius) / CELL_SIZE))
	var min_r = int(floor((rel.z - radius) / CELL_SIZE))
	var max_r = int(floor((rel.z + radius) / CELL_SIZE))
	for r in range(min_r, max_r + 1):
		for c in range(min_c, max_c + 1):
			if not is_wall(c, r):
				continue
			var rect_x = origin.x + c * CELL_SIZE
			var rect_z = origin.z + r * CELL_SIZE
			var nearest_x = clampf(pos.x, rect_x, rect_x + CELL_SIZE)
			var nearest_z = clampf(pos.z, rect_z, rect_z + CELL_SIZE)
			var dx = pos.x - nearest_x
			var dz = pos.z - nearest_z
			if dx * dx + dz * dz < radius * radius:
				return true
	return false


func _update_player(delta):
	if not player_node:
		return

	var input_dir = Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input_dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input_dir.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input_dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input_dir.y += 1

	if input_dir.length() > 0:
		input_dir = input_dir.normalized()

	var target_vel = Vector3(input_dir.x, 0, input_dir.y) * PLAYER_SPEED
	player_velocity = player_velocity.lerp(target_vel, 1.0 - exp(-12.0 * delta))

	var pos = player_node.position
	var new_x = pos.x + player_velocity.x * delta
	if not _circle_hits_wall(Vector3(new_x, pos.y, pos.z), PLAYER_RADIUS):
		pos.x = new_x
	var new_z = pos.z + player_velocity.z * delta
	if not _circle_hits_wall(Vector3(pos.x, pos.y, new_z), PLAYER_RADIUS):
		pos.z = new_z

	player_node.position = pos

	var new_cell = _pos_to_cell(pos)
	if new_cell != player_cell:
		player_cell = new_cell
		if minimap:
			minimap.player_cell = player_cell
			minimap.queue_redraw()

	if not has_treasure and player_cell == treasure_cell:
		_on_treasure_taken()

	if has_treasure and player_cell == exit_cell:
		state = GameState.WIN
		_show_end("ESCAPED!", Color(0.3, 1.0, 0.6), "You made it out of the shifting maze!\n\nPress ENTER to play again")


func _on_treasure_taken():
	has_treasure = true
	treasure_node.visible = false
	if minimap:
		minimap.has_treasure = true
		minimap.queue_redraw()

	# reinforcements + faster + alerted
	for i in range(2):
		_add_guard()
	for guard in guards:
		if guard.alive:
			guard.speed_mult = 2.0
			guard.state = "chase"
			guard.target_cell = player_cell
			guard.path = []

	tracking_timer = 0.0
	_add_alert("ALERT! Reinforcements incoming. Position reports active.")

func _update_guards(delta):
	for guard in guards:
		if not guard.alive:
			continue
		var guard_node = guard.node
		if not is_instance_valid(guard_node):
			continue

		if guard.stun_timer > 0.0:
			guard.stun_timer -= delta
			guard.cone.visible = false
			continue
		guard.cone.visible = true

		var dist_to_player = guard_node.position.distance_to(player_node.position)
		var in_patrol_zone = has_treasure or float(guard.cell.distance_to(player_cell)) <= guard.patrol_radius
		var sees_player = dist_to_player < GUARD_VIEW_RANGE and _is_in_cone(guard, player_node.position) and _has_line_of_sight(guard_node.position, player_node.position)

		if sees_player:
			guard.state = "chase"
			guard.excitement = minf(1.0, guard.excitement + delta * 2.0)
			guard.cone.material_override.albedo_color = Color(1.0, 0.2, 0.18, 0.5)
			detection += delta * DETECT_RATE * clampf(1.6 - dist_to_player / GUARD_VIEW_RANGE, 0.6, 1.4)
		elif guard.state == "chase" and not in_patrol_zone:
			guard.state = "patrol"
			guard.patrol_index += 1
			guard.target_cell = _patrol_target_for(guard)
			guard.path = []
			guard.path_timer = 0.0
		elif not has_treasure and in_patrol_zone and guard.state != "chase":
			guard.state = "chase"

		if has_treasure:
			guard.state = "chase"
			guard.target_cell = player_cell
			guard.path_timer += delta
			if guard.path.is_empty() or guard.path_timer >= GUARD_PATH_REFRESH:
				guard.path = [] if guard.cell == guard.target_cell else _find_path(guard.cell, guard.target_cell)
				guard.path_timer = 0.0
		elif guard.state == "chase":
			guard.target_cell = player_cell
			guard.path_timer += delta
			if guard.path.is_empty() or guard.path_timer >= GUARD_PATH_REFRESH:
				guard.path = [] if guard.cell == guard.target_cell else _find_path(guard.cell, guard.target_cell)
				guard.path_timer = 0.0
		elif guard.state == "patrol":
			guard.path_timer += delta
			if guard.cell == guard.target_cell:
				guard.patrol_index += 1
				guard.target_cell = _patrol_target_for(guard)
				guard.path = []
				guard.path_timer = 0.0
			elif guard.path.is_empty() and guard.path_timer >= 0.5:
				guard.path = _find_path(guard.cell, guard.target_cell)
				guard.path_timer = 0.0
				if guard.path.is_empty():
					guard.patrol_index += 1
					guard.target_cell = _patrol_target_for(guard)
					guard.path = []
		elif guard.state == "investigate":
			if guard.cell == guard.target_cell:
				guard.state = "patrol"
				guard.patrol_index += 1
				guard.target_cell = _patrol_target_for(guard)
				guard.path = []
			elif guard.path.is_empty():
				guard.path = _find_path(guard.cell, guard.target_cell)

		var speed = (GUARD_CHASE_SPEED if guard.state == "chase" or guard.state == "investigate" else GUARD_SPEED) * guard.speed_mult * (1.0 + guard.excitement * 0.5)
		if not guard.path.is_empty():
			var next_cell = guard.path[0]
			if is_wall(next_cell.x, next_cell.y):
				guard.path = []
			else:
				var target_pos = _cell_center(next_cell)
				var move_dir = target_pos - guard_node.position
				move_dir.y = 0
				if move_dir.length() < 0.15:
					guard.cell = next_cell
					guard.path.pop_front()
				else:
					move_dir = move_dir.normalized()
					guard_node.position += move_dir * speed * delta
					guard.facing = move_dir
					guard_node.rotation.y = atan2(move_dir.x, move_dir.z)

		if detection >= 1.0 and (sees_player or dist_to_player < GUARD_CATCH_DIST):
			state = GameState.CAUGHT
			_show_end("CAUGHT!", Color(1.0, 0.3, 0.3), "A guard caught you!\n\nPress ENTER to try again")
			return

	# detection decay when not seen
	var seen = false
	for guard in guards:
		if not guard.alive or guard.stun_timer > 0.0:
			continue
		if guard.node.position.distance_to(player_node.position) < GUARD_VIEW_RANGE and _is_in_cone(guard, player_node.position) and _has_line_of_sight(guard.node.position, player_node.position):
			seen = true
			break
	if not seen:
		detection = maxf(0.0, detection - delta * CALM_RATE)
		for guard in guards:
			if guard.alive:
				guard.excitement = maxf(0.0, guard.excitement - delta * 1.5)
				guard.cone.material_override.albedo_color = Color(1.0, 0.8, 0.25, 0.22)

	var cells = []
	for guard in guards:
		if guard.alive:
			cells.append(guard.cell)
	if minimap:
		minimap.guard_cells = cells
		minimap.queue_redraw()


func _is_in_cone(guard, target_pos: Vector3) -> bool:
	var to_target = target_pos - guard.node.position
	to_target.y = 0
	if to_target.length() < 0.1:
		return true
	to_target = to_target.normalized()
	var dot = guard.facing.dot(to_target)
	return dot > cos(GUARD_VIEW_HALF)


func _has_line_of_sight(from_pos: Vector3, to_pos: Vector3) -> bool:
	var diff = to_pos - from_pos
	var dist = Vector2(diff.x, diff.z).length()
	if dist < 0.1:
		return true
	var steps = int(dist / 0.35)
	for i in range(1, steps):
		var t = float(i) / float(steps)
		var check = from_pos.lerp(to_pos, t)
		var cell = _pos_to_cell(check)
		if is_wall(cell.x, cell.y):
			return false
	return true


func _update_tracking(delta):
	if state != GameState.PLAYING or not has_treasure:
		return
	tracking_timer += delta
	if tracking_timer >= TRACK_PULSE_ALERT:
		tracking_timer = 0.0
		_add_alert("Position broadcast: guards know your location!")


func _throw_smoke():
	if smoke_charges <= 0 or state != GameState.PLAYING:
		return
	smoke_charges -= 1

	var smoke_node = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 12
	sphere.rings = 6
	smoke_node.mesh = sphere
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.78, 0.82, 0.45)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_node.material_override = mat
	smoke_node.position = player_node.position + Vector3(0, 1.0, 0)
	add_child(smoke_node)

	var light = OmniLight3D.new()
	light.light_color = Color(0.8, 0.85, 0.9)
	light.light_energy = 1.2
	light.omni_range = 7.0
	light.position = smoke_node.position
	add_child(light)

	smokes.append({"node": smoke_node, "light": light, "radius": 1.0, "timer": 0.0, "duration": SMOKE_DURATION, "active": false})
	_add_alert("Smoke deployed! Guards nearby are stunned.")

func _update_smokes(delta):
	var keep = []
	for s in smokes:
		if not is_instance_valid(s.node):
			continue
		s.timer += delta
		if not s.active and s.timer > 0.7:
			s.active = true
		if s.active:
			s.radius = lerpf(1.0, SMOKE_RADIUS, minf(1.0, (s.timer - 0.7) / 0.5))
		else:
			s.radius = lerpf(1.0, SMOKE_RADIUS * 0.35, minf(1.0, s.timer / 0.7))
		var sc = s.radius
		s.node.scale = Vector3(sc, 1.5 + sc * 0.25, sc)

		if s.active:
			for guard in guards:
				if guard.alive and guard.stun_timer <= 0.0:
					var d = guard.node.position.distance_to(s.node.position)
					if d < s.radius:
						guard.stun_timer = maxf(guard.stun_timer, SMOKE_STUN)
						guard.cone.visible = false

		if s.timer >= s.duration:
			s.node.queue_free()
			s.light.queue_free()
		else:
			keep.append(s)
	smokes = keep


func _try_assassinate():
	if state != GameState.PLAYING:
		return
	for guard in guards:
		if not guard.alive or guard.stun_timer > 0.0:
			continue
		var guard_node = guard.node
		if not is_instance_valid(guard_node):
			continue
		var dist = guard_node.position.distance_to(player_node.position)
		if dist > ASSASSIN_RANGE:
			continue
		var to_player = player_node.position - guard_node.position
		to_player.y = 0
		if to_player.length() < 0.1:
			continue
		to_player = to_player.normalized()
		if guard.facing.dot(to_player) > ASSASSIN_BACK_DOT:
			continue
		guard.alive = false
		_spawn_kill_effect(guard_node.position)
		guard_node.queue_free()
		_add_alert("Guard eliminated!")
		return


func _spawn_kill_effect(pos: Vector3):
	var fx = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius = 0.4
	sphere.height = 0.8
	fx.mesh = sphere
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.2, 0.15, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.3, 0.2)
	fx.material_override = mat
	fx.position = pos + Vector3(0, 0.8, 0)
	add_child(fx)
	effects.append({"node": fx, "timer": 0.0, "duration": 0.6})


func _update_effects(delta):
	var keep = []
	for e in effects:
		if not is_instance_valid(e.node):
			continue
		e.timer += delta
		var t = e.timer / e.duration
		e.node.scale = Vector3.ONE * (1.0 + t * 3.0)
		var mat = e.node.material_override
		mat.albedo_color.a = 0.85 * (1.0 - t)
		if e.timer >= e.duration:
			e.node.queue_free()
		else:
			keep.append(e)
	effects = keep


func _add_alert(text: String):
	status_label.text = text


func _show_end(title: String, color: Color, hint: String):
	title_label.text = title
	title_label.add_theme_color_override("font_color", color)
	title_label.visible = true
	hint_label.text = hint
	hint_label.visible = true

func _process(delta):
	if state == GameState.MENU:
		title_label.text = "MAZE SHIFT 3D"
		hint_label.text = "Top-down 3D maze\n\nHold WASD / Arrow keys to move smoothly\nGet the gold treasure, avoid red guards,\nthen return to the green exit\n\nQ: Smoke bomb   F: Assassinate from behind\\nAfter taking the treasure: guards reinforce and walls shift FASTER!\\nSETTINGS panel (right): walls-from-start switch, guards, shift speed\n\nPress ENTER or SPACE to start"
		return

	if state == GameState.WIN or state == GameState.CAUGHT:
		return

	_update_player(delta)
	_update_guards(delta)
	_update_smokes(delta)
	_update_effects(delta)
	_update_tracking(delta)

	if state != GameState.PLAYING:
		return

	# wall animations
	var finished = []
	var anim_speed = 0.22 if has_treasure else 0.4
	for cell in anim_walls.keys():
		var anim = anim_walls[cell]
		if not is_instance_valid(anim.node):
			finished.append(cell)
			continue
		anim.t += delta / anim_speed
		if anim.rise:
			var s = clampf(anim.t, 0.01, 1.0)
			anim.node.scale = Vector3(1, s, 1)
			anim.node.position.y = WALL_HEIGHT * s / 2.0
		else:
			var s = clampf(1.0 - anim.t, 0.0, 1.0)
			anim.node.scale = Vector3(1, maxf(s, 0.01), 1)
			anim.node.position.y = WALL_HEIGHT * s / 2.0
		if anim.t >= 1.0:
			finished.append(cell)
	for cell in finished:
		if anim_walls.has(cell):
			var anim = anim_walls[cell]
			if is_instance_valid(anim.node):
				anim.node.queue_free()
			anim_walls.erase(cell)

	if not has_treasure and treasure_node:
		treasure_node.rotation.y += delta * 2.0

	if exit_node:
		var pulse = 0.85 + sin(Time.get_ticks_msec() * 0.005) * 0.15
		exit_node.scale = Vector3.ONE * pulse

	# maze shifting
	var shifting = setting_shift_from_start or has_treasure
	if shifting:
		var interval = setting_shift_interval
		if has_treasure:
			interval = maxf(0.5, setting_shift_interval * 0.6)
		var warn = minf(0.8, interval * 0.5)
		shift_timer += delta
		if shift_timer > interval - warn and not shift_warning:
			next_shift = plan_shift()
			show_warning()
			shift_warning = true
		if shift_timer > interval:
			do_shift()
			shift_timer = 0.0

	# status
	if state == GameState.PLAYING:
		var txt = ""
		if not has_treasure:
			txt = "Find the gold treasure  |  Guards: %d alive" % _alive_guard_count()
		else:
			txt = "RUN BACK TO GREEN EXIT!  |  Guards: %d alive" % _alive_guard_count()
		txt += "  |  Smoke(Q): %d" % smoke_charges
		if _can_assassinate():
			txt += "  |  [F] Assassinate!"
		status_label.text = txt
		status_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.4) if has_treasure else Color(0.7, 0.95, 0.7))

	# detection bar
	det_fill.size.x = 166.0 * clampf(detection, 0.0, 1.0)
	if detection > 0.6:
		det_fill.color = Color(1.0, 0.2, 0.15, 0.95)
	elif detection > 0.3:
		det_fill.color = Color(1.0, 0.55, 0.2, 0.95)
	else:
		det_fill.color = Color(0.9, 0.85, 0.25, 0.95)


func _alive_guard_count() -> int:
	var n = 0
	for g in guards:
		if g.alive:
			n += 1
	return n


func _can_assassinate() -> bool:
	for guard in guards:
		if not guard.alive or guard.stun_timer > 0.0:
			continue
		var guard_node = guard.node
		if not is_instance_valid(guard_node):
			continue
		var dist = guard_node.position.distance_to(player_node.position)
		if dist > ASSASSIN_RANGE:
			continue
		var to_player = player_node.position - guard_node.position
		to_player.y = 0
		if to_player.length() < 0.1:
			continue
		to_player = to_player.normalized()
		if guard.facing.dot(to_player) <= ASSASSIN_BACK_DOT:
			return true
	return false










# ---- stone throwing ----

func _throw_stone():
	if state != GameState.PLAYING or player_node == null or camera == null:
		return
	var mouse_pos := get_viewport().get_mouse_position()
	var from := camera.project_ray_origin(mouse_pos)
	var dir := camera.project_ray_normal(mouse_pos)
	var t := 0.0
	if absf(dir.y) > 0.001:
		t = (0.0 - from.y) / dir.y
	var target := from + dir * t
	target.x = clampf(target.x, origin.x + 0.5, origin.x + maze_w * CELL_SIZE - 0.5)
	target.z = clampf(target.z, origin.z + 0.5, origin.z + maze_h * CELL_SIZE - 0.5)
	target.y = 0.15

	var stone := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	sm.radial_segments = 8
	sm.rings = 4
	stone.mesh = sm
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.55, 0.5, 0.45)
	smat.metallic = 0.4
	smat.roughness = 0.8
	stone.material_override = smat
	stone.position = player_node.position + Vector3(0, 0.5, 0)
	add_child(stone)

	var dist := stone.position.distance_to(target)
	stones.append({"node": stone, "start": stone.position, "end": target, "progress": 0.0, "dist": maxf(dist, 0.1), "landed": false})
	_add_alert("Stone thrown! Guards will investigate.")


func _update_stones(delta):
	var keep := []
	for s in stones:
		if not is_instance_valid(s.node):
			continue
		if not s.landed:
			s.progress += delta * STONE_SPEED / s.dist
			if s.progress >= 1.0:
				s.progress = 1.0
				s.landed = true
				s.node.position = s.end
				_attract_guards_to(s.end)
				_spawn_kill_effect(s.end + Vector3(0, 0.2, 0))
			else:
				s.node.position = s.start.lerp(s.end, s.progress)
			keep.append(s)
		else:
			s.node.queue_free()
	stones = keep


func _attract_guards_to(pos: Vector3):
	var target_cell := _pos_to_cell(pos)
	for guard in guards:
		if guard.alive and guard.stun_timer <= 0.0 and is_instance_valid(guard.node):
			var d = guard.node.position.distance_to(pos)
			if d < STONE_ATTRACT_RADIUS:
				guard.state = "investigate"
				guard.target_cell = target_cell
				guard.path = []


# ---- reinforcements ----

func _spawn_reinforcement():
	reinforcements_spawned += 1
	_add_guard()
	var g = guards[guards.size() - 1]
	g.speed_mult = 2.0
	g.state = "chase"
	g.target_cell = player_cell
	g.path = []
	g.excitement = 1.0
	g.cone.material_override.albedo_color = Color(1.0, 0.2, 0.18, 0.5)
	_add_alert("Reinforcement arrived! (%d/%d)" % [reinforcements_spawned, REINFORCE_MAX])


# ---- procedural music ----

func _build_audio():
	music_normal = AudioStreamPlayer.new()
	music_normal.stream = _make_music_track(false)
	music_normal.volume_db = -16.0
	add_child(music_normal)

	music_alarm = AudioStreamPlayer.new()
	music_alarm.stream = _make_music_track(true)
	music_alarm.volume_db = -12.0
	add_child(music_alarm)


func _play_music():
	if music_normal:
		music_alarm.stop()
		if not music_normal.playing:
			music_normal.play()


func _switch_alarm_music():
	if music_alarm:
		music_normal.stop()
		if not music_alarm.playing:
			music_alarm.play()


func _make_music_track(tense: bool) -> AudioStreamWAV:
	var rate := 22050
	var dur := 2.5 if tense else 4.0
	var n := int(dur * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var beat := 0.25 if tense else 0.5
	for i in range(n):
		var t := float(i) / float(rate)
		var phase := t / beat
		var beat_idx := int(phase)
		var in_beat := phase - float(beat_idx)
		var bass_freq := 55.0 if beat_idx % 2 == 0 else 73.42
		var env := exp(-in_beat * 6.0)
		var s := sin(TAU * bass_freq * t) * env * 0.22
		if in_beat < 0.08:
			s += sin(TAU * 880.0 * t) * 0.05 * (1.0 - in_beat / 0.08)
		if tense and beat_idx % 4 == 2:
			s += sin(TAU * 110.0 * t) * 0.12 * exp(-in_beat * 4.0)
		var sample := int(clampf(s, -1.0, 1.0) * 14000.0)
		data.encode_s16(i * 2, sample)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	return w










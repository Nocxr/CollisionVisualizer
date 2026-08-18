@tool
extends EditorPlugin


var show_collisions := true
var line_width := 1.0
var line_color := Color.MAGENTA

var toggle_button: Button
var width_spinbox: SpinBox
var color_picker_button: ColorPickerButton


func _enter_tree() -> void:
	print("Collision Visualizer loaded")

	set_force_draw_over_forwarding_enabled()

	var selection := EditorInterface.get_selection()

	if not selection.selection_changed.is_connected(_on_selection_changed):
		selection.selection_changed.connect(_on_selection_changed)

	_setup_toolbar()

	update_overlays()


func _exit_tree() -> void:
	var selection := EditorInterface.get_selection()

	if selection.selection_changed.is_connected(_on_selection_changed):
		selection.selection_changed.disconnect(_on_selection_changed)

	if is_instance_valid(toggle_button):
		remove_control_from_container(
			EditorPlugin.CONTAINER_SPATIAL_EDITOR_MENU,
			toggle_button
		)
		toggle_button.queue_free()

	if is_instance_valid(width_spinbox):
		remove_control_from_container(
			EditorPlugin.CONTAINER_SPATIAL_EDITOR_MENU,
			width_spinbox
		)
		width_spinbox.queue_free()

	if is_instance_valid(color_picker_button):
		remove_control_from_container(
			EditorPlugin.CONTAINER_SPATIAL_EDITOR_MENU,
			color_picker_button
		)
		color_picker_button.queue_free()


func _setup_toolbar() -> void:
	# ------------------------------------------------------------
	# Toggle
	# ------------------------------------------------------------

	toggle_button = Button.new()
	toggle_button.text = "Collisions"
	toggle_button.toggle_mode = true
	toggle_button.button_pressed = show_collisions
	toggle_button.tooltip_text = "Toggle enhanced collision visualization"

	toggle_button.toggled.connect(_on_toggle_collisions)

	add_control_to_container(
		EditorPlugin.CONTAINER_SPATIAL_EDITOR_MENU,
		toggle_button
	)

	# ------------------------------------------------------------
	# Line width
	# ------------------------------------------------------------

	width_spinbox = SpinBox.new()
	width_spinbox.min_value = 1.0
	width_spinbox.max_value = 32.0
	width_spinbox.step = 1.0
	width_spinbox.value = line_width
	width_spinbox.custom_minimum_size.x = 70.0
	width_spinbox.tooltip_text = "Collision line thickness"

	width_spinbox.value_changed.connect(_on_line_width_changed)

	add_control_to_container(
		EditorPlugin.CONTAINER_SPATIAL_EDITOR_MENU,
		width_spinbox
	)

	# ------------------------------------------------------------
	# Color
	# ------------------------------------------------------------

	color_picker_button = ColorPickerButton.new()
	color_picker_button.color = line_color
	color_picker_button.custom_minimum_size = Vector2(36.0, 28.0)
	color_picker_button.tooltip_text = "Collision line color"

	color_picker_button.color_changed.connect(_on_color_changed)

	add_control_to_container(
		EditorPlugin.CONTAINER_SPATIAL_EDITOR_MENU,
		color_picker_button
	)


func _on_toggle_collisions(enabled: bool) -> void:
	show_collisions = enabled

	width_spinbox.visible = enabled
	color_picker_button.visible = enabled

	update_overlays()


func _on_line_width_changed(value: float) -> void:
	line_width = value
	update_overlays()


func _on_color_changed(color: Color) -> void:
	line_color = color
	update_overlays()


func _on_selection_changed() -> void:
	update_overlays()


func _forward_3d_force_draw_over_viewport(overlay: Control) -> void:
	if not show_collisions:
		return

	var selected := EditorInterface.get_selection().get_selected_nodes()

	if selected.is_empty():
		return

	var camera := EditorInterface.get_editor_viewport_3d(0).get_camera_3d()

	if camera == null:
		return

	var collision_shapes: Array[CollisionShape3D] = []

	for selected_node in selected:
		_find_collision_shapes(
			selected_node,
			collision_shapes
		)

	for collision_shape in collision_shapes:
		_draw_collision_shape(
			overlay,
			camera,
			collision_shape
		)


func _find_collision_shapes(
	node: Node,
	results: Array[CollisionShape3D]
) -> void:
	if node is CollisionShape3D:
		results.append(node as CollisionShape3D)
		return

	for child in node.get_children():
		_find_collision_shapes(
			child,
			results
		)


func _draw_collision_shape(
	overlay: Control,
	camera: Camera3D,
	collision_shape: CollisionShape3D
) -> void:
	if collision_shape.shape == null:
		return

	var debug_mesh := collision_shape.shape.get_debug_mesh()

	if debug_mesh == null:
		return

	_draw_debug_mesh(
		overlay,
		camera,
		collision_shape.global_transform,
		debug_mesh
	)


func _draw_debug_mesh(
	overlay: Control,
	camera: Camera3D,
	transform: Transform3D,
	mesh: ArrayMesh
) -> void:
	for surface_index in range(mesh.get_surface_count()):
		var arrays := mesh.surface_get_arrays(surface_index)

		if arrays.is_empty():
			continue

		var vertex_data: Variant = arrays[Mesh.ARRAY_VERTEX]

		if vertex_data == null:
			continue

		var vertices: PackedVector3Array = vertex_data

		if vertices.is_empty():
			continue

		var index_data: Variant = arrays[Mesh.ARRAY_INDEX]

		if index_data != null:
			var indices: PackedInt32Array = index_data

			for i in range(0, indices.size(), 2):
				if i + 1 >= indices.size():
					break

				var index_a := indices[i]
				var index_b := indices[i + 1]

				if index_a >= vertices.size():
					continue

				if index_b >= vertices.size():
					continue

				var world_a := transform * vertices[index_a]
				var world_b := transform * vertices[index_b]

				_draw_world_line(
					overlay,
					camera,
					world_a,
					world_b
				)

		else:
			for i in range(0, vertices.size(), 2):
				if i + 1 >= vertices.size():
					break

				var world_a := transform * vertices[i]
				var world_b := transform * vertices[i + 1]

				_draw_world_line(
					overlay,
					camera,
					world_a,
					world_b
				)


func _draw_world_line(
	overlay: Control,
	camera: Camera3D,
	a: Vector3,
	b: Vector3
) -> void:
	if camera.is_position_behind(a):
		return

	if camera.is_position_behind(b):
		return

	var screen_a := camera.unproject_position(a)
	var screen_b := camera.unproject_position(b)

	overlay.draw_line(
		screen_a,
		screen_b,
		line_color,
		line_width,
		true
	)

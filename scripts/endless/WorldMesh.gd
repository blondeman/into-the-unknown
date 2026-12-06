@tool
class_name WorldMesh
extends Node3D

var room_settings: RoomSettings

@export var floor_thickness: float = 0.1

@export_flags_3d_physics var collision_layer: int = 1
@export_flags_3d_physics var collision_mask: int = 1

var sides: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var _rooms: Array[Room] = []
var _geometry: Array[Node] = []
var _scale: float = 1.0
var _rebuild_queued: bool = false


class Tile extends RefCounted:
	var cell: Vector2i                       # WORLD cell
	var corners: Array[int] = [0, 0, 0, 0]   # WORLD levels

	func is_flat() -> bool:
		return corners.min() == corners.max()

	func edge(side: Vector2i) -> Vector2i:
		if side.x > 0:
			return Vector2i(corners[1], corners[3])
		if side.x < 0:
			return Vector2i(corners[0], corners[2])
		if side.y > 0:
			return Vector2i(corners[2], corners[3])
		return Vector2i(corners[0], corners[1])


# --- Room registration (rebuilds are coalesced to once per frame) ---

func set_settings(_room_settings: RoomSettings):
	room_settings = _room_settings


func add_room(room: Room) -> void:
	if room in _rooms:
		return
	_rooms.append(room)
	_queue_rebuild()


func remove_room(room: Room) -> void:
	if _rooms.has(room):
		_rooms.erase(room)
		_queue_rebuild()


func clear_rooms() -> void:
	_rooms.clear()
	_queue_rebuild()


func _queue_rebuild() -> void:
	if _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	_clear_geometry()
	if _rooms.is_empty():
		return
	_scale = _rooms[0].scale_factor
	_build_geometry()


# --- Room-local grid -> world grid ---

# World cell (centre at cell * scale) of a room's cell (0, 0)
func _room_origin(room: Room) -> Vector2i:
	var p: Vector3 = to_local(room.global_position)
	return Vector2i(
		roundi(p.x / _scale) - floori((room.grid_size.x - 1) / 2.0),
		roundi(p.z / _scale) - floori((room.grid_size.z - 1) / 2.0))


# Added to a room's levels to get world levels (0 == floor at y = 0)
func _room_level_offset(room: Room) -> int:
	return roundi(to_local(room.global_position).y / _scale) - room.floor_level


# --- Tiles ---

func _collect_tiles() -> Dictionary:
	var columns: Dictionary = {}

	for room in _rooms:
		var origin: Vector2i = _room_origin(room)
		var lvl: int = _room_level_offset(room)

		for chamber in room.chambers:
			var fp: Rect2i = chamber.footprint
			for x in range(fp.position.x, fp.end.x):
				for z in range(fp.position.y, fp.end.y):
					_add_tile(columns, _make_flat_tile(origin + Vector2i(x, z), chamber.level + lvl))

		for path in room.paths:
			var first: Vector3i = path[0]
			_add_tile(columns, _make_flat_tile(origin + Vector2i(first.x, first.z), first.y + lvl))

			for i in range(1, path.size()):
				var from: Vector3i = path[i - 1]
				var to: Vector3i = path[i]
				var cell: Vector2i = origin + Vector2i(to.x, to.z)
				if to.y == from.y:
					_add_tile(columns, _make_flat_tile(cell, to.y + lvl))
				else:
					var dir := Vector2i(signi(to.x - from.x), signi(to.z - from.z))
					_add_tile(columns, _make_ramp_tile(cell, from.y + lvl, to.y + lvl, dir))

	# Drop flat tiles that a ramp already covers
	for cell in columns:
		var tiles: Array = columns[cell]
		var ramp_levels: Array[int] = []
		for tile in tiles:
			if not tile.is_flat():
				ramp_levels.append(tile.corners.min())
				ramp_levels.append(tile.corners.max())
		if ramp_levels.is_empty():
			continue
		var kept: Array = []
		for tile in tiles:
			if tile.is_flat() and tile.corners[0] in ramp_levels:
				continue
			kept.append(tile)
		columns[cell] = kept

	return columns


func _add_tile(columns: Dictionary, tile: Tile) -> void:
	var column: Array = columns.get(tile.cell, [])
	for existing in column:
		if existing.corners == tile.corners:
			return
	column.append(tile)
	columns[tile.cell] = column


func _make_flat_tile(cell: Vector2i, level: int) -> Tile:
	var tile := Tile.new()
	tile.cell = cell
	tile.corners.fill(level)
	return tile


func _make_ramp_tile(cell: Vector2i, entry: int, exit: int, dir: Vector2i) -> Tile:
	var tile := Tile.new()
	tile.cell = cell
	var c: Array[int] = tile.corners
	if dir.x > 0:
		c[0] = entry; c[2] = entry; c[1] = exit; c[3] = exit
	elif dir.x < 0:
		c[1] = entry; c[3] = entry; c[0] = exit; c[2] = exit
	elif dir.y > 0:
		c[0] = entry; c[1] = entry; c[2] = exit; c[3] = exit
	else:
		c[2] = entry; c[3] = entry; c[0] = exit; c[1] = exit
	return tile


func _is_connected(tile: Tile, side: Vector2i, columns: Dictionary) -> bool:
	var edge: Vector2i = tile.edge(side)
	for other in columns.get(tile.cell + side, []):
		if other.edge(-side) == edge:
			return true
	return false


# --- Geometry & Tiling ---

func _build_geometry() -> void:
	_clear_geometry()

	# Compute wall dimensions by temporarily instantiating the PackedScene
	var wall_aabb = AABB(Vector3.ZERO, Vector3(0.1, 2.5, 1.0))
	var wall_center := Vector3.ZERO
	if room_settings.wall:
		var temp_node = room_settings.wall.instantiate() as Node3D
		if temp_node:
			temp_node.transform = Transform3D.IDENTITY   # measure in the wall's own local space
			wall_aabb = _get_node_aabb(temp_node)
			wall_center = wall_aabb.get_center()
			temp_node.queue_free()

	var wall_size = wall_aabb.size
	if wall_size.x <= 0.0: wall_size.x = 0.1
	if wall_size.y <= 0.0: wall_size.y = 2.5
	if wall_size.z <= 0.0: wall_size.z = 1.0

	var columns: Dictionary = _collect_tiles()

	var floor_st := SurfaceTool.new()
	floor_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var floor_count: int = 0

	for column in columns.values():
		for tile in column:
			_add_floor(floor_st, tile, floor_thickness)
			floor_count += 1

			for side in sides:
				if _is_connected(tile, side, columns):
					continue
				_instantiate_wall(tile, side, wall_size, wall_center)

	# Commit Floor Mesh & Collider
	var mesh := ArrayMesh.new()
	if floor_count > 0:
		floor_st.commit(mesh)
		if room_settings.floor_material:
			mesh.surface_set_material(mesh.get_surface_count() - 1, _prepare_material(room_settings.floor_material))

	if mesh.get_surface_count() > 0:
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		add_child(instance)
		_geometry.append(instance)

		var body := StaticBody3D.new()
		body.collision_layer = collision_layer
		body.collision_mask = collision_mask
		add_child(body)
		_geometry.append(body)

		var shape := mesh.create_trimesh_shape()
		shape.backface_collision = true
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)


func _corner_position(cell: Vector2i, ix: int, iz: int, level: int) -> Vector3:
	return Vector3(
		(cell.x + ix - 0.5) * _scale,
		level * _scale,
		(cell.y + iz - 0.5) * _scale)


func _add_floor(st: SurfaceTool, tile: Tile, thickness: float) -> void:
	var p00: Vector3 = _corner_position(tile.cell, 0, 0, tile.corners[0])
	var p10: Vector3 = _corner_position(tile.cell, 1, 0, tile.corners[1])
	var p01: Vector3 = _corner_position(tile.cell, 0, 1, tile.corners[2])
	var p11: Vector3 = _corner_position(tile.cell, 1, 1, tile.corners[3])

	# Top face vertices
	var t0 = p00
	var t1 = p10
	var t2 = p11
	var t3 = p01

	# Bottom face vertices (extruded downwards by thickness derived from wall depth)
	var drop = Vector3(0, thickness, 0)
	var b0 = p00 - drop
	var b1 = p10 - drop
	var b2 = p11 - drop
	var b3 = p01 - drop

	# Top Face
	var top_normal: Vector3 = (t3 - t0).cross(t1 - t0).normalized()
	_add_quad(st, [t0, t1, t2, t3], [Vector2(t0.x, t0.z), Vector2(t1.x, t1.z), Vector2(t2.x, t2.z), Vector2(t3.x, t3.z)], top_normal, false)

	# Bottom Face
	var bot_normal = -top_normal
	_add_quad(st, [b3, b2, b1, b0], [Vector2(b3.x, b3.z), Vector2(b2.x, b2.z), Vector2(b1.x, b1.z), Vector2(b0.x, b0.z)], bot_normal, false)

	# Side Edge Faces connecting top and bottom
	_add_quad(st, [t0, t1, b1, b0], [Vector2(0, 0), Vector2(1, 0), Vector2(1, thickness), Vector2(0, thickness)], (t1 - t0).cross(b0 - t0).normalized(), false)
	_add_quad(st, [t1, t2, b2, b1], [Vector2(0, 0), Vector2(1, 0), Vector2(1, thickness), Vector2(0, thickness)], (t2 - t1).cross(b1 - t1).normalized(), false)
	_add_quad(st, [t2, t3, b3, b2], [Vector2(0, 0), Vector2(1, 0), Vector2(1, thickness), Vector2(0, thickness)], (t3 - t2).cross(b2 - t2).normalized(), false)
	_add_quad(st, [t3, t0, b0, b3], [Vector2(0, 0), Vector2(1, 0), Vector2(1, thickness), Vector2(0, thickness)], (t0 - t3).cross(b3 - t3).normalized(), false)


func _instantiate_wall(tile: Tile, side: Vector2i, wall_size: Vector3, wall_center: Vector3) -> void:
	if not room_settings.wall:
		return

	var s: float = _scale
	var x0: float = (tile.cell.x - 0.5) * s
	var z0: float = (tile.cell.y - 0.5) * s

	var p0: Vector2
	var p1: Vector2
	if side.x > 0:
		p0 = Vector2(x0 + s, z0)
		p1 = Vector2(x0 + s, z0 + s)
	elif side.x < 0:
		p0 = Vector2(x0, z0)
		p1 = Vector2(x0, z0 + s)
	elif side.y > 0:
		p0 = Vector2(x0, z0 + s)
		p1 = Vector2(x0 + s, z0 + s)
	else:
		p0 = Vector2(x0, z0)
		p1 = Vector2(x0 + s, z0)

	var edge: Vector2i = tile.edge(side)
	var y0: float = edge.x * s
	var y1: float = edge.y * s
	var base_y: float = minf(y0, y1)

	var top: float = maxf(y0, y1) + wall_size.y
	var segment_height = top - base_y

	var start_3d = Vector3(p0.x, y0, p0.y)
	var end_3d = Vector3(p1.x, y1, p1.y)
	var segment_vector = end_3d - start_3d
	var segment_length = segment_vector.length()

	var count_x = maxi(1, roundi(segment_length / wall_size.z))
	var count_y = maxi(1, roundi(segment_height / wall_size.y))

	var actual_step_x = segment_length / count_x
	var actual_step_y = segment_height / count_y

	var forward_dir = segment_vector.normalized()
	var up_dir = Vector3.UP
	var right_dir = up_dir.cross(forward_dir).normalized()
	var wall_basis := Basis(right_dir, up_dir, forward_dir)

	for i in range(count_x):
		for j in range(count_y):
			var instance = room_settings.wall.instantiate() as Node3D
			if not instance:
				continue

			instance.show()
			_apply_collision_settings(instance, collision_layer, collision_mask)

			var pos = start_3d + forward_dir * ((i + 0.5) * actual_step_x) + Vector3.UP * (base_y + (j + 0.5) * actual_step_y)

			add_child(instance)
			instance.transform = Transform3D(wall_basis, pos - wall_basis * wall_center)
			_geometry.append(instance)


func _get_node_aabb(node: Node, accumulated_transform: Transform3D = Transform3D.IDENTITY) -> AABB:
	var aabb := AABB()
	var has_aabb := false

	if node is VisualInstance3D:
		var local_aabb = node.get_aabb()
		var global_aabb = _transform_aabb(accumulated_transform * node.transform, local_aabb)
		aabb = global_aabb
		has_aabb = true
	elif node is CollisionShape3D and node.shape:
		var shape_aabb = _get_shape_aabb(node.shape)
		if shape_aabb.has_volume():
			var global_aabb = _transform_aabb(accumulated_transform * node.transform, shape_aabb)
			if has_aabb:
				aabb = aabb.merge(global_aabb)
			else:
				aabb = global_aabb
				has_aabb = true

	for child in node.get_children():
		var child_transform = accumulated_transform
		if node is Node3D:
			child_transform = accumulated_transform * (node as Node3D).transform
		var child_aabb = _get_node_aabb(child, child_transform)
		if child_aabb.has_volume():
			if has_aabb:
				aabb = aabb.merge(child_aabb)
			else:
				aabb = child_aabb
				has_aabb = true

	return aabb


func _transform_aabb(trans: Transform3D, aabb: AABB) -> AABB:
	var points = [
		aabb.position,
		aabb.position + Vector3(aabb.size.x, 0, 0),
		aabb.position + Vector3(0, aabb.size.y, 0),
		aabb.position + Vector3(0, 0, aabb.size.z),
		aabb.position + Vector3(aabb.size.x, aabb.size.y, 0),
		aabb.position + Vector3(aabb.size.x, 0, aabb.size.z),
		aabb.position + Vector3(0, aabb.size.y, aabb.size.z),
		aabb.position + Vector3(aabb.size.x, aabb.size.y, aabb.size.z)
	]
	var res = AABB()
	for i in range(points.size()):
		var p = trans * points[i]
		if i == 0:
			res = AABB(p, Vector3.ZERO)
		else:
			res = res.expand(p)
	return res


func _get_shape_aabb(shape: Shape3D) -> AABB:
	if shape is BoxShape3D:
		return AABB(-shape.size / 2.0, shape.size)
	elif shape is SphereShape3D:
		var r = shape.radius
		return AABB(Vector3(-r, -r, -r), Vector3(r, r, r) * 2.0)
	elif shape is CylinderShape3D:
		var r = shape.radius
		var h = shape.height
		return AABB(Vector3(-r, -h / 2.0, -r), Vector3(r * 2.0, h, r * 2.0))
	return AABB(-Vector3.ONE * 0.5, Vector3.ONE)


func _apply_collision_settings(node: Node, layer: int, mask: int) -> void:
	if node is CollisionObject3D:
		node.collision_layer = layer
		node.collision_mask = mask
	for child in node.get_children():
		_apply_collision_settings(child, layer, mask)


func _add_quad(st: SurfaceTool, verts: Array[Vector3], uvs: Array[Vector2], normal: Vector3, invert: bool = false) -> void:
	var final_normal: Vector3 = -normal if invert else normal
	var v: Array[Vector3] = verts.duplicate()
	var u: Array[Vector2] = uvs.duplicate()
	if invert:
		v.reverse()
		u.reverse()

	var order: Array[int] = [0, 1, 2, 0, 2, 3]
	if (v[1] - v[0]).cross(v[2] - v[0]).dot(final_normal) > 0.0:
		order = [0, 2, 1, 0, 3, 2]
	for i in order:
		st.set_normal(final_normal)
		st.set_uv(u[i])
		st.add_vertex(v[i])


func _prepare_material(material: Material) -> Material:
	if material is ShaderMaterial:
		var copy: ShaderMaterial = material.duplicate()
		copy.set_shader_parameter("uv_scale", Vector2.ONE)
		copy.set_shader_parameter("uv_offset", Vector2.ZERO)
		return copy
	return material


func _clear_geometry() -> void:
	for node in _geometry:
		if node and is_instance_valid(node):
			node.queue_free()
	_geometry.clear()

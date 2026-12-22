class_name TerrainStream
extends Node3D

signal loaded(key: Vector2i, tile: Node3D)
signal retired(key: Vector2i)

var tiles: Dictionary[Vector2i, Node3D] = {}
var pending: Dictionary[Vector2i, WorldAtlas] = {}
var demand: Dictionary[Vector2i, int] = {}
var focus := Vector2i(999, 999)
var player: PlayerController
var terrain: Material
var peak_commit_us: int = 0
const TREE := preload("res://assets/models/tree_spruce_mature.glb")


func select(center: Vector2i) -> void:
	focus = center
	demand.clear()
	for radius: int in 3:
		for x: int in range(-radius, radius + 1):
			for y: int in range(-radius, radius + 1):
				var k := center + Vector2i(x, y)
				if k != Vector2i.ZERO and WorldAtlas.valid(k) and not demand.has(k):
					demand[k] = 16 if radius == 2 else 32
	for k: Vector2i in tiles.keys():
		if not demand.has(k):
			_drop(k)


func _drop(k: Vector2i) -> void:
	retired.emit(k)
	tiles[k].queue_free()
	tiles.erase(k)


func _process(_dt: float) -> void:
	var k: Vector2i = WorldAtlas.cell(player.global_position)
	if k != focus:
		select(k)
	for id: Vector2i in pending.keys():
		var work: WorldAtlas = pending[id]
		if WorkerThreadPool.is_task_completed(work.task):
			WorkerThreadPool.wait_for_task_completion(work.task)
			pending.erase(id)
			if demand.get(id, 0) == work.steps and not _matches(id):
				_install(work)
				break
	for id: Vector2i in demand:
		if pending.size() >= 2:
			break
		if pending.has(id) or _matches(id):
			continue
		var work := WorldAtlas.new()
		work.key = id
		work.steps = demand[id]
		work.task = WorkerThreadPool.add_task(work.build)
		pending[id] = work


func _matches(k: Vector2i) -> bool:
	return tiles.has(k) and tiles[k].get_meta("steps") == demand[k]


func prepare(position_in_world: Vector3) -> void:
	var k: Vector2i = WorldAtlas.cell(position_in_world)
	if not WorldAtlas.valid(k):
		return
	select(k)
	if k != Vector2i.ZERO and not _matches(k):
		var work := WorldAtlas.new()
		work.key = k
		work.steps = 32
		work.build()
		_install(work)


func _install(work: WorldAtlas) -> void:
	var start: int = Time.get_ticks_usec()
	var k: Vector2i = work.key
	if tiles.has(k):
		_drop(k)
	var tile := MeshInstance3D.new()
	tile.set_meta("steps", work.steps)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = work.vertices
	arrays[Mesh.ARRAY_NORMAL] = work.normals
	arrays[Mesh.ARRAY_COLOR] = work.colors
	arrays[Mesh.ARRAY_INDEX] = work.indices
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	tile.mesh = surface
	tile.material_override = terrain
	tiles[k] = tile
	add_child(tile)
	if work.steps == 32:
		tile.create_trimesh_collision()
		if not work.trees.is_empty():
			var forest := VegetationScatter.new()
			tile.add_child(forest)
			var colors: Array[Color] = []
			colors.resize(work.trees.size())
			colors.fill(Color.WHITE)
			forest._build_scene_multimeshes(TREE, work.trees, colors, false, 300)
		loaded.emit(k, tile)
	peak_commit_us = maxi(peak_commit_us, Time.get_ticks_usec() - start)


func _exit_tree() -> void:
	for job: WorldAtlas in pending.values():
		WorkerThreadPool.wait_for_task_completion(job.task)
	pending.clear()


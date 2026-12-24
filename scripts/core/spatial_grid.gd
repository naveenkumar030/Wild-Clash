class_name SpatialGrid
extends RefCounted

# Uniform 2D spatial hash grid with pooled bucket arrays to eliminate per-tick
# heap allocations on low-end Android devices.
var cell_size: float = 160.0
var _inv_cell: float = 1.0 / 160.0
var _cells: Dictionary = {}
var _used_keys: Array[int] = []

func _init(p_cell_size: float = 160.0) -> void:
	cell_size = maxf(32.0, p_cell_size)
	_inv_cell = 1.0 / cell_size

func clear() -> void:
	# Reuse existing Array buckets instead of freeing/reallocating every tick.
	for key in _used_keys:
		(_cells[key] as Array).clear()
	_used_keys.clear()

func insert(id: int, pos: Vector2) -> void:
	var cx: int = int(floor(pos.x * _inv_cell))
	var cy: int = int(floor(pos.y * _inv_cell))
	var key: int = ((cx + 32768) << 16) | ((cy + 32768) & 0xFFFF)
	var bucket = _cells.get(key)
	if bucket == null:
		bucket = [id]
		_cells[key] = bucket
		_used_keys.append(key)
	else:
		var arr: Array = bucket
		if arr.is_empty():
			_used_keys.append(key)
		arr.append(id)

func query_radius(center: Vector2, radius: float, out_ids: Array[int]) -> void:
	out_ids.clear()
	var min_cx: int = int(floor((center.x - radius) * _inv_cell))
	var max_cx: int = int(floor((center.x + radius) * _inv_cell))
	var min_cy: int = int(floor((center.y - radius) * _inv_cell))
	var max_cy: int = int(floor((center.y + radius) * _inv_cell))
	for cy in range(min_cy, max_cy + 1):
		var y_bits: int = (cy + 32768) & 0xFFFF
		for cx in range(min_cx, max_cx + 1):
			var key: int = ((cx + 32768) << 16) | y_bits
			var bucket = _cells.get(key)
			if bucket != null:
				var arr: Array = bucket
				if not arr.is_empty():
					for id_v in arr:
						out_ids.append(int(id_v))

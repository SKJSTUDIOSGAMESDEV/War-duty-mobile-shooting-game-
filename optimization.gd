extends Node

# ==============================================================================
# 1. SHARED GUN AUDIO POOL (Eliminates 19ms Audio Thread Spike!)
# ==============================================================================
const POOL_SIZE: int = 6
var _audio_pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0

func _ready() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "Master" # Heavy Amplify buses bypass karke direct Master par fast mix
		add_child(p)
		_audio_pool.append(p)

# Kisi bhi gun ya AI fire se sirf is function ko call karein:
func play_gun_sfx(stream: AudioStream, world_pos: Vector3, listener_pos: Vector3, vol_db: float = -3.0) -> void:
	if stream == null:
		return
	var dist_sq: float = world_pos.distance_squared_to(listener_pos)
	if dist_sq > 14400.0: # 120m se door ki goli ki awaaz skip (CPU save)
		return
		
	var dist_atten: float = clampf(1.0 - (sqrt(dist_sq) / 120.0), 0.15, 1.0)
	var player: AudioStreamPlayer = _audio_pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % POOL_SIZE
	
	player.stream = stream
	player.volume_db = vol_db + linear_to_db(dist_atten)
	player.pitch_scale = randf_range(0.95, 1.05)
	player.play()

# ==============================================================================
# 2. ZERO-PHYSICS GROUND HEIGHT GUN DROP (No RigidBody3D Gravity Simulation!)
# ==============================================================================
func drop_gun_at_ground(gun_node: Node3D, drop_origin: Vector3, despawn_sec: float = 12.0) -> void:
	if not is_instance_valid(gun_node):
		return
		
	# RigidBody3D ho toh physics completely band kar dein
	if gun_node is RigidBody3D:
		gun_node.freeze = true
		gun_node.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		gun_node.linear_velocity = Vector3.ZERO
		gun_node.angular_velocity = Vector3.ZERO
		
	# Raycast se neeche zameen ki exact height dhoondhein
	var space_state := gun_node.get_world_3d().direct_space_state
	var ray_start: Vector3 = drop_origin + Vector3(0.0, 0.8, 0.0)
	var ray_end: Vector3 = drop_origin + Vector3(0.0, -25.0, 0.0)
	var query := PhysicsRayQueryParameters3D.create(ray_start, ray_end)
	query.exclude = [gun_node]
	
	var hit := space_state.intersect_ray(query)
	if not hit.is_empty():
		gun_node.global_position = hit["position"] + Vector3(0.0, 0.08, 0.0)
	else:
		gun_node.global_position = drop_origin
		
	# Zameen par flat rakh dein (random yaw ke saath)
	gun_node.rotation = Vector3(0.0, randf_range(0.0, TAU), deg_to_rad(90.0))
	
	# Kuch seconds baad auto-delete (agar player ne pick nahi ki)
	_schedule_gun_cleanup(gun_node, despawn_sec)

func _schedule_gun_cleanup(gun_node: Node3D, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	if is_instance_valid(gun_node):
		var parent_node := gun_node.get_parent()
		# Agar player ke Hand_node mein nahi hai toh delete kar dein
		if parent_node == null or parent_node.name != "Hand_node":
			gun_node.queue_free()

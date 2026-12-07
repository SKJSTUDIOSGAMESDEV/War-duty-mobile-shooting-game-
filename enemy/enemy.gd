extends CharacterBody3D

@onready var animation_player: AnimationPlayer = $"Rifle Aiming Idle/AnimationPlayer"
@onready var b: Node3D = $"Rifle Aiming Idle/Skeleton3D/gun_hand/b"
@onready var phy_bone: PhysicalBoneSimulator3D = $"Rifle Aiming Idle/Skeleton3D/PhysicalBoneSimulator3D"
@onready var mesh: Node3D = $"Rifle Aiming Idle/Skeleton3D"
@onready var skeleton: Skeleton3D = $"Rifle Aiming Idle/Skeleton3D"
@onready var body_collision: CollisionShape3D = $body

@export var guns: Array[PackedScene]

const HIT_KNOCKBACK := 4.5
const DEATH_FORCE := 20.0
const WALK_SPEED := 5.0
const CROUCH_SPEED := 3.0
const AI_TICK_FRAMES := 45
const RAY_TICK_FRAMES := 6
const MID_LOD_DISTANCE_SQ := 3025.0 # 55m
const FAR_LOD_DISTANCE_SQ := 9025.0 # 95m
const FLOAT_TEXT_POOL_SIZE := 3
const FLOAT_TEXT_LIFETIME := 0.75

var current_gun: Node3D
var gun_pool: Array[Node3D] = []
var HP := 200
var attack_dist_sq := 2704.0
var is_dead := false
var is_on_screen := true
var target: Node3D
var ai_tick_offset := 0
var is_moving := false
var is_shooting := false
var is_crouching := false
var stance_timer := 0.0
var is_repositioning := false
var reposition_target := Vector3.ZERO
var reposition_timer := 0.0
var off_screen_timer := 0.0
var reposition_timeout := 0.0
var strafe_sign := 1.0
var fire_burst_timer := 0.0
var is_bursting := false
var current_anim := ""
var obstacle_query: PhysicsRayQueryParameters3D
var ray_tick := 0
var cached_steering_dir := Vector3.ZERO
var float_labels: Array[Label3D] = []
var float_text_age := PackedFloat32Array()
var float_text_active := PackedByteArray()
var float_text_cursor := 0

func _ready() -> void:
	phy_bone.active = false
	add_to_group("E")
	add_to_group("enemy")
	ai_tick_offset = randi() % AI_TICK_FRAMES
	strafe_sign = -1.0 if randf() < 0.5 else 1.0
	if has_node("CPUParticles3D"):
		$CPUParticles3D.emitting = false
	if has_node("Decal"):
		$Decal.hide()
	obstacle_query = PhysicsRayQueryParameters3D.new()
	obstacle_query.exclude = [get_rid()]
	# Prewarm each configured weapon once; hidden instances remain attached for reuse.
	for scene in guns:
		if scene == null:
			continue
		var pooled_gun := scene.instantiate() as Node3D
		if pooled_gun == null:
			continue
		b.add_child(pooled_gun)
		pooled_gun.position = Vector3.ZERO
		pooled_gun.rotation = Vector3.ZERO
		pooled_gun.hide()
		pooled_gun.set_process(false)
		pooled_gun.set_physics_process(false)
		gun_pool.append(pooled_gun)
	_pick_pooled_gun()
	for i in range(FLOAT_TEXT_POOL_SIZE):
		var label := Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.font_size = 40
		label.hide()
		get_tree().current_scene.add_child(label)
		float_labels.append(label)
		float_text_age.append(0.0)
		float_text_active.append(0)
	find_closest_target()

func _pick_pooled_gun() -> void:
	if gun_pool.is_empty():
		current_gun = null
		return
	current_gun = gun_pool[randi() % gun_pool.size()]
	current_gun.show()
	current_gun.set_process(true)
	current_gun.set_physics_process(true)
	current_gun.position = Vector3.ZERO
	current_gun.rotation = Vector3.ZERO
	if current_gun.has_method("pp"):
		current_gun.pp()

func _process(delta: float) -> void:
	for i in range(float_labels.size()):
		if float_text_active[i] == 0:
			continue
		float_text_age[i] += delta
		var ratio := clampf(float_text_age[i] / FLOAT_TEXT_LIFETIME, 0.0, 1.0)
		float_labels[i].position.y += delta * (1.0 / FLOAT_TEXT_LIFETIME)
		var color := float_labels[i].modulate
		color.a = 1.0 - ratio
		float_labels[i].modulate = color
		if ratio >= 1.0:
			float_labels[i].hide()
			float_text_active[i] = 0

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	if global_position.y <= -40.0:
		die()
		return
	var target_valid := is_instance_valid(target)
	var distance_sq := INF
	if target_valid:
		distance_sq = global_position.distance_squared_to(target.global_position)
	# Far off-screen units sleep their movement/AI until their stagger slot.
	if not is_on_screen and distance_sq > FAR_LOD_DISTANCE_SQ:
		if (Engine.get_physics_frames() + ai_tick_offset) % 2 != 0:
			return
		delta *= 2.0
	elif distance_sq > MID_LOD_DISTANCE_SQ and (Engine.get_physics_frames() + ai_tick_offset) % 2 != 0:
		return
	if not is_on_floor():
		velocity += get_gravity() * delta
	if (Engine.get_physics_frames() + ai_tick_offset) % AI_TICK_FRAMES == 0 or not target_valid:
		find_closest_target()
	if is_instance_valid(target):
		handle_combat_behavior(delta)
	else:
		is_moving = false
		is_shooting = false
		velocity.x = move_toward(velocity.x, 0.0, WALK_SPEED * delta)
		velocity.z = move_toward(velocity.z, 0.0, WALK_SPEED * delta)
	if not (not is_on_screen and distance_sq > FAR_LOD_DISTANCE_SQ):
		move_and_slide()
	if is_on_screen:
		update_animation()

func find_closest_target() -> void:
	var closest_dist_sq := INF
	var closest_target: Node3D
	for candidate in get_tree().get_nodes_in_group("P"):
		if is_instance_valid(candidate) and candidate is Node3D:
			var dist_sq: float = global_position.distance_squared_to(candidate.global_position)
			if dist_sq < closest_dist_sq:
				closest_dist_sq = dist_sq
				closest_target = candidate
	target = closest_target

func _compute_steering_dir(goal_pos: Vector3) -> Vector3:
	var dir := goal_pos - global_position
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		return Vector3.ZERO
	dir = dir.normalized()
	ray_tick += 1
	if ray_tick >= RAY_TICK_FRAMES:
		ray_tick = 0
		var space_state := get_world_3d().direct_space_state
		if space_state != null:
			var ray_from := global_position + Vector3.UP
			obstacle_query.from = ray_from
			obstacle_query.to = ray_from + dir * 3.2
			var hit := space_state.intersect_ray(obstacle_query)
			cached_steering_dir = dir.rotated(Vector3.UP, strafe_sign * 1.15) if not hit.is_empty() else dir
	return cached_steering_dir if ray_tick != 0 and cached_steering_dir != Vector3.ZERO else dir

func handle_combat_behavior(delta: float) -> void:
	var distance_sq := global_position.distance_squared_to(target.global_position)
	if distance_sq > attack_dist_sq:
		is_moving = true
		is_shooting = false
		is_crouching = false
		is_repositioning = false
		var direction := _compute_steering_dir(target.global_position)
		velocity.x = direction.x * WALK_SPEED
		velocity.z = direction.z * WALK_SPEED
		_safe_look_at(velocity)
		return
	if not is_repositioning:
		reposition_timer -= delta
		if reposition_timer <= 0.0:
			start_repositioning()
			reposition_timer = randf_range(2.5, 6.5)
	if is_repositioning:
		is_moving = true
		is_shooting = false
		reposition_timeout -= delta
		var direction := _compute_steering_dir(reposition_target)
		var move_spd := CROUCH_SPEED if is_crouching else WALK_SPEED
		velocity.x = direction.x * move_spd
		velocity.z = direction.z * move_spd
		_safe_look_at(velocity)
		if global_position.distance_squared_to(reposition_target) < 3.0 or reposition_timeout <= 0.0:
			is_repositioning = false
	else:
		is_moving = false
		velocity.x = move_toward(velocity.x, 0.0, WALK_SPEED * delta)
		velocity.z = move_toward(velocity.z, 0.0, WALK_SPEED * delta)
		var look_pos := target.global_position
		look_pos.y = global_position.y
		if global_position.distance_squared_to(look_pos) > 0.05:
			look_at(look_pos, Vector3.UP)
		if current_gun != null:
			var aim_target := target.global_position + Vector3(0.0, 0.95, 0.0)
			if current_gun.global_position.distance_squared_to(aim_target) > 0.2:
				var aim_dir := current_gun.global_position.direction_to(aim_target)
				if absf(aim_dir.y) < 0.98:
					current_gun.look_at(aim_target, Vector3.UP)
		stance_timer -= delta
		if stance_timer <= 0.0:
			is_crouching = randf() > 0.55
			stance_timer = randf_range(1.5, 4.0)
		fire_burst_timer -= delta
		if fire_burst_timer <= 0.0:
			is_bursting = not is_bursting
			fire_burst_timer = randf_range(0.6, 2.2) if is_bursting else randf_range(0.3, 0.9)
		if is_bursting:
			is_shooting = true
			if current_gun != null and current_gun.has_method("shoot"):
				current_gun.shoot()
				if current_gun.has_method("ep"):
					current_gun.ep()
			attack_dist_sq = 6400.0
		else:
			is_shooting = false
			attack_dist_sq = 2704.0

func _safe_look_at(move_velocity: Vector3) -> void:
	if absf(move_velocity.x) > 0.1 or absf(move_velocity.z) > 0.1:
		look_at(global_position + Vector3(move_velocity.x, 0.0, move_velocity.z), Vector3.UP)

func start_repositioning() -> void:
	is_repositioning = true
	reposition_timeout = 2.8
	is_crouching = randf() > 0.7
	strafe_sign = -1.0 if randf() < 0.5 else 1.0
	var to_target := target.global_position - global_position
	to_target.y = 0.0
	if to_target.length_squared() > 0.01:
		var side_dir := to_target.normalized().rotated(Vector3.UP, strafe_sign * PI * 0.45)
		reposition_target = global_position + side_dir * randf_range(8.0, 18.0)
	else:
		reposition_target = global_position + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12))

func dm(d: int, hit_dir: Vector3 = Vector3.ZERO) -> void:
	if is_dead:
		return
	HP -= d
	if has_node("CPUParticles3D"):
		$CPUParticles3D.emitting = true
	if is_on_screen:
		create_floating_text(d, false)
	_notify_player_hitmarker(HP <= 0)
	if HP <= 0:
		die(hit_dir)
	elif hit_dir != Vector3.ZERO and not is_moving:
		velocity += hit_dir * HIT_KNOCKBACK

func dms(d: int = 100, hit_dir: Vector3 = Vector3.ZERO) -> void:
	if is_dead:
		return
	HP -= d
	if has_node("CPUParticles3D"):
		$CPUParticles3D.emitting = true
	if is_on_screen:
		create_floating_text(d, true)
	_notify_player_hitmarker(HP <= 0)
	if HP <= 0:
		die(hit_dir)
	elif hit_dir != Vector3.ZERO:
		velocity += hit_dir * (HIT_KNOCKBACK * 1.5)

func _notify_player_hitmarker(is_kill: bool) -> void:
	if is_instance_valid(target) and target.has_method("show_hitmarker"):
		target.show_hitmarker(is_kill)

func die(hit_dir: Vector3 = Vector3.ZERO) -> void:
	if is_dead:
		return
	is_dead = true
	if is_instance_valid(body_collision):
		body_collision.set_deferred("disabled", true)
	if has_node("Decal"):
		$Decal.show()
	if has_node("AudioStreamPlayer") and not $AudioStreamPlayer.playing:
		$AudioStreamPlayer.play()
	ShopProgres.coins += 30
	ShopProgres.team_a_score += 5
	remove_from_group("E")
	remove_from_group("enemy")
	if is_instance_valid(target) and target.has_method("enemy_killed"):
		target.enemy_killed("HOSTILE_" + str(randi_range(20, 50)))
	phy_bone.active = true
	phy_bone.physical_bones_start_simulation()
	if hit_dir != Vector3.ZERO and phy_bone.get_child_count() > 0:
		var impulse := hit_dir * DEATH_FORCE
		impulse.y += DEATH_FORCE * 0.25
		var main_bone := phy_bone.get_child(0)
		if main_bone is PhysicalBone3D:
			main_bone.apply_central_impulse(impulse)
	if current_gun != null:
		current_gun.hide()
		current_gun.set_process(false)
		current_gun.set_physics_process(false)
	current_gun = null
	set_physics_process(false)

# Called by a wave/spawn manager to recycle an existing soldier without allocation.
func recycle_respawn(spawn_position: Vector3 = Vector3.ZERO) -> void:
	if is_instance_valid(phy_bone):
		phy_bone.physical_bones_stop_simulation()
		phy_bone.active = false
	if is_instance_valid(skeleton):
		skeleton.clear_bones_global_pose_override()
		skeleton.reset_bone_poses()
	global_position = spawn_position
	velocity = Vector3.ZERO
	HP = 200
	is_dead = false
	is_moving = false
	is_shooting = false
	is_crouching = false
	is_repositioning = false
	is_bursting = false
	stance_timer = 0.0
	reposition_timer = 0.0
	reposition_timeout = 0.0
	fire_burst_timer = 0.0
	off_screen_timer = 0.0
	attack_dist_sq = 2704.0
	current_anim = ""
	cached_steering_dir = Vector3.ZERO
	ray_tick = 0
	if has_node("Decal"):
		$Decal.hide()
	if has_node("CPUParticles3D"):
		$CPUParticles3D.emitting = false
	if is_instance_valid(body_collision):
		body_collision.set_deferred("disabled", false)
	add_to_group("E")
	add_to_group("enemy")
	set_physics_process(true)
	_pick_pooled_gun()
	find_closest_target()

func create_floating_text(amount: int, is_crit: bool) -> void:
	if float_labels.is_empty():
		return
	var index := -1
	for offset in range(float_labels.size()):
		var candidate := (float_text_cursor + offset) % float_labels.size()
		if float_text_active[candidate] == 0:
			index = candidate
			break
	if index < 0:
		index = float_text_cursor
	float_text_cursor = (index + 1) % float_labels.size()
	var label := float_labels[index]
	label.text = "-" + str(amount)
	label.modulate = Color(1.0, 0.1, 0.1) if is_crit else Color(1.0, 0.55, 0.0)
	label.pixel_size = 0.015 if is_crit else 0.01
	label.global_position = global_position + Vector3(randf_range(-0.5, 0.5), randf_range(1.8, 2.5), randf_range(-0.5, 0.5))
	float_text_age[index] = 0.0
	float_text_active[index] = 1
	label.show()

func _on_visible_on_screen_notifier_3d_screen_entered() -> void:
	is_on_screen = true
	if is_dead and has_node("Decal"):
		$Decal.show()
	if not is_dead and mesh:
		mesh.visible = true

func _on_visible_on_screen_notifier_3d_screen_exited() -> void:
	is_on_screen = false
	if is_dead and has_node("Decal"):
		$Decal.hide()
	if not is_dead and mesh:
		mesh.visible = false

func update_animation() -> void:
	if is_dead:
		return
	var is_reloading = current_gun != null and "is_reloading" in current_gun and current_gun.is_reloading
	var target_anim := "mixamo_com"
	if is_reloading:
		target_anim = "Reload" if is_crouching else "Reloading"
	elif is_moving:
		target_anim = "croch_walk" if is_crouching else "run_forwored"
	elif is_shooting:
		target_anim = "Crouch_fire" if is_crouching else "fire_fire"
	if current_anim != target_anim:
		current_anim = target_anim
		animation_player.play(target_anim, 0.2)

func _on_t_exlpod_area_entered(area: Area3D) -> void:
	var explosion_dir := (global_position - area.global_position).normalized()
	explosion_dir.y += 0.5
	if area.is_in_group("T_DM_R"):
		HP -= 300
		if is_on_screen:
			create_floating_text(300, true)
		_notify_player_hitmarker(HP <= 0)
		if HP <= 0:
			die(explosion_dir * 1.5)
	elif area.is_in_group("s_b"):
		HP -= 100
		if is_on_screen:
			create_floating_text(100, false)
		_notify_player_hitmarker(HP <= 0)
		if HP <= 0:
			die(explosion_dir)

extends CharacterBody3D

# ==============================================================================
# RIG & COMPONENT REFERENCES
# ==============================================================================
@onready var animation_player: AnimationPlayer = $"Rifle Aiming Idle/AnimationPlayer"
@onready var b: Node3D = $"Rifle Aiming Idle/Skeleton3D/gun_hand/b"
@onready var phy_bone: PhysicalBoneSimulator3D = $"Rifle Aiming Idle/Skeleton3D/PhysicalBoneSimulator3D"
@onready var mesh: Node3D = $"Rifle Aiming Idle/Skeleton3D"

@export var guns: Array[PackedScene]

# ==============================================================================
# COMBAT & MOVEMENT CONSTANTS (Mobile CPU Optimized)
# ==============================================================================
const HIT_KNOCKBACK: float = 4.5
const DEATH_FORCE: float = 20.0
const WALK_SPEED: float = 5.0
const CROUCH_SPEED: float = 3.0

var current_gun: Node3D = null
var HP: int = 200
var attack_distance: float = 52.0
var attack_dist_sq: float = 2704.0 # 52 * 52

var is_dead: bool = false
var off_screen_timer: float = 0.0
var is_on_screen: bool = true

var target: Node3D = null
var ai_tick_offset: int = 0 # Staggered AI updates so 20 bots never spike 1 frame!

# ==============================================================================
# LIGHTWEIGHT STEERING & AI STATES (ZERO NAVMESH NEEDED)
# ==============================================================================
var is_moving: bool = false
var is_shooting: bool = false
var is_crouching: bool = false
var stance_timer: float = 0.0

var is_repositioning: bool = false
var reposition_target: Vector3 = Vector3.ZERO
var reposition_timer: float = 0.0
var reposition_timeout: float = 0.0
var strafe_sign: float = 1.0

var fire_burst_timer: float = 0.0
var is_bursting: bool = false
var current_anim: String = ""

# Physics Raycast Query reused (Zero memory allocation per frame)
var obstacle_query: PhysicsRayQueryParameters3D

func _ready() -> void:
	phy_bone.active = false
	
	# Both groups kept so old scripts ("E") AND new Circular Radar ("enemy") work together!
	add_to_group("E")
	add_to_group("enemy")
	
	# Stagger target scanning across frames for smooth 60 FPS on Helio G85
	ai_tick_offset = randi() % 45
	strafe_sign = -1.0 if randf() < 0.5 else 1.0
	
	if has_node("CPUParticles3D"):
		$CPUParticles3D.emitting = false
	if has_node("Decal"):
		$Decal.hide()
		
	obstacle_query = PhysicsRayQueryParameters3D.new()
	obstacle_query.exclude = [get_rid()]
	
	find_closest_target()
	
	if guns.size() > 0:
		var random_gun_scene = guns.pick_random()
		current_gun = random_gun_scene.instantiate()
		b.add_child(current_gun)
		current_gun.position = Vector3.ZERO
		current_gun.rotation = Vector3.ZERO
		if current_gun.has_method("pp"):
			current_gun.pp()

func _physics_process(delta: float) -> void:
	if is_dead:
		if not is_on_screen:
			off_screen_timer += delta
			if off_screen_timer >= 5.0:
				queue_free()
		else:
			off_screen_timer = 0.0
		return
		
	# Fall-out safety net
	if global_position.y <= -40.0:
		die()
		return
		
	if not is_on_floor():
		velocity += get_gravity() * delta
		
	# Staggered target search (Every 45 frames, spread across bots)
	if (Engine.get_physics_frames() + ai_tick_offset) % 45 == 0 or not is_instance_valid(target):
		find_closest_target()
		
	if is_instance_valid(target):
		handle_combat_behavior(delta)
	else:
		is_moving = false
		is_shooting = false
		velocity.x = move_toward(velocity.x, 0.0, WALK_SPEED)
		velocity.z = move_toward(velocity.z, 0.0, WALK_SPEED)
		
	move_and_slide()
	
	# Skip animation state machine if enemy is off-screen (Saves CPU!)
	if is_on_screen:
		update_animation()

func find_closest_target() -> void:
	var all_targets = get_tree().get_nodes_in_group("P")
	var closest_dist_sq: float = INF
	var closest_target: Node3D = null
	
	for t in all_targets:
		if is_instance_valid(t) and t is Node3D:
			var dist_sq = global_position.distance_squared_to(t.global_position)
			if dist_sq < closest_dist_sq:
				closest_dist_sq = dist_sq
				closest_target = t
				
	target = closest_target

# ==============================================================================
# ZERO-NAVMESH DIRECT 3D STEERING + OBSTACLE AVOIDANCE
# ==============================================================================
func _compute_steering_dir(goal_pos: Vector3) -> Vector3:
	var dir: Vector3 = goal_pos - global_position
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		return Vector3.ZERO
	dir = dir.normalized()
	
	# Lightweight single raycast ahead (checks if a Blender house/wall is blocking path)
	var space_state = get_world_3d().direct_space_state
	if space_state:
		var ray_from = global_position + Vector3(0, 1.0, 0)
		obstacle_query.from = ray_from
		obstacle_query.to = ray_from + dir * 3.2
		var hit = space_state.intersect_ray(obstacle_query)
		if not hit.is_empty():
			# Steer 65 degrees left/right around the wall smoothly
			dir = dir.rotated(Vector3.UP, strafe_sign * 1.15)
			
	return dir

func handle_combat_behavior(delta: float) -> void:
	var distance_to_target_sq: float = global_position.distance_squared_to(target.global_position)
	
	# 1. CHASE TARGET (Outside Attack Range)
	if distance_to_target_sq > attack_dist_sq:
		is_moving = true
		is_shooting = false
		is_crouching = false
		is_repositioning = false
		
		var direction: Vector3 = _compute_steering_dir(target.global_position)
		velocity.x = direction.x * WALK_SPEED
		velocity.z = direction.z * WALK_SPEED
		_safe_look_at(velocity)
		return
		
	# 2. TACTICAL REPOSITION / STRAFE (Inside Attack Range)
	if not is_repositioning:
		reposition_timer -= delta
		if reposition_timer <= 0.0:
			start_repositioning()
			reposition_timer = randf_range(2.5, 6.5)
			
	if is_repositioning:
		is_moving = true
		is_shooting = false
		reposition_timeout -= delta
		
		var direction: Vector3 = _compute_steering_dir(reposition_target)
		var move_spd: float = CROUCH_SPEED if is_crouching else WALK_SPEED
		
		velocity.x = direction.x * move_spd
		velocity.z = direction.z * move_spd
		_safe_look_at(velocity)
		
		if global_position.distance_squared_to(reposition_target) < 3.0 or reposition_timeout <= 0.0:
			is_repositioning = false
	else:
		# 3. HOLD POSITION & BURST FIRE
		is_moving = false
		velocity.x = move_toward(velocity.x, 0.0, WALK_SPEED)
		velocity.z = move_toward(velocity.z, 0.0, WALK_SPEED)
		
		# Horizontal body aim
		var look_pos: Vector3 = target.global_position
		look_pos.y = global_position.y
		if global_position.distance_squared_to(look_pos) > 0.05:
			look_at(look_pos, Vector3.UP)
			
		# 3D gun pitch aim (Handles hills & elevation differences accurately)
		if current_gun != null:
			var aim_target: Vector3 = target.global_position + Vector3(0.0, 0.95, 0.0)
			if current_gun.global_position.distance_squared_to(aim_target) > 0.2:
				var aim_dir: Vector3 = current_gun.global_position.direction_to(aim_target)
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
				attack_dist_sq = 6400.0 # 80m suppression range while firing
		else:
			is_shooting = false
			attack_dist_sq = 2704.0 # 52m engage range

func _safe_look_at(move_velocity: Vector3) -> void:
	if absf(move_velocity.x) > 0.1 or absf(move_velocity.z) > 0.1:
		var look_pos = global_position + Vector3(move_velocity.x, 0.0, move_velocity.z)
		if global_position.distance_squared_to(look_pos) > 0.01:
			look_at(look_pos, Vector3.UP)

func start_repositioning() -> void:
	is_repositioning = true
	reposition_timeout = 2.8
	is_crouching = randf() > 0.7
	strafe_sign = -1.0 if randf() < 0.5 else 1.0
	
	# Strafe perpendicular to target so enemy dodges player bullets naturally!
	var to_target: Vector3 = (target.global_position - global_position)
	to_target.y = 0.0
	if to_target.length_squared() > 0.01:
		var side_dir: Vector3 = to_target.normalized().rotated(Vector3.UP, strafe_sign * PI * 0.45)
		reposition_target = global_position + side_dir * randf_range(8.0, 18.0)
	else:
		reposition_target = global_position + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12))

# ==============================================================================
# DAMAGE & RAGDOLL DEATH SYSTEM
# ==============================================================================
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
	
	if has_node("body"):
		$body.set_deferred("disabled", true)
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
		var impulse = hit_dir * DEATH_FORCE
		impulse.y += DEATH_FORCE * 0.25
		var main_bone = phy_bone.get_child(0)
		if main_bone is PhysicalBone3D:
			main_bone.apply_central_impulse(impulse)
			
	if current_gun:
		if current_gun.has_method("dd"):
			current_gun.dd()
		current_gun.reparent(get_parent())
		current_gun = null

# ==============================================================================
# VISUAL FX & VISIBILITY OPTIMIZATION
# ==============================================================================
func create_floating_text(amount: int, is_crit: bool) -> void:
	var dmg_label = Label3D.new()
	dmg_label.text = "-" + str(amount)
	dmg_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	dmg_label.no_depth_test = true
	dmg_label.font_size = 40
	
	if is_crit:
		dmg_label.modulate = Color(1.0, 0.1, 0.1)
		dmg_label.pixel_size = 0.015
	else:
		dmg_label.modulate = Color(1.0, 0.55, 0.0)
		dmg_label.pixel_size = 0.01
		
	get_tree().current_scene.add_child(dmg_label)
	var random_offset = Vector3(randf_range(-0.5, 0.5), randf_range(1.8, 2.5), randf_range(-0.5, 0.5))
	dmg_label.global_position = global_position + random_offset
	
	var tw = create_tween().set_parallel(true)
	tw.tween_property(dmg_label, "global_position", dmg_label.global_position + Vector3(0, 1.0, 0), 0.75)
	tw.tween_property(dmg_label, "modulate:a", 0.0, 0.75)
	tw.set_parallel(false)
	tw.tween_callback(dmg_label.queue_free)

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
	var is_reloading: bool = false
	if current_gun != null and "is_reloading" in current_gun:
		is_reloading = current_gun.is_reloading
		
	var target_anim: String = ""
	if is_reloading:
		target_anim = "Reload" if is_crouching else "Reloading"
	elif is_moving:
		target_anim = "croch_walk" if is_crouching else "run_forwored"
	elif is_shooting and not is_moving:
		target_anim = "Crouch_fire" if is_crouching else "fire_fire"
	else:
		target_anim = "mixamo_com"
		
	if current_anim != target_anim:
		current_anim = target_anim
		animation_player.play(target_anim, 0.2)

func _on_t_exlpod_area_entered(area: Area3D) -> void:
	var explosion_dir = (global_position - area.global_position).normalized()
	explosion_dir.y += 0.5
	
	if area.is_in_group("T_DM_R"):
		HP -= 300
		if is_on_screen: create_floating_text(300, true)
		_notify_player_hitmarker(HP <= 0)
		if HP <= 0:
			die(explosion_dir * 1.5)
	elif area.is_in_group("s_b"):
		HP -= 100
		if is_on_screen: create_floating_text(100, false)
		_notify_player_hitmarker(HP <= 0)
		if HP <= 0:
			die(explosion_dir)

extends CharacterBody3D

# ==============================================================================
# 3D RIG & SKELETON REFERENCES
# ==============================================================================
@onready var head: Node3D = $"Rifle Aiming Idle/Skeleton3D/head"
@onready var hand: RayCast3D = $"Rifle Aiming Idle/Skeleton3D/head/Hand"
@onready var gun_hand: Node3D = $"Rifle Aiming Idle/Skeleton3D/head/Hand_node"
@onready var camera: Camera3D = $"Rifle Aiming Idle/Skeleton3D/head/Camera3D"
@onready var death_camera: Camera3D = $"Rifle Aiming Idle/Skeleton3D/PhysicalBoneSimulator3D/Physical Bone mixamorig_Head/SpringArm3D/Camera3D"

@onready var skeleton: Skeleton3D = $"Rifle Aiming Idle/Skeleton3D"
@onready var ragdoll_sim: PhysicalBoneSimulator3D = $"Rifle Aiming Idle/Skeleton3D/PhysicalBoneSimulator3D"

# ==============================================================================
# COMBAT, SMOOTH MOVEMENT & TACTICAL SLIDE CONSTANTS
# ==============================================================================
const WALK_SPEED: float = 5.6
const SPRINT_SPEED: float = 8.6
const GROUND_ACCEL: float = 44.0
const GROUND_DECEL: float = 38.0
const AIR_ACCEL: float = 16.0

const SLIDE_SPEED: float = 12.2
const SLIDE_DURATION: float = 0.65
const SLIDE_COOLDOWN: float = 0.80
const JUMP_VELOCITY: float = 4.9

const MAX_HEALTH: int = 500
const MAX_ARMOR: int = 100
const HUD_SAVE_PATH: String = "user://hud_layout.cfg"

# ==============================================================================
# FIRE-ONLY SILKY AIM ASSIST CONSTANTS (Activates ONLY when Firing!)
# ==============================================================================
const AIM_ASSIST_MAX_RANGE_SQ: float = 7225.0 # 85m max lock distance
const AIM_ASSIST_CONE_COS: float = 0.948      # Smooth magnetic lock cone
const AIM_ASSIST_SMOOTH_SPEED: float = 6.2    # Silky smooth tracking (no harsh snap)
const AIM_ASSIST_SLIDE_SPEED: float = 9.8     # Crisp smooth tracking while sliding + firing

var aim_assist_enabled: bool = true
var assisted_target: Node3D = null
var is_dragging_aim: bool = false

var base_sensitivity: float = 0.26
var health: int = MAX_HEALTH
var armor: int = MAX_ARMOR
var is_sprinting: bool = false

var target_yaw: float = 0.0
var target_pitch: float = 0.0

var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0

var is_sliding: bool = false
var slide_timer: float = 0.0
var slide_cooldown_timer: float = 0.0
var slide_dir: Vector3 = Vector3.ZERO

var last_displayed_health: int = -1
var last_displayed_coins: int = -1
var last_weapon_str: String = ""

var gun_in_hand: Node3D = null
var is_dead: bool = false
var in_tank: bool = false
var current_tank: Node3D = null
var original_parent: Node = null
var spawn_origin: Vector3

var original_camera_pos: Vector3
var original_scope_pos: Vector3
var aim_tween: Tween = null

# ==============================================================================
# PROCEDURAL CAMERA ANIMATION & FOOTSTEP CADENCE
# ==============================================================================
var bob_timer: float = 0.0
var last_step_phase: int = 0
var cam_anim_offset: Vector3 = Vector3.ZERO
var cam_anim_rot: Vector3 = Vector3.ZERO
var cam_kick_pos: Vector3 = Vector3.ZERO
var cam_kick_rot: Vector3 = Vector3.ZERO
var was_on_floor: bool = true

# Scope Sway & Inbuilt Sniper Optic
var is_aiming_scope: bool = false
var time_passed: float = 0.0
var sway_speed: float = 0.85
var sway_amount: float = 0.14
var sniper_scope_overlay: Control
var scope_zoom_lbl: Label
var scope_range_lbl: Label
var scope_zoom_panel: PanelContainer

# Multi-Touch Controls State
var joy_touch_idx: int = -1
var look_touch_idx: int = -1
var right_fire_touch_idx: int = -1
var joy_vector: Vector2 = Vector2.ZERO
var is_firing_right: bool = false
var is_firing_left: bool = false
var is_aim_toggled: bool = false

# Killer Inspection Cam State
var last_attacker: Node3D = null
var last_attacker_name: String = "HOSTILE SNIPER"
var killer_cam: Camera3D = null
var is_inspecting_killer: bool = false

# ==============================================================================
# INBUILT PROCEDURAL AUDIO ENGINE (Zero External WAV/OGG Needed!)
# ==============================================================================
var sfx_player: AudioStreamPlayer
var sfx_playback: AudioStreamGeneratorPlayback
const SFX_MIX_RATE: float = 22050.0

# ==============================================================================
# AAA INBUILT HUD, WAR SHADER, LOUD COMBAT CAPTIONS & CUSTOMIZER
# ==============================================================================
var hud_layer: CanvasLayer
var hud_root: Control

var war_shader_rect: ColorRect
var war_shader_mat: ShaderMaterial
var shock_intensity: float = 0.0

var radar_container: Panel
var radar_view: Control
var status_panel: PanelContainer
var health_bar: ProgressBar
var armor_bar: ProgressBar
var health_lbl: Label
var coins_lbl: Label
var weapon_status_lbl: Label

var damage_dir_control: Control
var last_hit_world_dir: Vector3 = Vector3.ZERO
var damage_indicator_alpha: float = 0.0
var crosshair_root: Control
var ch_top: ColorRect
var ch_bottom: ColorRect
var ch_left: ColorRect
var ch_right: ColorRect
var hitmarker_root: Control
var crosshair_spread: float = 8.0

var scope_zoom_slider: VSlider
var kill_feed_container: VBoxContainer
var center_msg_container: VBoxContainer
var killer_banner: PanelContainer
var killer_banner_lbl: Label

# Full-Form Loud Tactical Battle Shoutout Caption Banner
var shoutout_panel: PanelContainer
var shoutout_lbl: Label
var shoutout_tween: Tween = null
var kill_streak: int = 0

var joy_base: Panel
var joy_knob: Panel
var btn_fire: Button
var btn_fire_left: Button
var btn_aim: Button
var btn_jump: Button
var btn_action: Button
var btn_reload: Button
var btn_sprint: Button
var btn_radio: Button
var btn_hud_edit: Button
var btn_exit_tank: Button

var walkie_overlay: ColorRect
var walkie_items_vbox: VBoxContainer
var walkie_coins_lbl: Label
var walkie_equipped_lbl: Label
var walkie_drop_btn: Button
var current_shop_filter: String = "ALL"
var radar_tick: float = 0.0

var is_customizing_hud: bool = false
var customizer_panel: PanelContainer
var customizable_widgets: Dictionary = {}
var default_hud_transforms: Dictionary = {}
var selected_widget_key: String = ""
var dragging_widget_key: String = ""
var drag_offset: Vector2 = Vector2.ZERO
var scale_slider: HSlider
var alpha_slider: HSlider
var selected_lbl: Label
var aim_assist_toggle_btn: Button

const KILL_SHOUTOUTS: Array[String] = [
	'ALPHA-1: "TARGET ELIMINATED! AREA CLEAR, MOVING FORWARD!"',
	'ALPHA-1: "HOSTILE DOWN! ONE LESS THREAT ON THE FIELD!"',
	'ALPHA-1: "TANGO NEUTRALIZED! KEEP THE PRESSURE ON!"',
	'ALPHA-1: "DIRECT HIT! ENEMY SOLDIER TAKEN OUT OF ACTION!"',
	'ALPHA-1: "CONFIRM KILL! SECTOR ADVANCING, WATCH YOUR SIX!"'
]

const STREAK_SHOUTOUTS: Array[String] = [
	'ALPHA-1: "DOUBLE KILL! THEY CANNOT STOP OUR ADVANCE!"',
	'ALPHA-1: "TRIPLE KILL! DOMINATING THE DESERT OUTPOST!"',
	'ALPHA-1: "UNSTOPPABLE! ALL HOSTILES FALLING BACK!"'
]

const SHOP_ITEMS: Array[Dictionary] = [
	{"id": 0, "cat": "SUPPORT", "tag": "AMMO", "name": "AMMO SUPPLY CRATE (+50 RDS)", "spec": "REFILLS EQUIPPED MAGAZINE RESERVE", "price": 50, "path": ""},
	{"id": 5, "cat": "SNIPER", "tag": "SNIPER", "name": "M24 TACTICAL SNIPER RIFLE", "spec": "8X-12X OPTIC | HIGH VELOCITY 7.62MM", "price": 0, "path": "res://Guns/sniper_rifle.res"},
	{"id": 1, "cat": "RIFLE", "tag": "AR", "name": "AK-47 ASSAULT RIFLE", "spec": "HIGH IMPACT | MEDIUM RANGE AUTO", "price": 0, "path": "res://Guns/assault_rifle_ak_47.tscn"},
	{"id": 3, "cat": "RIFLE", "tag": "AR", "name": "M4A1 CARBINE PRO", "spec": "LOW RECOIL | PRECISION BURST/AUTO", "price": 0, "path": "res://Guns/assault_rifle_2_2.res"},
	{"id": 9, "cat": "RIFLE", "tag": "AR", "name": "SCAR-L BATTLE RIFLE", "spec": "HEAVY BARREL | ARMOR PIERCING", "price": 0, "path": "res://Guns/scar.res"},
	{"id": 8, "cat": "RIFLE", "tag": "DMR", "name": "STV HEAVY RIFLE", "spec": "LONG RANGE | HIGH STOPPING POWER", "price": 0, "path": "res://Guns/stv.res"},
	{"id": 2, "cat": "SMG", "tag": "SMG", "name": "UMP-45 TACTICAL SMG", "spec": "HIGH MOBILITY | .45 ACP CQB", "price": 0, "path": "res://Guns/smg_ump.res"},
	{"id": 10, "cat": "SMG", "tag": "SMG", "name": "MP5 CQB SMG", "spec": "RAPID FIRE | CLOSE QUARTERS", "price": 0, "path": "res://Guns/smg_mp_5.res"},
	{"id": 11, "cat": "SMG", "tag": "SMG", "name": "P90 SPEC-OPS SMG", "spec": "50-RD MAG | HIGH FIRE RATE", "price": 0, "path": "res://Guns/smg_p_90.res"},
	{"id": 6, "cat": "SMG", "tag": "SG", "name": "COMBAT BREACHER SHOTGUN", "spec": "DEVASTATING POINT-BLANK SPREAD", "price": 0, "path": "res://Guns/shoot_gun.res"},
	{"id": 4, "cat": "SMG", "tag": "PISTOL", "name": "DESERT SIDEARM PISTOL", "spec": "LIGHTWEIGHT | FAST DRAW", "price": 0, "path": "res://Guns/pistol.res"},
	{"id": 7, "cat": "SUPPORT", "tag": "ARMOR", "name": "AIR-DROP HEAVY BATTLE TANK", "spec": "MAIN CANNON + COAXIAL MG SUPPORT", "price": 1000, "path": "res://TankA/tank_a.res"}
]

func _ready() -> void:
	original_parent = get_parent()
	spawn_origin = global_position
	target_yaw = rotation.y
	target_pitch = head.rotation.x
	
	if has_node("Decal"):
		$Decal.hide()
	
	original_camera_pos = camera.position
	ragdoll_sim.active = false
	
	killer_cam = Camera3D.new()
	killer_cam.name = "KillerInspectCamera"
	killer_cam.fov = 55.0
	killer_cam.current = false
	add_child(killer_cam)
	
	camera.current = true
	death_camera.current = false
	
	_init_inbuilt_procedural_audio()
	_build_aaa_tactical_hud()
	_build_inbuilt_sniper_scope()
	_build_walkie_talkie_shop()
	_build_hud_customizer_ui()
	
	await get_tree().process_frame
	_capture_default_hud_layout()
	_load_hud_layout()

# ==============================================================================
# INBUILT PROCEDURAL SOUND SYNTHESIZER (Walk, Run, Jump, Land, Slide, Scope, Comms)
# ==============================================================================
func _init_inbuilt_procedural_audio() -> void:
	sfx_player = AudioStreamPlayer.new()
	sfx_player.name = "InbuiltProceduralSFX"
	var gen = AudioStreamGenerator.new()
	gen.mix_rate = SFX_MIX_RATE
	gen.buffer_length = 0.45
	sfx_player.stream = gen
	sfx_player.volume_db = -4.0
	add_child(sfx_player)
	sfx_player.play()
	sfx_playback = sfx_player.get_stream_playback()

func _play_inbuilt_sfx(sfx_type: String) -> void:
	if sfx_playback == null:
		return
	var frames_avail: int = sfx_playback.get_frames_available()
	if frames_avail <= 0:
		return
		
	var count: int = 0
	match sfx_type:
		"step_walk":
			count = mini(frames_avail, int(SFX_MIX_RATE * 0.065))
			for i in range(count):
				var t: float = float(i) / SFX_MIX_RATE
				var env: float = exp(-t * 55.0)
				var sand_grit: float = randf_range(-1.0, 1.0) * 0.45
				var thud: float = sin(TAU * 95.0 * t) * 0.55
				var sample: float = (sand_grit + thud) * env * 0.42
				sfx_playback.push_frame(Vector2(sample, sample))
		"step_run":
			count = mini(frames_avail, int(SFX_MIX_RATE * 0.075))
			for i in range(count):
				var t: float = float(i) / SFX_MIX_RATE
				var env: float = exp(-t * 48.0)
				var sand_grit: float = randf_range(-1.0, 1.0) * 0.55
				var thud: float = sin(TAU * 125.0 * t) * 0.65
				var sample: float = (sand_grit + thud) * env * 0.58
				sfx_playback.push_frame(Vector2(sample, sample))
		"jump":
			count = mini(frames_avail, int(SFX_MIX_RATE * 0.14))
			for i in range(count):
				var t: float = float(i) / SFX_MIX_RATE
				var env: float = sin(PI * (t / 0.14))
				var freq: float = lerpf(130.0, 290.0, t / 0.14)
				var whoosh: float = randf_range(-1.0, 1.0) * 0.25
				var sample: float = (sin(TAU * freq * t) * 0.5 + whoosh) * env * 0.48
				sfx_playback.push_frame(Vector2(sample, sample))
		"land":
			count = mini(frames_avail, int(SFX_MIX_RATE * 0.15))
			for i in range(count):
				var t: float = float(i) / SFX_MIX_RATE
				var env: float = exp(-t * 28.0)
				var bass: float = sin(TAU * lerpf(110.0, 48.0, t / 0.15) * t) * 0.75
				var gravel: float = randf_range(-1.0, 1.0) * 0.45
				var sample: float = (bass + gravel) * env * 0.65
				sfx_playback.push_frame(Vector2(sample, sample))
		"slide":
			count = mini(frames_avail, int(SFX_MIX_RATE * 0.38))
			for i in range(count):
				var t: float = float(i) / SFX_MIX_RATE
				var env: float = (1.0 - (t / 0.38)) * minf(1.0, t * 25.0)
				var sand_skid: float = randf_range(-1.0, 1.0) * 0.75
				var low_scrape: float = sin(TAU * 145.0 * t) * 0.35
				var sample: float = (sand_skid + low_scrape) * env * 0.62
				sfx_playback.push_frame(Vector2(sample, sample))
		"scope_click":
			count = mini(frames_avail, int(SFX_MIX_RATE * 0.045))
			for i in range(count):
				var t: float = float(i) / SFX_MIX_RATE
				var env: float = exp(-t * 95.0)
				var click: float = sin(TAU * 1850.0 * t) * 0.6 + randf_range(-0.3, 0.3)
				var sample: float = click * env * 0.45
				sfx_playback.push_frame(Vector2(sample, sample))
		"radio_beep":
			count = mini(frames_avail, int(SFX_MIX_RATE * 0.12))
			for i in range(count):
				var t: float = float(i) / SFX_MIX_RATE
				var freq: float = 980.0 if t < 0.06 else 1320.0
				var sample: float = sin(TAU * freq * t) * 0.32
				sfx_playback.push_frame(Vector2(sample, sample))

# ==============================================================================
# MULTI-TOUCH INPUT
# ==============================================================================
func _is_touch_over_non_fire_button(pos: Vector2) -> bool:
	var buttons_to_check: Array[Control] = [
		btn_fire_left, btn_sprint, btn_radio, btn_hud_edit,
		btn_aim, btn_jump, btn_action, btn_reload
	]
	for b in buttons_to_check:
		if is_instance_valid(b) and b.visible:
			var rect := Rect2(b.global_position, b.size * b.scale)
			if rect.grow(6.0).has_point(pos):
				return true
	if is_instance_valid(scope_zoom_panel) and scope_zoom_panel.visible:
		var z_rect := Rect2(scope_zoom_panel.global_position, scope_zoom_panel.size).grow(12.0)
		if z_rect.has_point(pos):
			return true
	return false

func _apply_aim_drag(rel: Vector2) -> void:
	is_dragging_aim = true
	var zoom_factor: float = 1.0
	if is_aiming_scope:
		zoom_factor = clampf(camera.fov / 80.0, 0.10, 0.42)
	elif is_aim_toggled:
		zoom_factor = 0.52
		
	var sticky_mult: float = 0.72 if is_instance_valid(assisted_target) else 1.0
	var eff_sens: float = base_sensitivity * zoom_factor * sticky_mult
	
	target_yaw -= deg_to_rad(rel.x * eff_sens)
	target_pitch = clampf(target_pitch - deg_to_rad(rel.y * eff_sens), deg_to_rad(-65.0), deg_to_rad(72.0))

func _input(event: InputEvent) -> void:
	if is_customizing_hud or is_dead or in_tank or walkie_overlay.visible:
		return
		
	var half_screen_x: float = get_viewport().get_visible_rect().size.x * 0.45
	
	if event is InputEventScreenTouch:
		if event.pressed:
			if _is_touch_over_non_fire_button(event.position):
				return
				
			var fire_rect := Rect2(btn_fire.global_position, btn_fire.size * btn_fire.scale).grow(8.0)
			if fire_rect.has_point(event.position) and right_fire_touch_idx == -1:
				right_fire_touch_idx = event.index
				is_firing_right = true
				if look_touch_idx == -1:
					look_touch_idx = event.index
				return
				
			var joy_rect := Rect2(joy_base.global_position, joy_base.size * joy_base.scale).grow(45.0)
			if (joy_rect.has_point(event.position) or (event.position.x < half_screen_x and event.position.y > 220.0)) and joy_touch_idx == -1:
				joy_touch_idx = event.index
				_update_joystick(event.position)
			elif event.position.x >= half_screen_x and event.position.y > 95.0 and look_touch_idx == -1:
				look_touch_idx = event.index
		else:
			if event.index == right_fire_touch_idx:
				right_fire_touch_idx = -1
				is_firing_right = false
			if event.index == joy_touch_idx:
				joy_touch_idx = -1
				joy_vector = Vector2.ZERO
				joy_knob.position = Vector2(45, 45)
			if event.index == look_touch_idx:
				look_touch_idx = -1
				is_dragging_aim = false
				
	elif event is InputEventScreenDrag:
		if event.index == joy_touch_idx:
			_update_joystick(event.position)
		elif event.index == look_touch_idx or event.index == right_fire_touch_idx:
			_apply_aim_drag(event.relative)

func _update_joystick(touch_pos: Vector2) -> void:
	var center: Vector2 = joy_base.global_position + (Vector2(70, 70) * joy_base.scale)
	var delta_vec: Vector2 = (touch_pos - center) / joy_base.scale
	var max_radius: float = 52.0
	if delta_vec.length() > max_radius:
		delta_vec = delta_vec.normalized() * max_radius
	joy_knob.position = Vector2(45, 45) + delta_vec
	joy_vector = delta_vec / max_radius

# ==============================================================================
# FIRE-ONLY SILKY AIM ASSIST (Activates ONLY when Firing!)
# ==============================================================================
func _find_best_aim_assist_target() -> Node3D:
	if not aim_assist_enabled or camera == null:
		return null
		
	var cam_pos: Vector3 = camera.global_position
	var cam_fwd: Vector3 = -camera.global_transform.basis.z.normalized()
	var best_score: float = AIM_ASSIST_CONE_COS
	var best_enemy: Node3D = null
	
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or not (e is Node3D) or not e.visible:
			continue
		if "is_dead" in e and e.is_dead:
			continue
			
		var aim_pt: Vector3 = e.global_position + Vector3(0.0, 1.05, 0.0)
		var to_e: Vector3 = aim_pt - cam_pos
		var dist_sq: float = to_e.length_squared()
		if dist_sq > AIM_ASSIST_MAX_RANGE_SQ or dist_sq < 0.5:
			continue
			
		var dot_val: float = cam_fwd.dot(to_e.normalized())
		if dot_val > best_score:
			best_score = dot_val
			best_enemy = e
			
	return best_enemy

func _apply_aim_assist(delta: float, is_firing_now: bool) -> void:
	if not aim_assist_enabled or not is_firing_now or gun_in_hand == null:
		assisted_target = null
		_set_crosshair_color(Color("#4cd964"))
		return
		
	assisted_target = _find_best_aim_assist_target()
	if not is_instance_valid(assisted_target):
		_set_crosshair_color(Color("#4cd964"))
		return
		
	_set_crosshair_color(Color("#ff3b30"))
	
	var aim_pt: Vector3 = assisted_target.global_position + Vector3(0.0, 1.05, 0.0)
	var cam_pos: Vector3 = camera.global_position
	var flat_vec := Vector3(aim_pt.x - global_position.x, 0.0, aim_pt.z - global_position.z)
	if flat_vec.length_squared() < 0.01:
		return
		
	var desired_yaw: float = atan2(-flat_vec.x, -flat_vec.z)
	var dy: float = aim_pt.y - cam_pos.y
	var horiz_dist: float = Vector2(aim_pt.x - cam_pos.x, aim_pt.z - cam_pos.z).length()
	var desired_pitch: float = clampf(atan2(dy, horiz_dist), deg_to_rad(-65.0), deg_to_rad(72.0))
	
	var pull_rate: float = AIM_ASSIST_SLIDE_SPEED if is_sliding else AIM_ASSIST_SMOOTH_SPEED
	if is_dragging_aim:
		pull_rate *= 0.40
		
	var smooth_weight: float = 1.0 - exp(-pull_rate * delta)
	target_yaw = lerp_angle(target_yaw, desired_yaw, smooth_weight)
	target_pitch = lerpf(target_pitch, desired_pitch, smooth_weight)

func _set_crosshair_color(col: Color) -> void:
	if ch_top.color != col:
		ch_top.color = col
		ch_bottom.color = col
		ch_left.color = col
		ch_right.color = col

# ==============================================================================
# SMOOTH AIM & COMBAT LOOP
# ==============================================================================
func _process(delta: float) -> void:
	if is_dead or in_tank or is_customizing_hud:
		return
	var rot_smooth: float = 1.0 - exp(-26.0 * delta)
	rotation.y = lerp_angle(rotation.y, target_yaw, rot_smooth)
	head.rotation.x = lerpf(head.rotation.x, target_pitch, rot_smooth)

func _physics_process(delta: float) -> void:
	_update_war_screen_shader(delta)
	
	if slide_cooldown_timer > 0.0:
		slide_cooldown_timer -= delta
	if jump_buffer_timer > 0.0:
		jump_buffer_timer -= delta
		
	if global_position.y <= -40.0:
		trigger_death()
		
	if in_tank:
		if Input.is_action_just_pressed("ui_cancel"):
			out_tk()
		return
		
	if is_dead:
		if not is_on_floor():
			velocity += get_gravity() * delta
		move_and_slide()
		
		if is_inspecting_killer and is_instance_valid(last_attacker):
			var target_focus: Vector3 = last_attacker.global_position + Vector3(0.0, 1.3, 0.0)
			var cam_goal: Vector3 = target_focus - last_attacker.global_transform.basis.z * 4.5 + Vector3(0.0, 1.2, 0.0)
			killer_cam.global_position = killer_cam.global_position.lerp(cam_goal, delta * 3.5)
			if killer_cam.global_position.distance_squared_to(target_focus) > 0.2:
				killer_cam.look_at(target_focus, Vector3.UP)
		return
		
	if health != last_displayed_health:
		last_displayed_health = health
		health_bar.value = health
		armor_bar.value = armor
		health_lbl.text = "HP %d / %d" % [maxi(health, 0), MAX_HEALTH]
		
	if ShopProgres.coins != last_displayed_coins:
		last_displayed_coins = ShopProgres.coins
		coins_lbl.text = "🪙 %d" % ShopProgres.coins
		if is_instance_valid(walkie_coins_lbl):
			walkie_coins_lbl.text = "CREDITS: 🪙 %d" % ShopProgres.coins
		
	_update_weapon_ammo_hud()
	_update_context_action_button()
	
	radar_tick += delta
	if radar_tick >= 0.066:
		radar_tick = 0.0
		radar_view.queue_redraw()
		if is_aiming_scope:
			_update_sniper_rangefinder()
	
	if damage_indicator_alpha > 0.0:
		damage_indicator_alpha = maxf(0.0, damage_indicator_alpha - delta * 1.1)
		damage_dir_control.modulate.a = damage_indicator_alpha
		_update_damage_arc_angle()
	
	var target_spread: float = 4.0 if is_aim_toggled else (14.0 if velocity.length() > 1.0 else 8.0)
	crosshair_spread = lerpf(crosshair_spread, target_spread, delta * 14.0)
	_apply_crosshair_spread()
	
	# Inbuilt Sniper Scope Breathing Sway & Dynamic Zoom FOV
	if is_aiming_scope:
		if gun_in_hand == null or not _is_sniper_weapon(gun_in_hand):
			handle_aim(false)
		else:
			time_passed += delta
			var sway_x: float = cos(time_passed * sway_speed) * (sway_amount * 0.012)
			var sway_y: float = sin(time_passed * sway_speed * 2.0) * (sway_amount * 0.008)
			target_yaw += sway_x * delta * 8.0
			target_pitch = clampf(target_pitch + sway_y * delta * 8.0, deg_to_rad(-65.0), deg_to_rad(72.0))
			
			var desired_fov: float = clampf(scope_zoom_slider.value, 8.0, 32.0)
			camera.fov = lerpf(camera.fov, desired_fov, delta * 14.0)
			if is_instance_valid(scope_zoom_lbl):
				var mag: float = 80.0 / maxf(camera.fov, 1.0)
				scope_zoom_lbl.text = "MAG: %.1fX" % mag
	
	var on_floor_now: bool = is_on_floor()
	if on_floor_now:
		coyote_timer = 0.12
		if not was_on_floor:
			_play_camera_land_anim()
			_play_inbuilt_sfx("land")
	else:
		coyote_timer -= delta
		velocity += get_gravity() * delta
	was_on_floor = on_floor_now
	
	if jump_buffer_timer > 0.0 and coyote_timer > 0.0:
		jump_buffer_timer = 0.0
		coyote_timer = 0.0
		_execute_jump_or_slide()
		
	var firing_active: bool = is_firing_right or is_firing_left or Input.is_action_pressed("ui_copy")
	_apply_aim_assist(delta, firing_active)
	
	if gun_in_hand != null and firing_active:
		if gun_in_hand.has_method("shoot") and gun_in_hand.can_fire:
			gun_in_hand.shoot()
			crosshair_spread = minf(crosshair_spread + 5.0, 24.0)
			apply_camera_shake()
			
	var move_input: Vector2 = joy_vector
	if move_input.length_squared() < 0.01:
		move_input = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		
	if is_sliding:
		slide_timer -= delta
		var slide_ratio: float = clampf(slide_timer / SLIDE_DURATION, 0.0, 1.0)
		var cur_slide_spd: float = lerpf(WALK_SPEED, SLIDE_SPEED, slide_ratio)
		velocity.x = slide_dir.x * cur_slide_spd
		velocity.z = slide_dir.z * cur_slide_spd
		if slide_timer <= 0.0:
			is_sliding = false
			btn_jump.text = "JUMP"
	else:
		var active_speed: float = SPRINT_SPEED if (is_sprinting and not is_aim_toggled) else WALK_SPEED
		var accel: float = GROUND_ACCEL if on_floor_now else AIR_ACCEL
		if move_input.length_squared() > 0.01:
			var direction := (transform.basis * Vector3(move_input.x, 0.0, move_input.y)).normalized()
			velocity.x = move_toward(velocity.x, direction.x * active_speed, accel * delta)
			velocity.z = move_toward(velocity.z, direction.z * active_speed, accel * delta)
		else:
			var decel: float = GROUND_DECEL if on_floor_now else (AIR_ACCEL * 0.5)
			velocity.x = move_toward(velocity.x, 0.0, decel * delta)
			velocity.z = move_toward(velocity.z, 0.0, decel * delta)
			
		var horiz_spd: float = Vector2(velocity.x, velocity.z).length()
		if is_sprinting and horiz_spd > (WALK_SPEED + 0.5) and on_floor_now and slide_cooldown_timer <= 0.0 and not is_aim_toggled:
			btn_jump.text = "SLIDE"
		else:
			btn_jump.text = "JUMP"
			
	move_and_slide()
	_update_procedural_camera_animation(delta, move_input, on_floor_now)

# ==============================================================================
# TACTICAL SLIDE & JUMP TRIGGER
# ==============================================================================
func _start_tactical_slide() -> void:
	is_sliding = true
	slide_timer = SLIDE_DURATION
	slide_cooldown_timer = SLIDE_COOLDOWN
	handle_aim(false)
	
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	if horiz_vel.length_squared() > 0.1:
		slide_dir = horiz_vel.normalized()
	else:
		slide_dir = -global_transform.basis.z.normalized()
		
	cam_kick_pos.z = 0.08
	cam_kick_rot.x = deg_to_rad(5.0)
	btn_jump.text = "JUMP"
	_play_inbuilt_sfx("slide")
	show_loud_battle_caption('ALPHA-1: "SLIDING IN! COVER ME!"', Color("#f0a500"))

func _on_jump_btn_pressed() -> void:
	if is_dead or in_tank:
		return
	jump_buffer_timer = 0.14
	if coyote_timer > 0.0 or is_sliding:
		jump_buffer_timer = 0.0
		coyote_timer = 0.0
		_execute_jump_or_slide()

func _execute_jump_or_slide() -> void:
	if is_sliding:
		is_sliding = false
		velocity.y = JUMP_VELOCITY * 1.05
		_play_camera_jump_anim()
		_play_inbuilt_sfx("jump")
		return
		
	var horiz_spd: float = Vector2(velocity.x, velocity.z).length()
	if is_sprinting and horiz_spd > (WALK_SPEED + 0.5) and is_on_floor() and slide_cooldown_timer <= 0.0 and not is_aim_toggled:
		_start_tactical_slide()
		return
		
	velocity.y = JUMP_VELOCITY
	_play_camera_jump_anim()
	_play_inbuilt_sfx("jump")

# ==============================================================================
# PROCEDURAL CAMERA ANIMATIONS + INBUILT FOOTSTEP AUDIO SYNC
# ==============================================================================
func _update_procedural_camera_animation(delta: float, move_input: Vector2, on_floor_now: bool) -> void:
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	var is_running: bool = is_sprinting and horiz_speed > (WALK_SPEED + 0.8) and not is_aim_toggled
	
	var target_bob_offset := Vector3.ZERO
	var target_bob_rot := Vector3.ZERO
	
	if is_sliding:
		target_bob_offset = Vector3(0.08, -0.58, 0.0)
		target_bob_rot = Vector3(deg_to_rad(4.0), 0.0, deg_to_rad(-11.0))
	elif on_floor_now and horiz_speed > 0.4:
		var bob_freq: float = 15.5 if is_running else 9.5
		var bob_amp_y: float = 0.065 if is_running else 0.032
		var bob_amp_x: float = 0.045 if is_running else 0.020
		var roll_tilt: float = -move_input.x * (0.045 if is_running else 0.022)
		var forward_pitch: float = -0.035 if is_running else -0.010
		
		bob_timer += delta * bob_freq
		
		var step_phase: int = int(floor(bob_timer / PI))
		if step_phase != last_step_phase:
			last_step_phase = step_phase
			_play_inbuilt_sfx("step_run" if is_running else "step_walk")
			
		target_bob_offset.x = cos(bob_timer * 0.5) * bob_amp_x
		target_bob_offset.y = absf(sin(bob_timer)) * bob_amp_y - (bob_amp_y * 0.5)
		target_bob_rot.z = roll_tilt + sin(bob_timer * 0.5) * (0.018 if is_running else 0.008)
		target_bob_rot.x = forward_pitch
	else:
		bob_timer = 0.0
		last_step_phase = 0
		var breath: float = sin(Time.get_ticks_msec() * 0.0025)
		target_bob_offset.y = breath * 0.008
		target_bob_rot.x = breath * 0.004
		
	if is_aim_toggled and not is_sliding:
		target_bob_offset *= 0.25
		target_bob_rot *= 0.25
		
	var lerp_spd: float = 14.0 if is_sliding else 11.0
	cam_anim_offset = cam_anim_offset.lerp(target_bob_offset, delta * lerp_spd)
	cam_anim_rot = cam_anim_rot.lerp(target_bob_rot, delta * lerp_spd)
	
	cam_kick_pos = cam_kick_pos.lerp(Vector3.ZERO, delta * 12.0)
	cam_kick_rot = cam_kick_rot.lerp(Vector3.ZERO, delta * 11.0)
	
	camera.position = original_camera_pos + cam_anim_offset + cam_kick_pos
	camera.rotation = cam_anim_rot + cam_kick_rot

func _play_camera_jump_anim() -> void:
	cam_kick_pos.y = 0.09
	cam_kick_rot.x = deg_to_rad(4.5)
	cam_kick_rot.z = deg_to_rad(randf_range(-2.0, 2.0))

func _play_camera_land_anim() -> void:
	cam_kick_pos.y = -0.14
	cam_kick_rot.x = deg_to_rad(-6.5)
	cam_kick_rot.z = deg_to_rad(randf_range(-3.0, 3.0))

func _play_camera_hit_anim() -> void:
	cam_kick_pos += Vector3(randf_range(-0.06, 0.06), randf_range(-0.05, 0.05), 0.06)
	cam_kick_rot.x += deg_to_rad(randf_range(3.5, 7.0))
	cam_kick_rot.z += deg_to_rad([-6.5, 6.5].pick_random())

func _play_camera_die_anim() -> void:
	var tw = create_tween().set_parallel(true)
	tw.tween_property(camera, "position", original_camera_pos + Vector3(0.0, -0.35, 0.1), 0.45)
	tw.tween_property(camera, "rotation", Vector3(deg_to_rad(-28.0), 0.0, deg_to_rad(42.0)), 0.45)

func _update_war_screen_shader(delta: float) -> void:
	if war_shader_mat == null:
		return
	shock_intensity = maxf(0.0, shock_intensity - delta * 1.4)
	var hp_ratio: float = clampf(float(health) / float(MAX_HEALTH), 0.0, 1.0)
	var low_hp_blood: float = clampf((0.45 - hp_ratio) * 2.2, 0.0, 1.0)
	war_shader_mat.set_shader_parameter("damage_intensity", maxf(shock_intensity, low_hp_blood))

func _update_weapon_ammo_hud() -> void:
	var w_txt: String = "UNARMED"
	if gun_in_hand != null:
		var g_name: String = gun_in_hand.name.to_upper().replace("_", " ")
		if "current_ammo" in gun_in_hand and "ammo_clip" in gun_in_hand:
			w_txt = "%s | %d/%d" % [g_name, gun_in_hand.current_ammo, gun_in_hand.ammo_clip]
		else:
			w_txt = "%s | RDY" % g_name
	if w_txt != last_weapon_str:
		last_weapon_str = w_txt
		weapon_status_lbl.text = w_txt
		_refresh_walkie_status_bar()

func _update_context_action_button() -> void:
	if hand.is_colliding():
		var col = hand.get_collider()
		if col != null:
			if col.is_in_group("P_T"):
				btn_action.text = "ENTER\nTANK"
				btn_action.modulate = Color("#f0a500")
				return
			elif col.is_in_group("gun"):
				btn_action.text = "PICK\nGUN"
				btn_action.modulate = Color("#4cd964")
				return
	if gun_in_hand != null:
		btn_action.text = "DROP\nGUN"
		btn_action.modulate = Color("#e6ece8")
	else:
		btn_action.text = "USE"
		btn_action.modulate = Color(0.7, 0.75, 0.72, 0.6)

# ==============================================================================
# BUTTON ACTIONS
# ==============================================================================
func _on_aim_btn_pressed() -> void:
	if gun_in_hand == null:
		show_center_message("EQUIP A WEAPON FIRST", Color("#f0a500"))
		return
	is_aim_toggled = not is_aim_toggled
	handle_aim(is_aim_toggled)

func _on_reload_btn_pressed() -> void:
	if gun_in_hand == null:
		return
	if is_aiming_scope:
		handle_aim(false)
	if gun_in_hand.has_method("reload"):
		gun_in_hand.reload()
		show_loud_battle_caption('ALPHA-1: "CHANGING MAGAZINE! COVER ME!"', Color("#f0a500"))
	elif "current_ammo" in gun_in_hand and "ammo_clip" in gun_in_hand and "max_ammo" in gun_in_hand:
		var needed: int = gun_in_hand.max_ammo - gun_in_hand.current_ammo
		var take: int = mini(needed, gun_in_hand.ammo_clip)
		if take > 0:
			gun_in_hand.current_ammo += take
			gun_in_hand.ammo_clip -= take
			show_loud_battle_caption('ALPHA-1: "FRESH MAG LOCKED AND LOADED!"', Color("#4cd964"))

func _on_sprint_btn_pressed() -> void:
	is_sprinting = not is_sprinting
	btn_sprint.modulate = Color("#4cd964") if is_sprinting else Color.WHITE

func _on_context_action_pressed() -> void:
	if hand.is_colliding():
		var col = hand.get_collider()
		if col != null:
			if col.is_in_group("P_T"):
				dr_tk()
				return
			elif col.is_in_group("gun"):
				pickup()
				return
	if gun_in_hand != null:
		drop_gun()

# ==============================================================================
# INBUILT SNIPER-ONLY TACTICAL SCOPE & ADS HANDLER
# ==============================================================================
func _is_sniper_weapon(weapon: Node3D) -> bool:
	if weapon == null:
		return false
	if weapon.has_method("sp"):
		return true
	var w_name: String = weapon.name.to_lower()
	return w_name.contains("sniper") or w_name.contains("m24") or w_name.contains("awm") or w_name.contains("barrett")

func _build_inbuilt_sniper_scope() -> void:
	sniper_scope_overlay = Control.new()
	sniper_scope_overlay.name = "InbuiltSniperScope"
	sniper_scope_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	sniper_scope_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sniper_scope_overlay.draw.connect(_on_sniper_scope_draw)
	sniper_scope_overlay.hide()
	# Place behind interactive buttons so touch buttons remain clickable while scoped
	hud_root.add_child(sniper_scope_overlay)
	hud_root.move_child(sniper_scope_overlay, 0)
	
	# Top Tactical Telemetry Bar inside Scope
	var telemetry_hbox = HBoxContainer.new()
	telemetry_hbox.set_anchors_preset(Control.PRESET_CENTER_TOP)
	telemetry_hbox.offset_left = -190
	telemetry_hbox.offset_right = 190
	telemetry_hbox.offset_top = 24
	telemetry_hbox.offset_bottom = 56
	telemetry_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	telemetry_hbox.add_theme_constant_override("separation", 24)
	telemetry_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sniper_scope_overlay.add_child(telemetry_hbox)
	
	scope_zoom_lbl = Label.new()
	scope_zoom_lbl.text = "MAG: 5.0X"
	scope_zoom_lbl.add_theme_font_size_override("font_size", 14)
	scope_zoom_lbl.add_theme_color_override("font_color", Color("#7dff96"))
	telemetry_hbox.add_child(scope_zoom_lbl)
	
	scope_range_lbl = Label.new()
	scope_range_lbl.text = "RNG: --- M"
	scope_range_lbl.add_theme_font_size_override("font_size", 14)
	scope_range_lbl.add_theme_color_override("font_color", Color("#f0a500"))
	telemetry_hbox.add_child(scope_range_lbl)
	
	# Styled Zoom Slider Container (Only shown when Sniper Scope is active)
	scope_zoom_panel = PanelContainer.new()
	var zp_style = StyleBoxFlat.new()
	zp_style.bg_color = Color(0.05, 0.09, 0.06, 0.85)
	zp_style.border_color = Color("#4cd964")
	zp_style.set_border_width_all(2)
	zp_style.set_corner_radius_all(6)
	zp_style.set_content_margin_all(6)
	scope_zoom_panel.add_theme_stylebox_override("panel", zp_style)
	scope_zoom_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	scope_zoom_panel.offset_left = -54
	scope_zoom_panel.offset_right = -14
	scope_zoom_panel.offset_top = -125
	scope_zoom_panel.offset_bottom = 65
	scope_zoom_panel.hide()
	hud_root.add_child(scope_zoom_panel)
	
	var z_vbox = VBoxContainer.new()
	z_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	scope_zoom_panel.add_child(z_vbox)
	
	var plus_lbl = Label.new()
	plus_lbl.text = "10X"
	plus_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plus_lbl.add_theme_font_size_override("font_size", 11)
	plus_lbl.add_theme_color_override("font_color", Color("#7dff96"))
	z_vbox.add_child(plus_lbl)
	
	scope_zoom_slider = VSlider.new()
	scope_zoom_slider.min_value = 8.0   # 10x zoom (80 / 8)
	scope_zoom_slider.max_value = 26.0  # 3x zoom (80 / 26)
	scope_zoom_slider.value = 14.0      # ~5.7x default sniper zoom
	scope_zoom_slider.custom_minimum_size = Vector2(24, 130)
	scope_zoom_slider.size_flags_vertical = Control.SIZE_EXPAND_FILL
	z_vbox.add_child(scope_zoom_slider)
	
	var minus_lbl = Label.new()
	minus_lbl.text = "3X"
	minus_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	minus_lbl.add_theme_font_size_override("font_size", 11)
	minus_lbl.add_theme_color_override("font_color", Color("#9eb0a3"))
	z_vbox.add_child(minus_lbl)

func _on_sniper_scope_draw() -> void:
	var rect_sz: Vector2 = sniper_scope_overlay.size
	var center: Vector2 = rect_sz * 0.5
	var lens_r: float = minf(rect_sz.x, rect_sz.y) * 0.43
	
	# 1. Pitch-black outer scope housing (4 surrounding rectangles + thick circular mask)
	var black_col := Color(0.01, 0.015, 0.01, 0.98)
	sniper_scope_overlay.draw_rect(Rect2(0, 0, rect_sz.x, center.y - lens_r), black_col)
	sniper_scope_overlay.draw_rect(Rect2(0, center.y + lens_r, rect_sz.x, rect_sz.y - (center.y + lens_r)), black_col)
	sniper_scope_overlay.draw_rect(Rect2(0, center.y - lens_r, center.x - lens_r, lens_r * 2.0), black_col)
	sniper_scope_overlay.draw_rect(Rect2(center.x + lens_r, center.y - lens_r, rect_sz.x - (center.x + lens_r), lens_r * 2.0), black_col)
	
	# Thick outer bevel ring to seal the circular lens
	sniper_scope_overlay.draw_arc(center, lens_r + 36.0, 0.0, TAU, 64, black_col, 74.0, true)
	sniper_scope_overlay.draw_arc(center, lens_r, 0.0, TAU, 64, Color(0.12, 0.18, 0.14, 0.95), 4.0, true)
	sniper_scope_overlay.draw_arc(center, lens_r - 5.0, 0.0, TAU, 64, Color(0.30, 0.85, 0.39, 0.25), 1.5, true)
	
	# 2. Tactical Military Crosshair Hairlines
	var hair_col := Color(0.05, 0.07, 0.05, 0.92)
	var post_col := Color(0.03, 0.04, 0.03, 0.98)
	
	# Thin full-span crosshairs
	sniper_scope_overlay.draw_line(Vector2(center.x - lens_r, center.y), Vector2(center.x + lens_r, center.y), hair_col, 1.5)
	sniper_scope_overlay.draw_line(Vector2(center.x, center.y - lens_r), Vector2(center.x, center.y + lens_r), hair_col, 1.5)
	
	# Heavy outer duplex stadia posts (Left, Right, Bottom)
	var post_start: float = lens_r * 0.42
	sniper_scope_overlay.draw_line(Vector2(center.x - lens_r, center.y), Vector2(center.x - post_start, center.y), post_col, 5.0)
	sniper_scope_overlay.draw_line(Vector2(center.x + post_start, center.y), Vector2(center.x + lens_r, center.y), post_col, 5.0)
	sniper_scope_overlay.draw_line(Vector2(center.x, center.y + post_start), Vector2(center.x, center.y + lens_r), post_col, 5.0)
	
	# 3. Illuminated Mil-Dot Stadia Marks (Bullet-drop & Windage calibration)
	var mil_step: float = lens_r * 0.085
	var dot_col := Color("#4cd964")
	for i in range(1, 5):
		var offset: float = mil_step * float(i)
		# Horizontal windage ticks
		sniper_scope_overlay.draw_circle(Vector2(center.x - offset, center.y), 2.2, dot_col)
		sniper_scope_overlay.draw_circle(Vector2(center.x + offset, center.y), 2.2, dot_col)
		# Vertical bullet-drop ticks + range hash
		sniper_scope_overlay.draw_circle(Vector2(center.x, center.y + offset), 2.4, dot_col)
		var hash_w: float = 10.0 if (i % 2 == 0) else 5.0
		sniper_scope_overlay.draw_line(Vector2(center.x - hash_w, center.y + offset), Vector2(center.x + hash_w, center.y + offset), hair_col, 1.4)
		
	# 4. Illuminated Red Center Aiming Dot
	sniper_scope_overlay.draw_circle(center, 3.0, Color("#ff3b30"))

func _update_sniper_rangefinder() -> void:
	if not is_instance_valid(scope_range_lbl) or camera == null:
		return
	var space_state := get_world_3d().direct_space_state
	var origin: Vector3 = camera.global_position
	var end_pt: Vector3 = origin - camera.global_transform.basis.z * 350.0
	var query := PhysicsRayQueryParameters3D.create(origin, end_pt)
	query.exclude = [self]
	var hit := space_state.intersect_ray(query)
	if hit.is_empty():
		scope_range_lbl.text = "RNG: >350M"
	else:
		var dist_m: int = int(origin.distance_to(hit["position"]))
		scope_range_lbl.text = "RNG: %dM" % dist_m

func handle_aim(is_aiming: bool) -> void:
	is_aim_toggled = is_aiming
	if aim_tween and aim_tween.is_valid():
		aim_tween.kill()
		
	aim_tween = create_tween()
	if is_aiming:
		btn_aim.modulate = Color("#f0a500")
		var is_sniper: bool = _is_sniper_weapon(gun_in_hand)
		var target_fov: float = clampf(scope_zoom_slider.value, 8.0, 26.0) if is_sniper else 58.0
		aim_tween.tween_property(gun_hand, "position", Vector3(0.0, -0.08, -0.233), 0.14)
		aim_tween.parallel().tween_property(camera, "fov", target_fov, 0.14)
		await aim_tween.finished
		
		if gun_in_hand != null and not is_dead and not in_tank and is_aim_toggled:
			if _is_sniper_weapon(gun_in_hand):
				is_aiming_scope = true
				gun_hand.hide()
				crosshair_root.hide()
				sniper_scope_overlay.show()
				sniper_scope_overlay.queue_redraw()
				scope_zoom_panel.show()
				_play_inbuilt_sfx("scope_click")
	else:
		btn_aim.modulate = Color.WHITE
		if is_aiming_scope:
			_play_inbuilt_sfx("scope_click")
		is_aiming_scope = false
		time_passed = 0.0
		
		if is_instance_valid(gun_hand):
			gun_hand.show()
		if is_instance_valid(sniper_scope_overlay):
			sniper_scope_overlay.hide()
		if is_instance_valid(scope_zoom_panel):
			scope_zoom_panel.hide()
			
		crosshair_root.show()
		aim_tween.tween_property(gun_hand, "position", Vector3(0.23, -0.191, -0.368), 0.14)
		aim_tween.parallel().tween_property(camera, "fov", 80.0, 0.14)

# ==============================================================================
# ENTER / EXIT TANK LOGIC
# ==============================================================================
func dr_tk() -> void:
	if hand.is_colliding():
		var hh = hand.get_collider()
		if hh != null and hh.is_in_group("P_T"):
			current_tank = hh
			in_tank = true
			is_sliding = false
			handle_aim(false)
			is_firing_right = false
			is_firing_left = false
			right_fire_touch_idx = -1
			look_touch_idx = -1
			if hh.has_method("tk_in_out"):
				hh.tk_in_out()
			self.reparent(hh)
			remove_from_group("P")
			self.hide()
			set_collision_layer_value(1, false)
			set_collision_mask_value(1, false)
			death_camera.current = false
			camera.current = false
			hud_root.hide()
			btn_exit_tank.show()
			if has_node("t_exlpod/CollisionShape3D"):
				$t_exlpod/CollisionShape3D.set_deferred("disabled", true)
			show_loud_battle_caption('ALPHA-1: "HEAVY ARMOR ONLINE! ENGAGING HOSTILES!"', Color("#f0a500"))

func out_tk() -> void:
	if in_tank and current_tank != null:
		in_tank = false
		if current_tank.has_method("tk_in_out"):
			current_tank.tk_in_out()
		if original_parent:
			self.reparent(original_parent)
		else:
			self.reparent(get_tree().current_scene)
		global_position = current_tank.global_position + current_tank.global_transform.basis.x * 3.5 + Vector3(0, 1.0, 0)
		add_to_group("P")
		self.show()
		set_collision_layer_value(1, true)
		set_collision_mask_value(1, true)
		camera.current = true
		target_yaw = rotation.y
		target_pitch = 0.0
		rotation.x = 0.0
		rotation.z = 0.0
		btn_exit_tank.hide()
		hud_root.show()
		if has_node("t_exlpod/CollisionShape3D"):
			$t_exlpod/CollisionShape3D.set_deferred("disabled", false)
		current_tank = null

# ==============================================================================
# GUN PICKUP, DROP & SMOOTH RECOIL
# ==============================================================================
func pickup() -> void:
	if hand.is_colliding():
		var hh = hand.get_collider()
		if hh != null and hh.is_in_group("gun"):
			if gun_in_hand != null:
				drop_gun()
			if hh.has_method("pp"): hh.pp()
			if hh.has_method("vp"): hh.vp()
			hh.reparent(gun_hand)
			hh.global_transform = gun_hand.global_transform
			gun_in_hand = hh
			_refresh_walkie_status_bar()

func drop_gun() -> void:
	if gun_in_hand != null:
		handle_aim(false)
		if gun_in_hand.has_method("dd"):
			gun_in_hand.dd()
		if original_parent:
			gun_in_hand.reparent(original_parent)
		else:
			gun_in_hand.reparent(get_tree().current_scene)
		gun_in_hand = null
		_refresh_walkie_status_bar()

func apply_camera_shake() -> void:
	var scope_damp: float = 0.45 if is_aiming_scope else 1.0
	cam_kick_pos += Vector3(randf_range(-0.018, 0.018), randf_range(0.008, 0.022), 0.028) * scope_damp
	cam_kick_rot.x += deg_to_rad(randf_range(0.6, 1.2)) * scope_damp
	var recoil_climb: float = (0.12 if is_instance_valid(assisted_target) else 0.28) * scope_damp
	target_pitch = clampf(target_pitch + deg_to_rad(recoil_climb), deg_to_rad(-65.0), deg_to_rad(72.0))

# ==============================================================================
# LOUD FULL-FORM BATTLE SHOUTOUT CAPTIONS, KILL FEED & HITMARKER
# ==============================================================================
func show_loud_battle_caption(full_line: String, accent_col: Color = Color("#f0a500")) -> void:
	if shoutout_panel == null:
		return
	_play_inbuilt_sfx("radio_beep")
	shoutout_lbl.text = full_line
	shoutout_lbl.add_theme_color_override("font_color", accent_col)
	shoutout_panel.show()
	shoutout_panel.modulate.a = 1.0
	shoutout_panel.scale = Vector2(1.06, 1.06)
	
	if shoutout_tween and shoutout_tween.is_valid():
		shoutout_tween.kill()
	shoutout_tween = create_tween()
	shoutout_tween.tween_property(shoutout_panel, "scale", Vector2.ONE, 0.14)
	shoutout_tween.tween_property(shoutout_panel, "modulate:a", 0.0, 0.5).set_delay(2.4)
	shoutout_tween.tween_callback(shoutout_panel.hide)

func show_hitmarker(is_kill: bool = false) -> void:
	hitmarker_root.show()
	hitmarker_root.modulate = Color("#ff3b30") if is_kill else Color.WHITE
	hitmarker_root.scale = Vector2(1.35, 1.35)
	var tw = create_tween()
	tw.tween_property(hitmarker_root, "scale", Vector2.ONE, 0.12)
	tw.parallel().tween_property(hitmarker_root, "modulate:a", 0.0, 0.18)
	tw.tween_callback(hitmarker_root.hide)

func show_center_message(msg_text: String, color: Color = Color("#ff4d4d")) -> void:
	var lbl = Label.new()
	lbl.text = msg_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 19)
	lbl.add_theme_color_override("font_color", color)
	center_msg_container.add_child(lbl)
	var tw = create_tween()
	tw.tween_property(lbl, "modulate:a", 0.0, 1.2).set_delay(1.2)
	tw.tween_callback(lbl.queue_free)

const BROKE_MESSAGES: Array[String] = [
	"INSUFFICIENT FUNDS! Eliminate enemies for coins.",
	"COMMAND DENIED: Not enough coins for supply drop.",
	"BROKE SOLDIER: Capture kills before calling HQ!",
	"CREDIT REJECTED: Earn more coins on the battlefield."
]

func show_broke_message() -> void:
	show_center_message(BROKE_MESSAGES.pick_random(), Color("#ff5e3a"))

func show_kill_feed(is_player_dead: bool = true, enemy_name: String = "") -> void:
	var lbl = Label.new()
	lbl.add_theme_font_size_override("font_size", 15)
	if is_player_dead:
		lbl.text = "%s eliminated YOU" % last_attacker_name
		lbl.add_theme_color_override("font_color", Color("#ff6b35"))
	else:
		lbl.text = "YOU eliminated %s" % enemy_name
		lbl.add_theme_color_override("font_color", Color("#4cd964"))
	kill_feed_container.add_child(lbl)
	var tw = create_tween()
	tw.tween_property(lbl, "modulate:a", 0.0, 1.5).set_delay(2.5)
	tw.tween_callback(lbl.queue_free)

func enemy_killed(dead_enemy_name: String = "Hostile") -> void:
	kill_streak += 1
	show_hitmarker(true)
	show_kill_feed(false, dead_enemy_name)
	
	if is_sliding:
		show_loud_battle_caption('ALPHA-1: "SLIDE KILL! TARGET DOWN IN FULL MOTION!"', Color("#4cd964"))
	elif is_aiming_scope:
		show_loud_battle_caption('ALPHA-1: "LONG-RANGE HEADSHOT CONFIRMED! TARGET NEUTRALIZED!"', Color("#4cd964"))
	elif kill_streak >= 3:
		show_loud_battle_caption(STREAK_SHOUTOUTS.pick_random(), Color("#f0a500"))
	elif kill_streak == 2:
		show_loud_battle_caption(STREAK_SHOUTOUTS[0], Color("#4cd964"))
	else:
		show_loud_battle_caption(KILL_SHOUTOUTS.pick_random(), Color("#e6ece8"))

# ==============================================================================
# HEALTH, DIRECTIONAL DAMAGE & KILLER-CAM INSPECTION ON DEATH
# ==============================================================================
func dm(d: int, hit_dir: Vector3 = Vector3.ZERO, attacker: Node3D = null) -> void:
	if is_dead or in_tank:
		return
		
	if is_instance_valid(attacker):
		last_attacker = attacker
		last_attacker_name = attacker.name.to_upper().replace("_", " ")
	elif hit_dir.length_squared() > 0.001:
		_find_probable_attacker_from_dir(hit_dir)
		
	if armor > 0:
		var absorbed: int = mini(armor, int(d * 0.3))
		armor -= absorbed
		d -= absorbed
		
	health -= d
	shock_intensity = clampf(shock_intensity + float(d) / 140.0, 0.35, 1.0)
	_show_damage_arc(hit_dir)
	_play_camera_hit_anim()
	
	if health > 0 and health <= 150:
		show_loud_battle_caption('ALPHA-1: "TAKING HEAVY FIRE! NEED MEDIC SUPPORT!"', Color("#ff5e3a"))
		
	if health <= 0:
		trigger_death()

func dms(d: int, hit_dir: Vector3 = Vector3.ZERO, attacker: Node3D = null) -> void:
	dm(d, hit_dir, attacker)

func _find_probable_attacker_from_dir(hit_dir: Vector3) -> void:
	var best_dot: float = -1.0
	var best_enemy: Node3D = null
	var n_dir: Vector3 = hit_dir.normalized()
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e is Node3D:
			var to_e: Vector3 = (e.global_position - global_position).normalized()
			var dot_val: float = to_e.dot(n_dir)
			if dot_val > best_dot:
				best_dot = dot_val
				best_enemy = e
	if best_enemy != null:
		last_attacker = best_enemy
		last_attacker_name = best_enemy.name.to_upper().replace("_", " ")

func _show_damage_arc(hit_dir: Vector3) -> void:
	if hit_dir.length_squared() > 0.001:
		last_hit_world_dir = hit_dir.normalized()
	elif is_instance_valid(last_attacker):
		last_hit_world_dir = (last_attacker.global_position - global_position).normalized()
	else:
		last_hit_world_dir = -global_transform.basis.z
	damage_indicator_alpha = 1.0
	damage_dir_control.show()
	_update_damage_arc_angle()

func _update_damage_arc_angle() -> void:
	var local_dir: Vector3 = global_transform.basis.inverse() * last_hit_world_dir
	damage_dir_control.rotation = atan2(local_dir.x, -local_dir.z)

func trigger_death() -> void:
	if is_dead:
		return
	is_dead = true
	kill_streak = 0
	is_sliding = false
	is_firing_right = false
	is_firing_left = false
	right_fire_touch_idx = -1
	look_touch_idx = -1
	handle_aim(false)
	walkie_overlay.hide()
	shock_intensity = 0.85
	
	show_loud_battle_caption('ALPHA-1: "MAN DOWN! I AM HIT... REQUESTING BACKUP!"', Color("#ff3b30"))
	_play_camera_die_anim()
	await get_tree().create_timer(0.45).timeout
	
	hud_root.hide()
	if has_node("Decal"):
		$Decal.show()
	ShopProgres.team_b_score += 5
	if gun_in_hand:
		drop_gun()
		
	show_kill_feed(true)
	ragdoll_sim.active = true
	ragdoll_sim.physical_bones_start_simulation()
	death_camera.current = true
	camera.current = false
	
	if has_node("t_exlpod/CollisionShape3D"):
		$t_exlpod/CollisionShape3D.set_deferred("disabled", true)
		
	await get_tree().create_timer(1.0).timeout
	if is_dead:
		_start_killer_inspection()
		
	await get_tree().create_timer(3.5).timeout
	respowon()

func _start_killer_inspection() -> void:
	if not is_instance_valid(last_attacker):
		var best_d: float = INF
		for e in get_tree().get_nodes_in_group("enemy"):
			if is_instance_valid(e) and e is Node3D:
				var d = global_position.distance_squared_to(e.global_position)
				if d < best_d:
					best_d = d
					last_attacker = e
					last_attacker_name = e.name.to_upper().replace("_", " ")
					
	if is_instance_valid(last_attacker):
		is_inspecting_killer = true
		killer_cam.global_position = death_camera.global_position
		death_camera.current = false
		killer_cam.current = true
		
		var dist_m: int = int(global_position.distance_to(last_attacker.global_position))
		killer_banner_lbl.text = "☠  KILLED BY: %s  |  RANGE: %dM  ☠" % [last_attacker_name, dist_m]
		killer_banner.show()

func respowon() -> void:
	is_inspecting_killer = false
	killer_banner.hide()
	killer_cam.current = false
	
	global_position = spawn_origin + Vector3(0, 1.0, 0)
	ragdoll_sim.active = false
	ragdoll_sim.physical_bones_stop_simulation()
	skeleton.clear_bones_global_pose_override()
	skeleton.reset_bone_poses()
	if has_node("Decal"):
		$Decal.hide()
		
	health = MAX_HEALTH
	armor = MAX_ARMOR
	shock_intensity = 0.0
	last_attacker = null
	cam_anim_offset = Vector3.ZERO
	cam_anim_rot = Vector3.ZERO
	cam_kick_pos = Vector3.ZERO
	cam_kick_rot = Vector3.ZERO
	camera.position = original_camera_pos
	camera.rotation = Vector3.ZERO
	target_yaw = rotation.y
	target_pitch = 0.0
	
	is_dead = false
	death_camera.current = false
	camera.current = true
	hud_root.show()
	if has_node("t_exlpod/CollisionShape3D"):
		$t_exlpod/CollisionShape3D.set_deferred("disabled", false)
	show_loud_battle_caption('ALPHA-1: "BACK IN THE FIGHT! RE-ENGAGING TARGETS!"', Color("#4cd964"))

# ==============================================================================
# WALKIE-TALKIE SUPPLY SHOP LOGIC
# ==============================================================================
func equip_bought_gun(gun_scene: PackedScene) -> void:
	var new_gun = gun_scene.instantiate()
	gun_hand.add_child(new_gun)
	new_gun.global_transform = gun_hand.global_transform
	gun_in_hand = new_gun
	if gun_in_hand.has_method("pp"): gun_in_hand.pp()
	if gun_in_hand.has_method("vp"): gun_in_hand.vp()
	_refresh_walkie_status_bar()

func buy_weapon(price: int, path: String) -> void:
	if gun_in_hand != null:
		show_center_message("DROP CURRENT WEAPON FIRST!", Color("#f0a500"))
		return
	if ShopProgres.coins >= price:
		ShopProgres.coins -= price
		equip_bought_gun(load(path))
		walkie_overlay.hide()
		show_loud_battle_caption('HQ COMMS: "WEAPON DROP CONFIRMED! LOCK AND LOAD!"', Color("#4cd964"))
	else:
		show_broke_message()

func ammo_buy() -> void:
	if gun_in_hand == null:
		show_center_message("NO WEAPON EQUIPPED!", Color("#f0a500"))
		return
	if ShopProgres.coins >= 50:
		if "ammo_clip" in gun_in_hand and "max_ammo" in gun_in_hand:
			gun_in_hand.ammo_clip += 50
			gun_in_hand.current_ammo += 1
			ShopProgres.coins -= 50
			show_loud_battle_caption('HQ COMMS: "AMMUNITION RESUPPLY DELIVERED!"', Color("#4cd964"))
	else:
		show_broke_message()

func buy_tank() -> void:
	if ShopProgres.coins >= 1000:
		ShopProgres.coins -= 1000
		var tank_path = preload("res://TankA/tank_a.res")
		var tank = tank_path.instantiate()
		var forward_dir: Vector3 = -global_transform.basis.z.normalized()
		tank.global_position = global_position + forward_dir * 8.0 + Vector3(0.0, 2.5, 0.0)
		if original_parent:
			original_parent.add_child(tank)
		else:
			get_tree().current_scene.add_child(tank)
		walkie_overlay.hide()
		show_loud_battle_caption('HQ COMMS: "HEAVY ARMOR TANK DEPLOYED TO YOUR COORDINATES!"', Color("#f0a500"))
	else:
		show_broke_message()

func _on_t_exlpod_area_entered(area: Area3D) -> void:
	if area.is_in_group("T_DM_R"):
		var dir: Vector3 = (area.global_position - global_position).normalized()
		dm(300, dir, area.get_parent() as Node3D)

func t_d() -> void:
	trigger_death()

func die_t() -> void:
	trigger_death()

# ==============================================================================
# REAL-WAR POST-PROCESSING SCREEN SHADER
# ==============================================================================
func _create_war_screen_shader() -> void:
	var shader = Shader.new()
	shader.code = """
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float damage_intensity : hint_range(0.0, 1.0) = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - 0.5;
	float dist = length(centered);
	
	float aberr = damage_intensity * 0.008 * dist;
	vec3 col;
	col.r = texture(screen_tex, uv + vec2(aberr, 0.0)).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - vec2(aberr, 0.0)).b;
	
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, 1.12 - damage_intensity * 0.35);
	col *= vec3(1.03, 1.0, 0.94);
	
	float vignette = smoothstep(0.38, 0.88, dist);
	col *= (1.0 - vignette * 0.32);
	
	float pulse = 0.75 + 0.25 * sin(TIME * 6.5);
	float splatter_noise = hash12(floor(uv * 110.0));
	float blood_edge = smoothstep(0.32, 0.78, dist) * damage_intensity * pulse;
	col = mix(col, vec3(0.55, 0.03, 0.02), clamp(blood_edge * (0.7 + splatter_noise * 0.4), 0.0, 0.78));
	
	float grain = (hash12(uv * 450.0 + fract(TIME)) - 0.5) * 0.035;
	col += grain;
	
	COLOR = vec4(col, 1.0);
}
"""
	war_shader_mat = ShaderMaterial.new()
	war_shader_mat.shader = shader
	
	war_shader_rect = ColorRect.new()
	war_shader_rect.name = "WarCameraLensShader"
	war_shader_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	war_shader_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	war_shader_rect.material = war_shader_mat
	hud_layer.add_child(war_shader_rect)

# ==============================================================================
# AAA TACTICAL HUD BUILDER
# ==============================================================================
func _make_round_button(label_txt: String, diameter: float, bg_col: Color, border_col: Color, font_sz: int = 15) -> Button:
	var btn = Button.new()
	btn.text = label_txt
	btn.custom_minimum_size = Vector2(diameter, diameter)
	btn.size = Vector2(diameter, diameter)
	btn.focus_mode = Control.FOCUS_NONE
	
	var radius: int = int(diameter * 0.5)
	var style_n = StyleBoxFlat.new()
	style_n.bg_color = bg_col
	style_n.border_color = border_col
	style_n.set_border_width_all(3)
	style_n.set_corner_radius_all(radius)
	
	var style_p = style_n.duplicate()
	style_p.bg_color = border_col
	
	btn.add_theme_stylebox_override("normal", style_n)
	btn.add_theme_stylebox_override("hover", style_n)
	btn.add_theme_stylebox_override("pressed", style_p)
	btn.add_theme_color_override("font_color", Color("#f2f6f3"))
	btn.add_theme_color_override("font_pressed_color", Color("#0b0f0d"))
	btn.add_theme_font_size_override("font_size", font_sz)
	return btn

func _register_customizable_widget(key: String, widget: Control) -> void:
	customizable_widgets[key] = widget
	widget.gui_input.connect(_on_widget_gui_input.bind(key, widget))

func _build_aaa_tactical_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "AAATouchHUD"
	hud_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud_layer)
	
	_create_war_screen_shader()
	
	hud_root = Control.new()
	hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(hud_root)
	
	# --- CIRCULAR TACTICAL RADAR ---
	radar_container = Panel.new()
	radar_container.position = Vector2(16, 14)
	radar_container.size = Vector2(118, 118)
	radar_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r_style = StyleBoxFlat.new()
	r_style.bg_color = Color(0.05, 0.09, 0.07, 0.88)
	r_style.border_color = Color("#d99b26")
	r_style.set_border_width_all(3)
	r_style.set_corner_radius_all(59)
	radar_container.add_theme_stylebox_override("panel", r_style)
	hud_root.add_child(radar_container)
	_register_customizable_widget("RADAR", radar_container)
	
	radar_view = Control.new()
	radar_view.size = Vector2(118, 118)
	radar_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radar_view.draw.connect(_on_radar_draw)
	radar_container.add_child(radar_view)
	
	# --- PLAYER STATUS CARD ---
	status_panel = PanelContainer.new()
	status_panel.position = Vector2(144, 76)
	status_panel.custom_minimum_size = Vector2(215, 68)
	status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sp_style = StyleBoxFlat.new()
	sp_style.bg_color = Color(0.07, 0.10, 0.08, 0.85)
	sp_style.border_color = Color("#4a5d4e")
	sp_style.set_border_width_all(1)
	sp_style.border_width_left = 4
	sp_style.set_corner_radius_all(4)
	sp_style.set_content_margin_all(8)
	status_panel.add_theme_stylebox_override("panel", sp_style)
	hud_root.add_child(status_panel)
	_register_customizable_widget("STATUS CARD", status_panel)
	
	var st_vbox = VBoxContainer.new()
	st_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_vbox.add_theme_constant_override("separation", 4)
	status_panel.add_child(st_vbox)
	
	var r1 = HBoxContainer.new()
	r1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_vbox.add_child(r1)
	var rank_lbl = Label.new()
	rank_lbl.text = "CPT. ALPHA"
	rank_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rank_lbl.add_theme_font_size_override("font_size", 12)
	rank_lbl.add_theme_color_override("font_color", Color("#9eb0a3"))
	r1.add_child(rank_lbl)
	
	coins_lbl = Label.new()
	coins_lbl.text = "🪙 0"
	coins_lbl.add_theme_font_size_override("font_size", 13)
	coins_lbl.add_theme_color_override("font_color", Color("#f0a500"))
	r1.add_child(coins_lbl)
	
	health_bar = ProgressBar.new()
	health_bar.max_value = MAX_HEALTH
	health_bar.value = health
	health_bar.show_percentage = false
	health_bar.custom_minimum_size = Vector2(195, 11)
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb_bg = StyleBoxFlat.new()
	hb_bg.bg_color = Color("#18201b")
	var hb_fg = StyleBoxFlat.new()
	hb_fg.bg_color = Color("#2ecc71")
	health_bar.add_theme_stylebox_override("background", hb_bg)
	health_bar.add_theme_stylebox_override("fill", hb_fg)
	st_vbox.add_child(health_bar)
	
	armor_bar = ProgressBar.new()
	armor_bar.max_value = MAX_ARMOR
	armor_bar.value = armor
	armor_bar.show_percentage = false
	armor_bar.custom_minimum_size = Vector2(195, 6)
	armor_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ab_fg = StyleBoxFlat.new()
	ab_fg.bg_color = Color("#3498db")
	armor_bar.add_theme_stylebox_override("background", hb_bg)
	armor_bar.add_theme_stylebox_override("fill", ab_fg)
	st_vbox.add_child(armor_bar)
	
	var r4 = HBoxContainer.new()
	r4.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_vbox.add_child(r4)
	health_lbl = Label.new()
	health_lbl.text = "HP 500 / 500"
	health_lbl.add_theme_font_size_override("font_size", 11)
	health_lbl.add_theme_color_override("font_color", Color("#e6ece8"))
	r4.add_child(health_lbl)
	
	weapon_status_lbl = Label.new()
	weapon_status_lbl.text = "UNARMED"
	weapon_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	weapon_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	weapon_status_lbl.add_theme_font_size_override("font_size", 11)
	weapon_status_lbl.add_theme_color_override("font_color", Color("#f0a500"))
	r4.add_child(weapon_status_lbl)
	
	# --- FULL-FORM LOUD TACTICAL VOICE SHOUTOUT CAPTION BANNER ---
	shoutout_panel = PanelContainer.new()
	var so_style = StyleBoxFlat.new()
	so_style.bg_color = Color(0.05, 0.08, 0.06, 0.88)
	so_style.border_color = Color("#d99b26")
	so_style.set_border_width_all(2)
	so_style.border_width_left = 6
	so_style.set_corner_radius_all(4)
	so_style.set_content_margin_all(8)
	shoutout_panel.add_theme_stylebox_override("panel", so_style)
	shoutout_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	shoutout_panel.offset_left = 220
	shoutout_panel.offset_right = -240
	shoutout_panel.offset_top = -54
	shoutout_panel.offset_bottom = -14
	shoutout_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shoutout_panel.hide()
	hud_layer.add_child(shoutout_panel)
	
	shoutout_lbl = Label.new()
	shoutout_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shoutout_lbl.add_theme_font_size_override("font_size", 15)
	shoutout_lbl.add_theme_color_override("font_color", Color("#f0a500"))
	shoutout_panel.add_child(shoutout_lbl)
	
	# --- CROSSHAIR, HITMARKER & 360 DAMAGE ARC ---
	crosshair_root = Control.new()
	crosshair_root.set_anchors_preset(Control.PRESET_CENTER)
	crosshair_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(crosshair_root)
	
	var center_dot = ColorRect.new()
	center_dot.color = Color("#4cd964")
	center_dot.size = Vector2(3, 3)
	center_dot.position = Vector2(-1.5, -1.5)
	center_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair_root.add_child(center_dot)
	
	ch_top = _make_ch_line(Vector2(2, 9))
	ch_bottom = _make_ch_line(Vector2(2, 9))
	ch_left = _make_ch_line(Vector2(9, 2))
	ch_right = _make_ch_line(Vector2(9, 2))
	_apply_crosshair_spread()
	
	hitmarker_root = Control.new()
	hitmarker_root.set_anchors_preset(Control.PRESET_CENTER)
	hitmarker_root.rotation = PI * 0.25
	hitmarker_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hitmarker_root.hide()
	hud_root.add_child(hitmarker_root)
	
	var hm_v = ColorRect.new()
	hm_v.size = Vector2(2, 18)
	hm_v.position = Vector2(-1, -9)
	hm_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hitmarker_root.add_child(hm_v)
	
	var hm_h = ColorRect.new()
	hm_h.size = Vector2(18, 2)
	hm_h.position = Vector2(-9, -1)
	hm_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hitmarker_root.add_child(hm_h)
	
	damage_dir_control = Control.new()
	damage_dir_control.set_anchors_preset(Control.PRESET_CENTER)
	damage_dir_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_dir_control.hide()
	damage_dir_control.draw.connect(_on_damage_arc_draw)
	hud_root.add_child(damage_dir_control)
	
	# --- TOP-RIGHT: WALKIE-TALKIE HQ & HUD CUSTOMIZE BUTTONS ---
	btn_radio = _make_round_button("📻\nHQ", 64, Color(0.13, 0.18, 0.14, 0.9), Color("#d99b26"), 13)
	btn_radio.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn_radio.offset_left = -84
	btn_radio.offset_right = -20
	btn_radio.offset_top = 14
	btn_radio.offset_bottom = 78
	btn_radio.pressed.connect(func():
		if not is_customizing_hud:
			_refresh_walkie_status_bar()
			walkie_overlay.show()
	)
	hud_root.add_child(btn_radio)
	_register_customizable_widget("RADIO HQ", btn_radio)
	
	btn_hud_edit = _make_round_button("⚙\nHUD", 56, Color(0.11, 0.14, 0.12, 0.88), Color("#8fa395"), 12)
	btn_hud_edit.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn_hud_edit.offset_left = -80
	btn_hud_edit.offset_right = -24
	btn_hud_edit.offset_top = 86
	btn_hud_edit.offset_bottom = 142
	btn_hud_edit.pressed.connect(_toggle_hud_customizer)
	hud_root.add_child(btn_hud_edit)
	
	# --- BOTTOM-LEFT: ROUND ANALOG JOYSTICK, LEFT FIRE BUTTON & SPRINT ---
	joy_base = Panel.new()
	joy_base.custom_minimum_size = Vector2(140, 140)
	joy_base.size = Vector2(140, 140)
	joy_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy_base.offset_left = 36
	joy_base.offset_right = 176
	joy_base.offset_top = -176
	joy_base.offset_bottom = -36
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var jb_style = StyleBoxFlat.new()
	jb_style.bg_color = Color(0.08, 0.11, 0.09, 0.45)
	jb_style.border_color = Color(0.85, 0.61, 0.15, 0.65)
	jb_style.set_border_width_all(3)
	jb_style.set_corner_radius_all(70)
	joy_base.add_theme_stylebox_override("panel", jb_style)
	hud_root.add_child(joy_base)
	_register_customizable_widget("JOYSTICK", joy_base)
	
	joy_knob = Panel.new()
	joy_knob.size = Vector2(50, 50)
	joy_knob.position = Vector2(45, 45)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var jk_style = StyleBoxFlat.new()
	jk_style.bg_color = Color(0.85, 0.61, 0.15, 0.85)
	jk_style.set_corner_radius_all(25)
	joy_knob.add_theme_stylebox_override("panel", jk_style)
	joy_base.add_child(joy_knob)
	
	btn_fire_left = _make_round_button("FIRE", 74, Color(0.75, 0.16, 0.12, 0.78), Color("#ff5e3a"), 16)
	btn_fire_left.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	btn_fire_left.offset_left = 26
	btn_fire_left.offset_right = 100
	btn_fire_left.offset_top = -268
	btn_fire_left.offset_bottom = -194
	btn_fire_left.button_down.connect(func(): if not is_customizing_hud: is_firing_left = true)
	btn_fire_left.button_up.connect(func(): is_firing_left = false)
	hud_root.add_child(btn_fire_left)
	_register_customizable_widget("LEFT FIRE", btn_fire_left)
	
	btn_sprint = _make_round_button("RUN", 56, Color(0.10, 0.14, 0.12, 0.78), Color("#8fa395"), 12)
	btn_sprint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	btn_sprint.offset_left = 114
	btn_sprint.offset_right = 170
	btn_sprint.offset_top = -254
	btn_sprint.offset_bottom = -198
	btn_sprint.pressed.connect(func(): if not is_customizing_hud: _on_sprint_btn_pressed())
	hud_root.add_child(btn_sprint)
	_register_customizable_widget("SPRINT", btn_sprint)
	
	# --- BOTTOM-RIGHT: ROUND COMBAT ARC ---
	btn_fire = _make_round_button("FIRE", 96, Color(0.75, 0.16, 0.12, 0.78), Color("#ff5e3a"), 20)
	btn_fire.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_fire.offset_left = -132
	btn_fire.offset_right = -36
	btn_fire.offset_top = -132
	btn_fire.offset_bottom = -36
	btn_fire.button_down.connect(func(): if not is_customizing_hud: is_firing_right = true)
	btn_fire.button_up.connect(func(): is_firing_right = false)
	hud_root.add_child(btn_fire)
	_register_customizable_widget("RIGHT FIRE", btn_fire)
	
	btn_aim = _make_round_button("AIM", 66, Color(0.10, 0.14, 0.12, 0.78), Color("#d99b26"), 14)
	btn_aim.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_aim.offset_left = -224
	btn_aim.offset_right = -158
	btn_aim.offset_top = -104
	btn_aim.offset_bottom = -38
	btn_aim.pressed.connect(func(): if not is_customizing_hud: _on_aim_btn_pressed())
	hud_root.add_child(btn_aim)
	_register_customizable_widget("AIM", btn_aim)
	
	btn_jump = _make_round_button("JUMP", 66, Color(0.10, 0.14, 0.12, 0.78), Color("#4cd964"), 13)
	btn_jump.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_jump.offset_left = -104
	btn_jump.offset_right = -38
	btn_jump.offset_top = -224
	btn_jump.offset_bottom = -158
	btn_jump.pressed.connect(func(): if not is_customizing_hud: _on_jump_btn_pressed())
	hud_root.add_child(btn_jump)
	_register_customizable_widget("JUMP", btn_jump)
	
	btn_action = _make_round_button("USE", 64, Color(0.12, 0.16, 0.14, 0.85), Color("#8fa395"), 12)
	btn_action.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_action.offset_left = -205
	btn_action.offset_right = -141
	btn_action.offset_top = -196
	btn_action.offset_bottom = -132
	btn_action.pressed.connect(func(): if not is_customizing_hud: _on_context_action_pressed())
	hud_root.add_child(btn_action)
	_register_customizable_widget("USE", btn_action)
	
	btn_reload = _make_round_button("RLD", 58, Color(0.12, 0.16, 0.14, 0.85), Color("#f0a500"), 13)
	btn_reload.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_reload.offset_left = -296
	btn_reload.offset_right = -238
	btn_reload.offset_top = -98
	btn_reload.offset_bottom = -40
	btn_reload.pressed.connect(func(): if not is_customizing_hud: _on_reload_btn_pressed())
	hud_root.add_child(btn_reload)
	_register_customizable_widget("RELOAD", btn_reload)
	
	btn_exit_tank = _make_round_button("EXIT\nTANK", 78, Color(0.75, 0.18, 0.12, 0.9), Color("#f0a500"), 14)
	btn_exit_tank.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn_exit_tank.offset_left = -100
	btn_exit_tank.offset_right = -22
	btn_exit_tank.offset_top = 95
	btn_exit_tank.offset_bottom = 173
	btn_exit_tank.pressed.connect(out_tk)
	btn_exit_tank.hide()
	hud_layer.add_child(btn_exit_tank)
	
	kill_feed_container = VBoxContainer.new()
	kill_feed_container.position = Vector2(18, 152)
	kill_feed_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(kill_feed_container)
	
	center_msg_container = VBoxContainer.new()
	center_msg_container.set_anchors_preset(Control.PRESET_CENTER)
	center_msg_container.offset_top = -95
	center_msg_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(center_msg_container)
	
	killer_banner = PanelContainer.new()
	var kb_style = StyleBoxFlat.new()
	kb_style.bg_color = Color(0.18, 0.04, 0.04, 0.92)
	kb_style.border_color = Color("#ff3b30")
	kb_style.set_border_width_all(2)
	kb_style.set_corner_radius_all(6)
	kb_style.set_content_margin_all(12)
	killer_banner.add_theme_stylebox_override("panel", kb_style)
	killer_banner.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	killer_banner.offset_left = 180
	killer_banner.offset_right = -180
	killer_banner.offset_top = -115
	killer_banner.offset_bottom = -64
	killer_banner.hide()
	hud_layer.add_child(killer_banner)
	
	killer_banner_lbl = Label.new()
	killer_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	killer_banner_lbl.add_theme_font_size_override("font_size", 18)
	killer_banner_lbl.add_theme_color_override("font_color", Color("#ffb3ad"))
	killer_banner.add_child(killer_banner_lbl)

func _make_ch_line(sz: Vector2) -> ColorRect:
	var r = ColorRect.new()
	r.color = Color("#4cd964")
	r.size = sz
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair_root.add_child(r)
	return r

func _apply_crosshair_spread() -> void:
	ch_top.position = Vector2(-1, -crosshair_spread - 9)
	ch_bottom.position = Vector2(-1, crosshair_spread)
	ch_left.position = Vector2(-crosshair_spread - 9, -1)
	ch_right.position = Vector2(crosshair_spread, -1)

# ==============================================================================
# HUD LAYOUT CUSTOMIZER
# ==============================================================================
func _build_hud_customizer_ui() -> void:
	customizer_panel = PanelContainer.new()
	var cp_style = StyleBoxFlat.new()
	cp_style.bg_color = Color(0.07, 0.10, 0.08, 0.95)
	cp_style.border_color = Color("#f0a500")
	cp_style.set_border_width_all(2)
	cp_style.set_corner_radius_all(8)
	cp_style.set_content_margin_all(12)
	customizer_panel.add_theme_stylebox_override("panel", cp_style)
	customizer_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	customizer_panel.offset_left = -225
	customizer_panel.offset_right = 225
	customizer_panel.offset_top = 14
	customizer_panel.offset_bottom = 212
	customizer_panel.z_index = 40
	customizer_panel.hide()
	hud_layer.add_child(customizer_panel)
	
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	customizer_panel.add_child(vbox)
	
	selected_lbl = Label.new()
	selected_lbl.text = "HUD CUSTOMIZER: DRAG ANY BUTTON / RADAR"
	selected_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	selected_lbl.add_theme_font_size_override("font_size", 14)
	selected_lbl.add_theme_color_override("font_color", Color("#f0a500"))
	vbox.add_child(selected_lbl)
	
	var s_hbox = HBoxContainer.new()
	vbox.add_child(s_hbox)
	var s_lbl = Label.new()
	s_lbl.text = "SIZE: "
	s_lbl.add_theme_font_size_override("font_size", 13)
	s_hbox.add_child(s_lbl)
	
	scale_slider = HSlider.new()
	scale_slider.min_value = 0.65
	scale_slider.max_value = 1.55
	scale_slider.step = 0.05
	scale_slider.value = 1.0
	scale_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_slider.value_changed.connect(func(v):
		if selected_widget_key != "" and customizable_widgets.has(selected_widget_key):
			customizable_widgets[selected_widget_key].scale = Vector2(v, v)
	)
	s_hbox.add_child(scale_slider)
	
	var a_hbox = HBoxContainer.new()
	vbox.add_child(a_hbox)
	var a_lbl = Label.new()
	a_lbl.text = "OPACITY: "
	a_lbl.add_theme_font_size_override("font_size", 13)
	a_hbox.add_child(a_lbl)
	
	alpha_slider = HSlider.new()
	alpha_slider.min_value = 0.3
	alpha_slider.max_value = 1.0
	alpha_slider.step = 0.05
	alpha_slider.value = 1.0
	alpha_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	alpha_slider.value_changed.connect(func(v):
		if selected_widget_key != "" and customizable_widgets.has(selected_widget_key):
			customizable_widgets[selected_widget_key].modulate.a = v
	)
	a_hbox.add_child(alpha_slider)
	
	aim_assist_toggle_btn = Button.new()
	aim_assist_toggle_btn.text = "AIM ASSIST: ON (FIRE-ONLY SMOOTH LOCK)"
	aim_assist_toggle_btn.pressed.connect(func():
		aim_assist_enabled = not aim_assist_enabled
		aim_assist_toggle_btn.text = "AIM ASSIST: ON (FIRE-ONLY SMOOTH LOCK)" if aim_assist_enabled else "AIM ASSIST: OFF"
	)
	vbox.add_child(aim_assist_toggle_btn)
	
	var btn_hbox = HBoxContainer.new()
	btn_hbox.add_theme_constant_override("separation", 10)
	btn_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_hbox)
	
	var save_btn = Button.new()
	save_btn.text = "SAVE LAYOUT"
	save_btn.pressed.connect(func():
		_save_hud_layout()
		_toggle_hud_customizer()
	)
	btn_hbox.add_child(save_btn)
	
	var reset_btn = Button.new()
	reset_btn.text = "RESET DEFAULT"
	reset_btn.pressed.connect(_reset_hud_layout)
	btn_hbox.add_child(reset_btn)
	
	var cancel_btn = Button.new()
	cancel_btn.text = "CLOSE"
	cancel_btn.pressed.connect(_toggle_hud_customizer)
	btn_hbox.add_child(cancel_btn)

func _toggle_hud_customizer() -> void:
	is_customizing_hud = not is_customizing_hud
	customizer_panel.visible = is_customizing_hud
	get_tree().paused = is_customizing_hud
	dragging_widget_key = ""
	
	var non_btn_keys: Array[String] = ["JOYSTICK", "RADAR", "STATUS CARD"]
	for k in non_btn_keys:
		if customizable_widgets.has(k):
			customizable_widgets[k].mouse_filter = Control.MOUSE_FILTER_STOP if is_customizing_hud else Control.MOUSE_FILTER_IGNORE

func _on_widget_gui_input(event: InputEvent, key: String, widget: Control) -> void:
	if not is_customizing_hud:
		if key == "RIGHT FIRE":
			if event is InputEventScreenDrag:
				_apply_aim_drag(event.relative)
			elif event is InputEventScreenTouch and not event.pressed:
				is_firing_right = false
				right_fire_touch_idx = -1
		return
		
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if event.pressed:
			selected_widget_key = key
			dragging_widget_key = key
			drag_offset = event.position * widget.scale
			selected_lbl.text = "EDITING: " + key
			scale_slider.value = widget.scale.x
			alpha_slider.value = widget.modulate.a
			widget.accept_event()
		else:
			if dragging_widget_key == key:
				dragging_widget_key = ""
				widget.accept_event()
	elif (event is InputEventScreenDrag or event is InputEventMouseMotion) and dragging_widget_key == key:
		widget.global_position += event.relative
		widget.accept_event()

func _capture_default_hud_layout() -> void:
	for key in customizable_widgets:
		var w: Control = customizable_widgets[key]
		default_hud_transforms[key] = {"pos": w.position, "scale": w.scale, "alpha": w.modulate.a}

func _save_hud_layout() -> void:
	var cfg = ConfigFile.new()
	cfg.set_value("settings", "aim_assist", aim_assist_enabled)
	for key in customizable_widgets:
		var w: Control = customizable_widgets[key]
		cfg.set_value(key, "pos", w.position)
		cfg.set_value(key, "scale", w.scale)
		cfg.set_value(key, "alpha", w.modulate.a)
	cfg.save(HUD_SAVE_PATH)

func _load_hud_layout() -> void:
	var cfg = ConfigFile.new()
	if cfg.load(HUD_SAVE_PATH) != OK:
		return
	aim_assist_enabled = cfg.get_value("settings", "aim_assist", true)
	if is_instance_valid(aim_assist_toggle_btn):
		aim_assist_toggle_btn.text = "AIM ASSIST: ON (FIRE-ONLY SMOOTH LOCK)" if aim_assist_enabled else "AIM ASSIST: OFF"
	for key in customizable_widgets:
		if cfg.has_section(key):
			var w: Control = customizable_widgets[key]
			w.position = cfg.get_value(key, "pos", w.position)
			w.scale = cfg.get_value(key, "scale", w.scale)
			w.modulate.a = cfg.get_value(key, "alpha", w.modulate.a)

func _reset_hud_layout() -> void:
	for key in default_hud_transforms:
		var w: Control = customizable_widgets[key]
		var d = default_hud_transforms[key]
		w.position = d["pos"]
		w.scale = d["scale"]
		w.modulate.a = d["alpha"]
	_save_hud_layout()

# ==============================================================================
# CUSTOM PROCEDURAL DRAWING: CIRCULAR RADAR & 360 DAMAGE INDICATOR ARC
# ==============================================================================
func _on_radar_draw() -> void:
	var center := Vector2(59, 59)
	var radius: float = 52.0
	var radar_range: float = 110.0
	
	radar_view.draw_arc(center, radius * 0.5, 0, TAU, 24, Color(0.3, 0.55, 0.35, 0.35), 1.0)
	radar_view.draw_line(Vector2(center.x - radius, center.y), Vector2(center.x + radius, center.y), Color(0.3, 0.55, 0.35, 0.3), 1.0)
	radar_view.draw_line(Vector2(center.x, center.y - radius), Vector2(center.x, center.y + radius), Color(0.3, 0.55, 0.35, 0.3), 1.0)
	
	var cone_pts = PackedVector2Array([center, center + Vector2(-22, -44), center + Vector2(22, -44)])
	radar_view.draw_colored_polygon(cone_pts, Color(0.85, 0.61, 0.15, 0.16))
	
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy is Node3D and enemy.visible:
			_plot_radar_blip(center, radius, radar_range, enemy.global_position, Color("#ff3b30"), 3.5)
			
	for ally in get_tree().get_nodes_in_group("ally"):
		if ally is Node3D and ally != self and ally.visible:
			_plot_radar_blip(center, radius, radar_range, ally.global_position, Color("#4cd964"), 3.0)
			
	for tank in get_tree().get_nodes_in_group("P_T"):
		if tank is Node3D and tank.visible:
			_plot_radar_blip(center, radius, radar_range, tank.global_position, Color("#f0a500"), 4.2, true)
			
	var p_tri = PackedVector2Array([center + Vector2(0, -6), center + Vector2(-4, 4), center + Vector2(4, 4)])
	radar_view.draw_colored_polygon(p_tri, Color.WHITE)

func _plot_radar_blip(center: Vector2, max_r: float, world_range: float, target_pos: Vector3, col: Color, blip_size: float, is_square: bool = false) -> void:
	var rel: Vector3 = global_transform.basis.inverse() * (target_pos - global_position)
	var blip_2d := Vector2(rel.x, rel.z) * (max_r / world_range)
	if blip_2d.length() > max_r - 4.0:
		blip_2d = blip_2d.normalized() * (max_r - 4.0)
	var draw_pos: Vector2 = center + blip_2d
	if is_square:
		radar_view.draw_rect(Rect2(draw_pos - Vector2(blip_size, blip_size) * 0.5, Vector2(blip_size, blip_size)), col)
	else:
		radar_view.draw_circle(draw_pos, blip_size, col)

func _on_damage_arc_draw() -> void:
	var arc_radius: float = 78.0
	damage_dir_control.draw_arc(Vector2.ZERO, arc_radius, -PI * 0.5 - 0.42, -PI * 0.5 + 0.42, 18, Color(1.0, 0.15, 0.1, 0.9), 7.0)

# ==============================================================================
# MILITARY ARMORY WALKIE-TALKIE HANDSET SUPPLY TERMINAL
# ==============================================================================
func _build_walkie_talkie_shop() -> void:
	walkie_overlay = ColorRect.new()
	walkie_overlay.color = Color(0.02, 0.04, 0.03, 0.84)
	walkie_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	walkie_overlay.z_index = 30
	walkie_overlay.hide()
	hud_layer.add_child(walkie_overlay)
	
	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	walkie_overlay.add_child(center)
	
	var radio_assembly = VBoxContainer.new()
	radio_assembly.add_theme_constant_override("separation", 0)
	center.add_child(radio_assembly)
	
	# Military Antenna + Frequency Mast
	var ant_hbox = HBoxContainer.new()
	ant_hbox.add_theme_constant_override("separation", 12)
	radio_assembly.add_child(ant_hbox)
	
	var antenna = ColorRect.new()
	antenna.color = Color("#181c1a")
	antenna.custom_minimum_size = Vector2(22, 46)
	ant_hbox.add_child(antenna)
	
	var freq_badge = Label.new()
	freq_badge.text = "TAC-SAT // 148.500 MHz [ENCRYPTED]"
	freq_badge.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	freq_badge.add_theme_font_size_override("font_size", 11)
	freq_badge.add_theme_color_override("font_color", Color("#d99b26"))
	ant_hbox.add_child(freq_badge)
	
	# Rugged Olive-Drab Military Transceiver Chassis
	var radio_body = PanelContainer.new()
	var body_style = StyleBoxFlat.new()
	body_style.bg_color = Color("#1e261f")
	body_style.border_color = Color("#5a6e5c")
	body_style.set_border_width_all(4)
	body_style.border_width_left = 8
	body_style.border_width_right = 8
	body_style.set_corner_radius_all(12)
	body_style.set_content_margin_all(14)
	radio_body.add_theme_stylebox_override("panel", body_style)
	radio_body.custom_minimum_size = Vector2(440, 460)
	radio_assembly.add_child(radio_body)
	
	var body_vbox = VBoxContainer.new()
	body_vbox.add_theme_constant_override("separation", 8)
	radio_body.add_child(body_vbox)
	
	# Speaker Grille + Status LED Header
	var top_bar = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	body_vbox.add_child(top_bar)
	
	var led_dot = ColorRect.new()
	led_dot.color = Color("#4cd964")
	led_dot.custom_minimum_size = Vector2(10, 10)
	top_bar.add_child(led_dot)
	
	var speaker_bar = ColorRect.new()
	speaker_bar.color = Color("#101511")
	speaker_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speaker_bar.custom_minimum_size = Vector2(0, 12)
	top_bar.add_child(speaker_bar)
	
	# Backlit Phosphor Green Military LCD Screen
	var lcd_panel = PanelContainer.new()
	var lcd_style = StyleBoxFlat.new()
	lcd_style.bg_color = Color("#102114")
	lcd_style.border_color = Color("#3e6b47")
	lcd_style.set_border_width_all(3)
	lcd_style.set_corner_radius_all(6)
	lcd_style.set_content_margin_all(10)
	lcd_panel.add_theme_stylebox_override("panel", lcd_style)
	body_vbox.add_child(lcd_panel)
	
	var lcd_vbox = VBoxContainer.new()
	lcd_vbox.add_theme_constant_override("separation", 7)
	lcd_panel.add_child(lcd_vbox)
	
	# Header + Live Credits Display
	var hdr_hbox = HBoxContainer.new()
	lcd_vbox.add_child(hdr_hbox)
	
	var lcd_header = Label.new()
	lcd_header.text = "HQ ARMORY TERMINAL"
	lcd_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lcd_header.add_theme_color_override("font_color", Color("#7dff96"))
	lcd_header.add_theme_font_size_override("font_size", 14)
	hdr_hbox.add_child(lcd_header)
	
	walkie_coins_lbl = Label.new()
	walkie_coins_lbl.text = "CREDITS: 🪙 0"
	walkie_coins_lbl.add_theme_color_override("font_color", Color("#f0a500"))
	walkie_coins_lbl.add_theme_font_size_override("font_size", 13)
	hdr_hbox.add_child(walkie_coins_lbl)
	
	# Equipped Weapon Status Strip + Quick Drop Button
	var eq_hbox = HBoxContainer.new()
	eq_hbox.add_theme_constant_override("separation", 6)
	lcd_vbox.add_child(eq_hbox)
	
	walkie_equipped_lbl = Label.new()
	walkie_equipped_lbl.text = "SLOT: UNARMED [READY FOR DROP]"
	walkie_equipped_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	walkie_equipped_lbl.add_theme_font_size_override("font_size", 11)
	walkie_equipped_lbl.add_theme_color_override("font_color", Color("#9eb0a3"))
	eq_hbox.add_child(walkie_equipped_lbl)
	
	walkie_drop_btn = Button.new()
	walkie_drop_btn.text = "DROP WEAPON"
	walkie_drop_btn.add_theme_font_size_override("font_size", 11)
	var drop_style = StyleBoxFlat.new()
	drop_style.bg_color = Color("#6e221b")
	drop_style.border_color = Color("#ff5e3a")
	drop_style.set_border_width_all(1)
	drop_style.set_corner_radius_all(3)
	drop_style.set_content_margin_all(4)
	walkie_drop_btn.add_theme_stylebox_override("normal", drop_style)
	walkie_drop_btn.add_theme_color_override("font_color", Color.WHITE)
	walkie_drop_btn.pressed.connect(func():
		drop_gun()
		_play_inbuilt_sfx("radio_beep")
	)
	walkie_drop_btn.hide()
	eq_hbox.add_child(walkie_drop_btn)
	
	# Tactical Category Filter Tabs
	var tab_hbox = HBoxContainer.new()
	tab_hbox.add_theme_constant_override("separation", 4)
	lcd_vbox.add_child(tab_hbox)
	
	var categories: Array[Array] = [
		["ALL", "ALL"],
		["SNIPER", "SNIPER"],
		["RIFLES", "RIFLE"],
		["SMG/CQB", "SMG"],
		["SUPPORT", "SUPPORT"]
	]
	for cat_pair in categories:
		var t_btn = Button.new()
		t_btn.text = cat_pair[0]
		t_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_btn.add_theme_font_size_override("font_size", 11)
		var t_style = StyleBoxFlat.new()
		t_style.bg_color = Color("#1b3320")
		t_style.border_color = Color("#4cd964")
		t_style.set_border_width_all(1)
		t_style.set_corner_radius_all(3)
		t_style.set_content_margin_all(5)
		t_btn.add_theme_stylebox_override("normal", t_style)
		t_btn.add_theme_color_override("font_color", Color("#b8ffca"))
		t_btn.pressed.connect(func():
			current_shop_filter = cat_pair[1]
			_play_inbuilt_sfx("radio_beep")
			_populate_walkie_items()
		)
		tab_hbox.add_child(t_btn)
	
	# Scrollable Military Armory List
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(390, 235)
	lcd_vbox.add_child(scroll)
	
	walkie_items_vbox = VBoxContainer.new()
	walkie_items_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	walkie_items_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(walkie_items_vbox)
	
	_populate_walkie_items()
	
	# PTT Close Button
	var close_btn = Button.new()
	close_btn.text = "✖  OVER & OUT  [CLOSE TERMINAL]"
	close_btn.custom_minimum_size = Vector2(0, 42)
	var close_style = StyleBoxFlat.new()
	close_style.bg_color = Color("#8f241e")
	close_style.border_color = Color("#ff5e3a")
	close_style.set_border_width_all(2)
	close_style.set_corner_radius_all(6)
	close_btn.add_theme_stylebox_override("normal", close_style)
	close_btn.add_theme_color_override("font_color", Color.WHITE)
	close_btn.add_theme_font_size_override("font_size", 13)
	close_btn.pressed.connect(func(): walkie_overlay.hide())
	body_vbox.add_child(close_btn)

func _refresh_walkie_status_bar() -> void:
	if is_instance_valid(walkie_coins_lbl):
		walkie_coins_lbl.text = "CREDITS: 🪙 %d" % ShopProgres.coins
	if not is_instance_valid(walkie_equipped_lbl):
		return
	if gun_in_hand != null:
		var g_name: String = gun_in_hand.name.to_upper().replace("_", " ")
		walkie_equipped_lbl.text = "EQUIPPED: %s (DROP TO SWAP)" % g_name
		walkie_equipped_lbl.add_theme_color_override("font_color", Color("#f0a500"))
		if is_instance_valid(walkie_drop_btn):
			walkie_drop_btn.show()
	else:
		walkie_equipped_lbl.text = "WEAPON SLOT: EMPTY [READY FOR DROP]"
		walkie_equipped_lbl.add_theme_color_override("font_color", Color("#4cd964"))
		if is_instance_valid(walkie_drop_btn):
			walkie_drop_btn.hide()

func _populate_walkie_items() -> void:
	if not is_instance_valid(walkie_items_vbox):
		return
	for child in walkie_items_vbox.get_children():
		child.queue_free()
		
	var card_style = StyleBoxFlat.new()
	card_style.bg_color = Color("#182e1d")
	card_style.border_color = Color("#3e6b47")
	card_style.set_border_width_all(1)
	card_style.border_width_left = 4
	card_style.set_corner_radius_all(4)
	card_style.set_content_margin_all(7)
	
	for item in SHOP_ITEMS:
		if current_shop_filter != "ALL" and item["cat"] != current_shop_filter:
			continue
			
		var card = PanelContainer.new()
		card.add_theme_stylebox_override("panel", card_style)
		walkie_items_vbox.add_child(card)
		
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)
		
		# Class Tag Badge ([SNIPER], [AR], [SMG], etc.)
		var tag_lbl = Label.new()
		tag_lbl.text = "[%s]" % item["tag"]
		tag_lbl.custom_minimum_size = Vector2(56, 0)
		tag_lbl.add_theme_font_size_override("font_size", 11)
		tag_lbl.add_theme_color_override("font_color", Color("#f0a500") if item["tag"] == "SNIPER" else Color("#7dff96"))
		row.add_child(tag_lbl)
		
		# Weapon Name & Tactical Spec Sub-line
		var info_vbox = VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 1)
		row.add_child(info_vbox)
		
		var name_lbl = Label.new()
		name_lbl.text = item["name"]
		name_lbl.add_theme_font_size_override("font_size", 12)
		name_lbl.add_theme_color_override("font_color", Color("#e6ece8"))
		info_vbox.add_child(name_lbl)
		
		var spec_lbl = Label.new()
		spec_lbl.text = item["spec"]
		spec_lbl.add_theme_font_size_override("font_size", 10)
		spec_lbl.add_theme_color_override("font_color", Color("#8fa395"))
		info_vbox.add_child(spec_lbl)
		
		# Tactical Action Button
		var act_btn = Button.new()
		var price_val: int = item["price"]
		act_btn.text = "EQUIP" if price_val == 0 else ("🪙 %d" % price_val)
		act_btn.custom_minimum_size = Vector2(72, 34)
		act_btn.add_theme_font_size_override("font_size", 12)
		
		var act_style = StyleBoxFlat.new()
		act_style.bg_color = Color("#244a2c") if price_val == 0 else Color("#4a3712")
		act_style.border_color = Color("#4cd964") if price_val == 0 else Color("#f0a500")
		act_style.set_border_width_all(1)
		act_style.set_corner_radius_all(4)
		act_btn.add_theme_stylebox_override("normal", act_style)
		act_btn.add_theme_color_override("font_color", Color.WHITE)
		act_btn.pressed.connect(_on_walkie_item_selected.bind(item))
		row.add_child(act_btn)

func _on_walkie_item_selected(item: Dictionary) -> void:
	var id: int = item["id"]
	if id == 0:
		ammo_buy()
	elif id == 7:
		buy_tank()
	else:
		buy_weapon(item["price"], item["path"])

extends CharacterBody3D

# Gorilla Tag-style arm locomotion adapted for this Godot/OpenXR project.
# The hand followers live in world space (not under the moving player), sweep
# toward the tracked controllers, and push the player by the blocked distance.

@export var gravity: float = 9.81
@export var drag: float = 1.0
@export var jump_multiplier: float = 1.2
@export var max_jump_speed: float = 7.0
@export var velocity_limit: float = 0.4
@export var velocity_history_size: int = 8
@export var max_arm_reach: float = 1.65
@export var hand_radius: float = 0.095
@export var hand_tracking_offset: Vector3 = Vector3(0.0, 0.0, 0.05)
@export_range(1.0, 3.0, 0.1) var downward_hand_reach_multiplier: float = 2.2
@export var shoulder_height_below_head: float = 0.24
@export var stick_force: float = 2.0
@export var body_friction: float = 0.6
@export var ground_snap_tolerance: float = 0.18
@export var ground_probe_up: float = 0.16
@export var ground_probe_down: float = 0.34
@export var spawn_position: Vector3 = Vector3(0.0, 0.0, 5.2)
@export var minimum_body_height: float = 0.95
@export var maximum_body_height: float = 1.9

@onready var left_hand: XRController3D = $XROrigin3D/LeftHand
@onready var right_hand: XRController3D = $XROrigin3D/RightHand
@onready var head_camera: XRCamera3D = $XROrigin3D/XRCamera3D
@onready var body_collision: CollisionShape3D = $BodyCollision

var _left_follower: CharacterBody3D
var _right_follower: CharacterBody3D
var _left_contact := false
var _right_contact := false
var _was_hand_moving := false
var _velocity_history: Array[Vector3] = []
var _velocity_index := 0
var _velocity_average := Vector3.ZERO
var _previous_player_position := Vector3.ZERO
var _left_tracking_ready := false
var _right_tracking_ready := false
var _body_capsule: CapsuleShape3D

func _ready() -> void:
	# Spawn on the actual ground, just beyond the raised starting deck.
	# The deck remains climbable, but it no longer lifts the player's starting body.
	global_position = spawn_position

	if body_collision.shape is CapsuleShape3D:
		_body_capsule = body_collision.shape as CapsuleShape3D
	_update_body_hitbox(0.016, true)
	_create_grounding_foot_hitbox()

	floor_snap_length = 0.35
	floor_stop_on_slope = true
	safe_margin = 0.005
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED

	_left_follower = _create_hand_follower("LeftHandFollower", Color(0.12, 0.82, 1.0))
	_right_follower = _create_hand_follower("RightHandFollower", Color(1.0, 0.48, 0.12))

	for i in range(maxi(velocity_history_size, 1)):
		_velocity_history.append(Vector3.ZERO)
	_previous_player_position = global_position

func _create_grounding_foot_hitbox() -> void:
	# A short, flat-bottomed foot collider gives the player a dependable
	# floor contact instead of relying only on the rounded bottom of the torso.
	var foot_collision := CollisionShape3D.new()
	foot_collision.name = "GroundingFootHitbox"
	var foot_shape := BoxShape3D.new()
	foot_shape.size = Vector3(0.42, 0.10, 0.42)
	foot_collision.shape = foot_shape
	# The bottom face is exactly level with the player's origin/feet.
	foot_collision.position.y = 0.05
	add_child(foot_collision)

func _update_body_hitbox(delta: float, immediate: bool = false) -> void:
	if not is_instance_valid(head_camera) or _body_capsule == null:
		return

	# Keep the torso collider's bottom at the player's feet while its top
	# follows the tracked headset height. This lets crouching lower the body
	# and prevents the collider from floating above or extending far below it.
	var tracked_head_height := head_camera.position.y
	if tracked_head_height < 0.35:
		# OpenXR may not have supplied its first tracked pose during _ready.
		tracked_head_height = 1.55

	var target_height := clampf(tracked_head_height - 0.10, minimum_body_height, maximum_body_height)
	target_height = maxf(target_height, _body_capsule.radius * 2.0)
	var blend := 1.0 if immediate else clampf(delta * 12.0, 0.0, 1.0)
	_body_capsule.height = lerpf(_body_capsule.height, target_height, blend)
	body_collision.position.y = _body_capsule.height * 0.5

func _create_hand_follower(follower_name: String, hand_color: Color) -> CharacterBody3D:
	var follower := CharacterBody3D.new()
	follower.name = follower_name
	follower.collision_layer = 4
	follower.collision_mask = 1
	follower.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	follower.safe_margin = 0.001
	follower.max_slides = 4

	var collision := CollisionShape3D.new()
	collision.name = "HandHitbox"
	var shape := SphereShape3D.new()
	shape.radius = hand_radius
	collision.shape = shape
	follower.add_child(collision)

	# The rendered sphere and collision sphere deliberately use the exact same
	# radius and center, so the visible hand shows the real contact volume.
	var visual := MeshInstance3D.new()
	visual.name = "HandVisual"
	var mesh := SphereMesh.new()
	mesh.radius = hand_radius
	mesh.height = hand_radius * 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = hand_color
	material.roughness = 0.35
	material.emission_enabled = true
	material.emission = hand_color * 0.35
	material.emission_energy_multiplier = 0.8
	visual.material_override = material
	follower.add_child(visual)

	# Followers are siblings of Player, not children. Their world positions
	# therefore stay planted while the player moves away from a contact.
	get_tree().current_scene.add_child(follower)
	return follower

func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return

	_update_body_hitbox(delta)

	var left_target := _get_hand_target(left_hand)
	var right_target := _get_hand_target(right_hand)

	_left_contact = _move_follower(_left_follower, left_hand, left_target, true, delta, true)
	_right_contact = _move_follower(_right_follower, right_hand, right_target, true, delta, false)

	var left_offset := Vector3.ZERO
	var right_offset := Vector3.ZERO
	if _left_contact:
		left_offset = (_left_follower.global_position - left_target).limit_length(max_arm_reach)
	if _right_contact:
		right_offset = (_right_follower.global_position - right_target).limit_length(max_arm_reach)

	var movement := Vector3.ZERO
	if _left_contact and _right_contact:
		movement = (left_offset + right_offset) * 0.5
	elif _left_contact:
		movement = left_offset
	elif _right_contact:
		movement = right_offset

	if _left_contact or _right_contact:
		velocity = movement / delta
		_was_hand_moving = true
	elif _was_hand_moving:
		# Preserve the average player velocity when the final hand releases.
		if _velocity_average.length() > velocity_limit:
			velocity = _velocity_average * jump_multiplier
			velocity = velocity.limit_length(max_jump_speed)
		else:
			velocity = Vector3.ZERO
		_was_hand_moving = false

	if is_on_floor() and not (_left_contact or _right_contact):
		velocity.x *= maxf(0.0, 1.0 - body_friction * delta)
		velocity.z *= maxf(0.0, 1.0 - body_friction * delta)
	else:
		velocity += Vector3.DOWN * gravity * delta

	move_and_slide()

	# Keep the feet exactly on nearby walkable surfaces. This supplements
	# CharacterBody3D floor snapping and prevents a visible floating gap.
	if not (_left_contact or _right_contact) and velocity.y <= 0.0:
		_correct_ground_height()

	# Re-sweep after the player moves. This keeps both followers synchronized
	# with the new controller positions without carrying them with the player.
	left_target = _get_hand_target(left_hand)
	right_target = _get_hand_target(right_hand)
	_move_follower(_left_follower, left_hand, left_target, false, delta, true)
	_move_follower(_right_follower, right_hand, right_target, false, delta, false)

	_store_velocity(delta)

	if global_position.y < -12.0:
		_respawn()

func _correct_ground_height() -> void:
	var space := get_world_3d().direct_space_state
	var feet := global_position
	var ray_start := feet + Vector3.UP * ground_probe_up
	var ray_end := feet - Vector3.UP * ground_probe_down
	var query := PhysicsRayQueryParameters3D.create(ray_start, ray_end, 1, [get_rid()])
	query.collide_with_areas = false
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return

	var surface_normal: Vector3 = hit.get("normal", Vector3.UP)
	if surface_normal.dot(Vector3.UP) < 0.65:
		return

	var surface_y: float = hit.position.y
	var foot_gap := global_position.y - surface_y
	if foot_gap >= -0.025 and foot_gap <= ground_snap_tolerance:
		global_position.y = surface_y
		velocity.y = 0.0

func _get_hand_target(tracker: XRController3D) -> Vector3:
	if not is_instance_valid(tracker):
		return global_position

	var target: Vector3 = tracker.global_transform * hand_tracking_offset
	if not is_instance_valid(head_camera):
		return target

	# Standing players naturally hold their hands well above the floor.
	# Extend only the downward part of the virtual arm so the hands can reach
	# the ground without moving the headset, player body, or floor itself.
	var shoulder_y := head_camera.global_position.y - shoulder_height_below_head
	if target.y < shoulder_y:
		target.y = shoulder_y + (target.y - shoulder_y) * downward_hand_reach_multiplier

	# Keep the virtual hand above the nearest world surface so the visible
	# hand sphere and its collider meet the floor instead of being placed
	# underneath it by the reach extension.
	var ray_start := Vector3(target.x, shoulder_y, target.z)
	var ray_end := Vector3(target.x, target.y - 1.0, target.z)
	var query := PhysicsRayQueryParameters3D.create(ray_start, ray_end, 1, [get_rid()])
	query.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var surface_y: float = hit.position.y
		target.y = maxf(target.y, surface_y + hand_radius)

	return target

func _move_follower(follower: CharacterBody3D, tracker: XRController3D, target: Vector3, apply_stick_force: bool, delta: float, is_left: bool) -> bool:
	if not is_instance_valid(follower) or not is_instance_valid(tracker):
		return false

	if not tracker.get_is_active() or not tracker.get_has_tracking_data():
		follower.visible = false
		if is_left:
			_left_tracking_ready = false
		else:
			_right_tracking_ready = false
		return false

	follower.visible = true
	var tracking_ready := _left_tracking_ready if is_left else _right_tracking_ready
	if not tracking_ready:
		follower.global_position = target
		if is_left:
			_left_tracking_ready = true
		else:
			_right_tracking_ready = true
		return false

	var motion := target - follower.global_position
	if apply_stick_force:
		var safe_delta := clampf(delta, 0.0005, 0.05)
		motion += Vector3.DOWN * stick_force * gravity * safe_delta * safe_delta

	if motion.length_squared() < 0.00000001:
		return false

	var collision := follower.move_and_collide(motion, false, 0.001, true)
	return collision != null

func _store_velocity(delta: float) -> void:
	if _velocity_history.is_empty():
		return
	var safe_delta := maxf(delta, 0.0005)
	var current_velocity := (global_position - _previous_player_position) / safe_delta
	var oldest_velocity := _velocity_history[_velocity_index]
	_velocity_average += (current_velocity - oldest_velocity) / float(_velocity_history.size())
	_velocity_history[_velocity_index] = current_velocity
	_velocity_index = (_velocity_index + 1) % _velocity_history.size()
	_previous_player_position = global_position

func _respawn() -> void:
	global_position = spawn_position
	velocity = Vector3.ZERO
	_velocity_average = Vector3.ZERO
	_velocity_history.fill(Vector3.ZERO)
	_previous_player_position = global_position
	_was_hand_moving = false
	_left_contact = false
	_right_contact = false
	_left_tracking_ready = false
	_right_tracking_ready = false
	if is_instance_valid(_left_follower):
		_left_follower.global_position = _get_hand_target(left_hand)
	if is_instance_valid(_right_follower):
		_right_follower.global_position = _get_hand_target(right_hand)

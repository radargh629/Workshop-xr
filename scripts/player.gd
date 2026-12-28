extends CharacterBody3D

# Hand-driven locomotion with kinematic hand colliders.
# When a hand touches the top of a surface, it plants at that world position.
# Moving the tracked controller then moves the player around the planted hand,
# rather than allowing the hand collider to slide sideways across the floor.

@export var gravity: float = 9.81
@export var maximum_speed: float = 10.5
@export var terminal_velocity: float = 24.0
@export var hand_collision_radius: float = 0.12
@export var maximum_hand_push_speed: float = 12.0
@export var hand_contact_epsilon: float = 0.003
@export var ground_hand_release_distance: float = 0.20
@export var ground_hand_normal_threshold: float = 0.65
@export var air_drag: float = 0.985
@export var ground_drag: float = 0.90

@onready var left_hand: XRController3D = $XROrigin3D/LeftHand
@onready var right_hand: XRController3D = $XROrigin3D/RightHand

var _left_hand_body: CharacterBody3D
var _right_hand_body: CharacterBody3D

func _ready() -> void:
    floor_snap_length = 0.22
    floor_stop_on_slope = true
    safe_margin = 0.005

    # These collision bodies are children of the player so they follow the
    # tracked XR origin when the player moves, but collide only with world layer 1.
    _left_hand_body = _create_hand_body("LeftHandCollider", left_hand, Color(0.12, 0.85, 1.0), Color(0.05, 0.42, 0.65))
    _right_hand_body = _create_hand_body("RightHandCollider", right_hand, Color(1.0, 0.55, 0.15), Color(0.65, 0.22, 0.04))

func _physics_process(delta: float) -> void:
    if delta <= 0.0:
        return

    # Move the physical hands toward their tracked poses. A planted hand pushes
    # the player in the opposite direction when its controller is moved.
    var left_push := _move_hand_toward_tracking(_left_hand_body, left_hand, delta)
    var right_push := _move_hand_toward_tracking(_right_hand_body, right_hand, delta)

    var push_count := 0
    var push_displacement := Vector3.ZERO

    if left_push.length() > hand_contact_epsilon:
        push_displacement += left_push
        push_count += 1

    if right_push.length() > hand_contact_epsilon:
        push_displacement += right_push
        push_count += 1

    var was_on_floor := is_on_floor()

    if push_count > 0:
        # Average two simultaneous hand contacts so two planted hands do not
        # double the player's speed.
        push_displacement /= float(push_count)
        var hand_velocity := (push_displacement / delta).limit_length(maximum_hand_push_speed)

        velocity.x = hand_velocity.x
        velocity.z = hand_velocity.z

        # Vertical hand movement lets the player push off the floor and climb.
        if absf(hand_velocity.y) > 0.04:
            velocity.y = hand_velocity.y
    else:
        # Preserve some momentum after releasing a hand, with stronger friction
        # on the ground than in the air.
        var drag := ground_drag if was_on_floor else air_drag
        var drag_factor := pow(drag, delta * 90.0)
        velocity.x *= drag_factor
        velocity.z *= drag_factor

    # Apply gravity every airborne physics tick.
    if was_on_floor and velocity.y < 0.0:
        velocity.y = 0.0
    else:
        velocity.y = maxf(velocity.y - gravity * delta, -terminal_velocity)

    var horizontal := Vector2(velocity.x, velocity.z).limit_length(maximum_speed)
    velocity.x = horizontal.x
    velocity.z = horizontal.y

    move_and_slide()

    if global_position.y < -12.0:
        _respawn()

func _create_hand_body(body_name: String, tracker: XRController3D, hand_color: Color, glow_color: Color) -> CharacterBody3D:
    var hand_body := CharacterBody3D.new()
    hand_body.name = body_name
    hand_body.collision_layer = 4
    hand_body.collision_mask = 1
    hand_body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
    hand_body.safe_margin = 0.001
    hand_body.max_slides = 6

    var collision := CollisionShape3D.new()
    collision.name = "HandCollision"
    var sphere_shape := SphereShape3D.new()
    sphere_shape.radius = hand_collision_radius
    collision.shape = sphere_shape
    hand_body.add_child(collision)

    var visual := MeshInstance3D.new()
    visual.name = "HandVisual"
    var sphere_mesh := SphereMesh.new()
    sphere_mesh.radius = hand_collision_radius * 0.88
    sphere_mesh.height = hand_collision_radius * 1.76
    sphere_mesh.radial_segments = 16
    sphere_mesh.rings = 8
    visual.mesh = sphere_mesh

    var material := StandardMaterial3D.new()
    material.albedo_color = hand_color
    material.roughness = 0.32
    material.metallic = 0.05
    material.emission_enabled = true
    material.emission = glow_color
    material.emission_energy_multiplier = 1.2
    visual.material_override = material
    hand_body.add_child(visual)

    hand_body.set_meta("ground_anchored", false)
    add_child(hand_body)
    hand_body.global_position = tracker.global_position
    return hand_body

func _move_hand_toward_tracking(hand_body: CharacterBody3D, tracker: XRController3D, delta: float) -> Vector3:
    if not is_instance_valid(hand_body) or not is_instance_valid(tracker):
        return Vector3.ZERO

    # Controllers can be created before the Quest runtime starts tracking them.
    # Clear any old anchor while tracking is unavailable.
    if not tracker.get_is_active() or not tracker.get_has_tracking_data():
        hand_body.visible = false
        hand_body.velocity = Vector3.ZERO
        hand_body.set_meta("tracking_ready", false)
        hand_body.set_meta("ground_anchored", false)
        return Vector3.ZERO

    hand_body.visible = true
    if not bool(hand_body.get_meta("tracking_ready", false)):
        hand_body.global_position = tracker.global_position
        hand_body.set_meta("tracking_ready", true)
        hand_body.set_meta("ground_anchored", false)
        return Vector3.ZERO

    var target_position := tracker.global_position

    # A planted hand stays at its original world-space contact point. Since the
    # hand collider is parented to the player, restore that world position after
    # player movement each physics tick. The remaining controller offset becomes
    # locomotion instead of making the hand skate across the surface.
    if bool(hand_body.get_meta("ground_anchored", false)):
        var anchor_position: Vector3 = hand_body.get_meta("ground_anchor_position", hand_body.global_position)
        var anchor_normal: Vector3 = hand_body.get_meta("ground_anchor_normal", Vector3.UP)
        hand_body.global_position = anchor_position

        var offset_from_anchor := target_position - anchor_position
        var distance_away_from_surface := offset_from_anchor.dot(anchor_normal)

        # Lift the hand far enough away from the surface to release it.
        if distance_away_from_surface <= ground_hand_release_distance:
            # Moving away from the surface should not pull the player toward it.
            # Pressing into it and moving sideways still pushes the player away.
            var outward_motion := maxf(distance_away_from_surface, 0.0)
            var blocked_motion := offset_from_anchor - anchor_normal * outward_motion
            if blocked_motion.length() <= hand_contact_epsilon:
                return Vector3.ZERO
            return -blocked_motion

        hand_body.set_meta("ground_anchored", false)

    var start_position := hand_body.global_position
    var requested_motion := target_position - start_position

    if requested_motion.length_squared() <= 0.0000001:
        hand_body.velocity = Vector3.ZERO
        return Vector3.ZERO

    # Sweep the hand sphere toward the controller and inspect the contacts.
    hand_body.velocity = requested_motion / delta
    hand_body.move_and_slide()
    hand_body.velocity = Vector3.ZERO

    # Plant only on upward-facing surfaces (the ground, platforms, and the tops
    # of climbable objects). Vertical walls remain free to slide along.
    for collision_index in range(hand_body.get_slide_collision_count()):
        var collision := hand_body.get_slide_collision(collision_index)
        var surface_normal := collision.get_normal()
        if surface_normal.dot(Vector3.UP) >= ground_hand_normal_threshold:
            hand_body.set_meta("ground_anchored", true)
            hand_body.set_meta("ground_anchor_position", hand_body.global_position)
            hand_body.set_meta("ground_anchor_normal", surface_normal.normalized())
            break

    var blocked_motion := target_position - hand_body.global_position
    if blocked_motion.length() <= hand_contact_epsilon:
        return Vector3.ZERO

    return -blocked_motion

func _respawn() -> void:
    global_position = Vector3(0.0, 0.0, 2.7)
    velocity = Vector3.ZERO
    if is_instance_valid(_left_hand_body):
        _left_hand_body.set_meta("ground_anchored", false)
        _left_hand_body.global_position = left_hand.global_position
    if is_instance_valid(_right_hand_body):
        _right_hand_body.set_meta("ground_anchored", false)
        _right_hand_body.global_position = right_hand.global_position

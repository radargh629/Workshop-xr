extends CharacterBody3D

# Gorilla Tag-inspired locomotion: when a tracked hand touches the level,
# the player is moved in the opposite direction to the hand's movement.

@export var gravity: float = 9.8
@export var maximum_speed: float = 13.0
@export var hand_collision_radius: float = 0.14

@onready var left_hand: XRController3D = $XROrigin3D/LeftHand
@onready var right_hand: XRController3D = $XROrigin3D/RightHand

var _hand_probe: SphereShape3D
var _left_previous_position: Vector3
var _right_previous_position: Vector3

func _ready() -> void:
    _hand_probe = SphereShape3D.new()
    _hand_probe.radius = hand_collision_radius
    _left_previous_position = left_hand.global_position
    _right_previous_position = right_hand.global_position

func _physics_process(delta: float) -> void:
    var push_total := Vector3.ZERO
    var touching_hands := 0

    var left_position := left_hand.global_position
    if _hand_touches_world(left_position):
        push_total += _left_previous_position - left_position
        touching_hands += 1

    var right_position := right_hand.global_position
    if _hand_touches_world(right_position):
        push_total += _right_previous_position - right_position
        touching_hands += 1

    if touching_hands > 0:
        var hand_velocity := push_total / float(touching_hands) / maxf(delta, 0.0001)
        velocity.x = hand_velocity.x
        velocity.z = hand_velocity.z
        if absf(hand_velocity.y) > 0.035:
            velocity.y = hand_velocity.y
    else:
        # Keep some momentum after releasing the wall, then gently slow down.
        var drag := pow(0.992, delta * 90.0)
        velocity.x *= drag
        velocity.z *= drag

    if not is_on_floor():
        velocity.y -= gravity * delta
    elif velocity.y < 0.0:
        velocity.y = -0.15

    velocity = velocity.limit_length(maximum_speed)
    move_and_slide()

    # Store positions after moving the player so a planted hand stays planted.
    _left_previous_position = left_hand.global_position
    _right_previous_position = right_hand.global_position

    if global_position.y < -12.0:
        _respawn()

func _hand_touches_world(world_position: Vector3) -> bool:
    var query := PhysicsShapeQueryParameters3D.new()
    query.shape = _hand_probe
    query.transform = Transform3D(Basis.IDENTITY, world_position)
    query.collision_mask = 1
    query.collide_with_bodies = true
    query.collide_with_areas = false
    query.exclude = [get_rid()]

    var space := get_world_3d().direct_space_state
    return not space.intersect_shape(query, 1).is_empty()

func _respawn() -> void:
    global_position = Vector3(0.0, 0.0, 2.7)
    velocity = Vector3.ZERO

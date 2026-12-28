extends Node3D

# Canopy Climb VR: a small standalone VR climbing playground.
# Movement is driven by pushing tracked controller hands against the world.

var player: CharacterBody3D

func _ready() -> void:
    _build_environment()
    _build_playground()
    _build_trees()
    _build_tutorial_board()
    _create_player()
    _setup_xr()

func _setup_xr() -> void:
    var openxr: XRInterface = XRServer.find_interface("OpenXR")
    if openxr == null:
        push_error("Canopy Climb VR: OpenXR interface is missing from this build.")
        return

    if not openxr.is_initialized():
        print("Canopy Climb VR: Initializing OpenXR...")
        if not openxr.initialize():
            push_error("Canopy Climb VR: OpenXR initialization failed. Check headset runtime and Android XR loader.")
            return

    get_viewport().use_xr = true
    print("Canopy Climb VR: OpenXR initialized; immersive rendering enabled.")

func _material(color: Color, roughness: float = 0.85, metallic: float = 0.0, emission: Color = Color.BLACK) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness
    material.metallic = metallic
    if emission != Color.BLACK:
        material.emission_enabled = true
        material.emission = emission
        material.emission_energy_multiplier = 1.4
    return material

func _add_box(label: String, size: Vector3, pos: Vector3, material: Material, rotation: Vector3 = Vector3.ZERO) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.name = label
    body.position = pos
    body.rotation = rotation
    body.collision_layer = 1
    body.collision_mask = 0

    var collision := CollisionShape3D.new()
    var box_shape := BoxShape3D.new()
    box_shape.size = size
    collision.shape = box_shape
    body.add_child(collision)

    var visual := MeshInstance3D.new()
    var box_mesh := BoxMesh.new()
    box_mesh.size = size
    visual.mesh = box_mesh
    visual.material_override = material
    body.add_child(visual)

    add_child(body)
    return body

func _add_cylinder(label: String, radius: float, height: float, pos: Vector3, material: Material, rotation: Vector3 = Vector3.ZERO) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.name = label
    body.position = pos
    body.rotation = rotation
    body.collision_layer = 1
    body.collision_mask = 0

    var collision := CollisionShape3D.new()
    var cylinder_shape := CylinderShape3D.new()
    cylinder_shape.radius = radius
    cylinder_shape.height = height
    collision.shape = cylinder_shape
    body.add_child(collision)

    var visual := MeshInstance3D.new()
    var cylinder_mesh := CylinderMesh.new()
    cylinder_mesh.top_radius = radius
    cylinder_mesh.bottom_radius = radius
    cylinder_mesh.height = height
    cylinder_mesh.radial_segments = 16
    visual.mesh = cylinder_mesh
    visual.material_override = material
    body.add_child(visual)

    add_child(body)
    return body

func _add_sphere_visual(label: String, radius: float, pos: Vector3, material: Material) -> void:
    var visual := MeshInstance3D.new()
    visual.name = label
    var sphere := SphereMesh.new()
    sphere.radius = radius
    sphere.height = radius * 2.0
    sphere.radial_segments = 16
    sphere.rings = 8
    visual.mesh = sphere
    visual.material_override = material
    visual.position = pos
    add_child(visual)

func _add_label(label_text: String, pos: Vector3, font_size: int, color: Color) -> void:
    var label := Label3D.new()
    label.text = label_text
    label.position = pos
    label.font_size = font_size
    label.pixel_size = 0.003
    label.modulate = color
    label.outline_size = 6
    add_child(label)

func _build_environment() -> void:
    var world := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color(0.38, 0.66, 0.83)
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.72, 0.82, 0.88)
    environment.ambient_light_energy = 0.8
    world.environment = environment
    add_child(world)

    var sun := DirectionalLight3D.new()
    sun.name = "Sun"
    sun.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
    sun.light_color = Color(1.0, 0.91, 0.76)
    sun.light_energy = 1.15
    sun.shadow_enabled = true
    add_child(sun)

func _build_playground() -> void:
    var grass := _material(Color(0.20, 0.43, 0.24))
    var dark_grass := _material(Color(0.13, 0.31, 0.20))
    var stone := _material(Color(0.34, 0.39, 0.42), 0.96)
    var wood := _material(Color(0.34, 0.18, 0.09), 0.9)
    var wood_light := _material(Color(0.56, 0.34, 0.17), 0.85)
    var metal := _material(Color(0.20, 0.29, 0.33), 0.38, 0.65)
    var orange := _material(Color(0.95, 0.39, 0.12), 0.55, 0.1)
    var gold := _material(Color(0.98, 0.72, 0.20), 0.45, 0.15, Color(0.98, 0.45, 0.08))

    _add_box("Ground", Vector3(40.0, 0.6, 42.0), Vector3(0.0, -0.3, -5.0), grass)
    _add_box("WestBoundary", Vector3(0.6, 8.0, 42.0), Vector3(-20.0, 3.7, -5.0), dark_grass)
    _add_box("EastBoundary", Vector3(0.6, 8.0, 42.0), Vector3(20.0, 3.7, -5.0), dark_grass)
    _add_box("FarBoundary", Vector3(40.0, 8.0, 0.6), Vector3(0.0, 3.7, -26.0), dark_grass)

    _add_box("SpawnDeck", Vector3(4.0, 0.45, 4.0), Vector3(0.0, 0.22, 2.4), metal)
    _add_cylinder("FirstBoulder", 0.95, 1.35, Vector3(0.0, 0.68, -2.3), stone)
    _add_box("StepEast", Vector3(1.8, 0.4, 1.8), Vector3(1.9, 0.85, -4.5), wood_light)
    _add_box("StepEastHigh", Vector3(1.8, 0.4, 1.8), Vector3(3.5, 1.9, -6.5), orange)
    _add_box("StepEastTop", Vector3(2.2, 0.45, 2.0), Vector3(5.2, 3.0, -8.7), metal)

    _add_cylinder("ClimbPole", 0.48, 5.2, Vector3(-2.2, 2.6, -6.1), wood)
    _add_cylinder("PoleBranch", 0.2, 3.4, Vector3(-2.2, 4.1, -6.1), wood_light, Vector3(0.0, 0.0, PI / 2.0))
    _add_box("WestStepOne", Vector3(1.7, 0.4, 1.5), Vector3(-4.1, 0.75, -7.0), stone)
    _add_box("WestStepTwo", Vector3(1.7, 0.4, 1.5), Vector3(-4.1, 1.55, -8.7), stone)
    _add_box("WestStepThree", Vector3(1.7, 0.4, 1.5), Vector3(-4.1, 2.35, -10.4), stone)
    _add_box("WestUpperDeck", Vector3(3.0, 0.45, 2.5), Vector3(-4.1, 3.1, -12.4), metal)

    # A simple set of monkey bars. The rounded bars and posts are all climbable.
    for x in [-2.4, 2.4]:
        for z in [-12.5, -16.0]:
            _add_cylinder("MonkeyBarPost", 0.2, 4.2, Vector3(x, 2.1, z), wood)
    for z in [-12.5, -14.2, -16.0]:
        _add_cylinder("MonkeyBar", 0.12, 4.8, Vector3(0.0, 4.0, z), orange, Vector3(0.0, 0.0, PI / 2.0))
    _add_box("MonkeyBarsLanding", Vector3(4.4, 0.45, 2.0), Vector3(0.0, 2.1, -18.3), metal)

    # A climbable tower and a bright finish beacon.
    _add_box("TowerLowerStep", Vector3(3.0, 0.5, 3.0), Vector3(7.0, 0.55, -16.5), stone)
    _add_box("TowerMiddleStep", Vector3(2.6, 0.5, 2.6), Vector3(7.0, 2.0, -18.0), wood_light)
    _add_box("TowerUpperStep", Vector3(2.4, 0.5, 2.4), Vector3(5.5, 3.5, -19.3), orange)
    _add_box("FinishPlatform", Vector3(3.8, 0.55, 3.8), Vector3(2.0, 6.1, -20.0), gold)
    _add_cylinder("FinishBeacon", 0.12, 3.8, Vector3(2.0, 8.25, -20.0), gold)
    _add_label("TOP OF THE CANOPY!", Vector3(2.0, 10.4, -20.0), 42, Color(1.0, 0.92, 0.54))

func _build_trees() -> void:
    var bark := _material(Color(0.28, 0.14, 0.08))
    var branch_material := _material(Color(0.39, 0.21, 0.11))
    var leaf_a := _material(Color(0.14, 0.42, 0.22), 0.95)
    var leaf_b := _material(Color(0.20, 0.52, 0.27), 0.95)

    _make_tree(Vector3(-8.0, 0.0, -5.0), 1.15, bark, branch_material, leaf_a)
    _make_tree(Vector3(9.0, 0.0, -8.0), 0.95, bark, branch_material, leaf_b)
    _make_tree(Vector3(-9.0, 0.0, -17.0), 1.25, bark, branch_material, leaf_b)
    _make_tree(Vector3(12.0, 0.0, -19.0), 1.1, bark, branch_material, leaf_a)

func _make_tree(center: Vector3, scale_factor: float, bark: Material, branches: Material, leaves: Material) -> void:
    var trunk_height := 6.0 * scale_factor
    var trunk_radius := 0.48 * scale_factor
    _add_cylinder("ClimbableTreeTrunk", trunk_radius, trunk_height, center + Vector3(0.0, trunk_height * 0.5, 0.0), bark)
    _add_cylinder("TreeBranchX", 0.19 * scale_factor, 3.5 * scale_factor, center + Vector3(0.0, trunk_height * 0.72, 0.0), branches, Vector3(0.0, 0.0, PI / 2.0))
    _add_cylinder("TreeBranchZ", 0.17 * scale_factor, 3.0 * scale_factor, center + Vector3(0.0, trunk_height * 0.82, 0.0), branches, Vector3(PI / 2.0, 0.0, 0.0))
    _add_sphere_visual("TreeCanopy", 1.65 * scale_factor, center + Vector3(0.0, trunk_height + 1.2 * scale_factor, 0.0), leaves)
    _add_sphere_visual("TreeCanopySide", 1.1 * scale_factor, center + Vector3(1.1 * scale_factor, trunk_height + 0.8 * scale_factor, 0.2), leaves)

func _build_tutorial_board() -> void:
    var board_material := _material(Color(0.035, 0.085, 0.095), 0.65, 0.2)
    _add_box("TutorialBoard", Vector3(4.0, 1.8, 0.12), Vector3(0.0, 2.75, 0.15), board_material)
    _add_label("CANOPY CLIMB\n\nPUSH YOUR HANDS AGAINST SURFACES\nTHEN SWING YOUR ARMS BACK\n\nCLIMB THE TREES AND MONKEY BARS\nREACH THE GOLD PLATFORM!", Vector3(0.0, 2.25, 0.24), 25, Color(0.78, 1.0, 0.88))

func _create_player() -> void:
    player = CharacterBody3D.new()
    player.name = "Player"
    player.set_script(load("res://scripts/player.gd"))
    player.position = Vector3(0.0, 0.0, 2.7)
    player.collision_layer = 2
    player.collision_mask = 1
    player.floor_snap_length = 0.22
    player.safe_margin = 0.01

    var body_collision := CollisionShape3D.new()
    body_collision.name = "BodyCollision"
    body_collision.position.y = 0.82
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.28
    capsule.height = 1.65
    body_collision.shape = capsule
    player.add_child(body_collision)

    var origin := XROrigin3D.new()
    origin.name = "XROrigin3D"
    player.add_child(origin)

    var camera := XRCamera3D.new()
    camera.name = "XRCamera3D"
    camera.current = true
    camera.near = 0.05
    camera.far = 120.0
    origin.add_child(camera)

    _create_hand(origin, "LeftHand", "left_hand", Color(0.12, 0.85, 1.0), Color(0.05, 0.42, 0.65))
    _create_hand(origin, "RightHand", "right_hand", Color(1.0, 0.55, 0.15), Color(0.65, 0.22, 0.04))

    add_child(player)

func _create_hand(origin: XROrigin3D, node_name: String, tracker_name: String, hand_color: Color, glow_color: Color) -> void:
    var hand := XRController3D.new()
    hand.name = node_name
    hand.tracker = StringName(tracker_name)
    hand.pose = &"grip"
    origin.add_child(hand)

    var hand_visual := MeshInstance3D.new()
    hand_visual.name = "HandVisual"
    var sphere := SphereMesh.new()
    sphere.radius = 0.105
    sphere.height = 0.21
    sphere.radial_segments = 16
    sphere.rings = 8
    hand_visual.mesh = sphere
    hand_visual.material_override = _material(hand_color, 0.32, 0.05, glow_color)
    hand.add_child(hand_visual)

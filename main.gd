extends Node3D

# Workshop XR starter scene.
# This is a safe, fictional training-tool sandbox: no functional firearm mechanics.

var xr_interface: XRInterface
var status_label: Label3D
var parts := {}
var snapped := {}
var held_part: Node3D

func _ready() -> void:
    _build_room()
    _build_workbench()
    _build_tutorial()
    _build_parts()
    _setup_xr()

func _setup_xr() -> void:
    xr_interface = XRServer.find_interface("OpenXR")
    if xr_interface and xr_interface.is_initialized():
        get_viewport().use_xr = true
    else:
        print("OpenXR not active. Running desktop preview.")

func _mat(color: Color, roughness := 0.7, metallic := 0.0) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = roughness
    m.metallic = metallic
    return m

func _box(parent: Node3D, label: String, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = size
    var node := MeshInstance3D.new()
    node.name = label
    node.mesh = mesh
    node.material_override = material
    node.position = pos
    parent.add_child(node)
    return node

func _build_room() -> void:
    var concrete := _mat(Color(0.17, 0.19, 0.20), 0.95)
    _box(self, "ConcreteFloor", Vector3(24, 0.2, 36), Vector3(0, -0.1, -8), concrete)
    var wall := _mat(Color(0.25, 0.27, 0.28), 0.9)
    _box(self, "BackWall", Vector3(24, 6, 0.25), Vector3(0, 3, -26), wall)
    _box(self, "LeftWall", Vector3(0.25, 6, 36), Vector3(-12, 3, -8), wall)
    _box(self, "RightWall", Vector3(0.25, 6, 36), Vector3(12, 3, -8), wall)
    var world_env := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.48, 0.53, 0.57)
    env.ambient_light_energy = 0.65
    world_env.environment = env
    add_child(world_env)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -25, 0)
    sun.light_energy = 1.2
    sun.shadow_enabled = true
    add_child(sun)
    for z in [0.0, -7.0, -14.0, -21.0]:
        var lamp := OmniLight3D.new()
        lamp.position = Vector3(0, 5.2, z)
        lamp.light_color = Color(1.0, 0.76, 0.52)
        lamp.light_energy = 2.0
        lamp.omni_range = 9.0
        add_child(lamp)

func _build_workbench() -> void:
    var bench := Node3D.new()
    bench.name = "Workbench"
    bench.position = Vector3(0, 0, 1.0)
    add_child(bench)
    var wood := _mat(Color(0.32, 0.17, 0.09), 0.78)
    var metal := _mat(Color(0.16, 0.19, 0.21), 0.35, 0.75)
    _box(bench, "WoodenTop", Vector3(3.4, 0.16, 1.4), Vector3(0, 1.0, 0), wood)
    for x in [-1.45, 1.45]:
        for z in [-0.55, 0.55]:
            _box(bench, "Leg", Vector3(0.12, 0.95, 0.12), Vector3(x, 0.45, z), metal)
    var reset := _box(bench, "ResetButton", Vector3(0.28, 0.07, 0.22), Vector3(1.25, 1.12, -0.48), _mat(Color(0.65, 0.12, 0.09), 0.35))
    reset.set_meta("action", "reset")

func _build_tutorial() -> void:
    var board := Node3D.new()
    board.position = Vector3(0, 2.55, 0.2)
    add_child(board)
    _box(board, "Board", Vector3(2.8, 1.1, 0.08), Vector3.ZERO, _mat(Color(0.045, 0.08, 0.09), 0.85))
    var text := Label3D.new()
    text.text = "WORKSHOP XR\n\n1. Grab a module\n2. Match it to a glowing socket\n3. Inspect your custom build\n4. Reset to start again"
    text.font_size = 30
    text.position = Vector3(-1.25, 0.38, 0.06)
    text.pixel_size = 0.002
    text.modulate = Color(0.82, 0.95, 0.88)
    board.add_child(text)

func _make_part(id: String, label: String, color: Color, pos: Vector3) -> void:
    var body := RigidBody3D.new()
    body.name = id
    body.position = pos
    body.mass = 0.5
    var mesh := BoxMesh.new()
    mesh.size = Vector3(0.22, 0.16, 0.36)
    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.material_override = _mat(color, 0.35, 0.72)
    body.add_child(visual)
    var shape := CollisionShape3D.new()
    var box_shape := BoxShape3D.new()
    box_shape.size = mesh.size
    shape.shape = box_shape
    body.add_child(shape)
    var tag := Label3D.new()
    tag.text = label
    tag.position.y = 0.2
    tag.font_size = 28
    tag.pixel_size = 0.002
    body.add_child(tag)
    add_child(body)
    parts[id] = body

func _build_parts() -> void:
    _make_part("core", "Core", Color(0.28, 0.35, 0.39), Vector3(-0.75, 1.18, 0.85))
    _make_part("front_module", "Front module", Color(0.42, 0.48, 0.51), Vector3(-0.25, 1.18, 0.85))
    _make_part("upper_module", "Upper module", Color(0.24, 0.30, 0.34), Vector3(0.25, 1.18, 0.85))
    _make_part("power_module", "Power module", Color(0.48, 0.32, 0.16), Vector3(0.75, 1.18, 0.85))

func _process(_delta: float) -> void:
    pass

func reset_parts() -> void:
    var homes := {
        "core": Vector3(-0.75, 1.18, 0.85),
        "front_module": Vector3(-0.25, 1.18, 0.85),
        "upper_module": Vector3(0.25, 1.18, 0.85),
        "power_module": Vector3(0.75, 1.18, 0.85)
    }
    for id in parts:
        var body: RigidBody3D = parts[id]
        body.freeze = false
        body.global_position = homes[id]
    snapped.clear()

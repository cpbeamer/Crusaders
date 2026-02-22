extends CharacterBody3D

@export var speed: float = 2.0
@export var charge_speed: float = 12.0
@export var attack_range: float = 2.5
@export var charge_windup: float = 1.5

var gravity = ProjectSettings.get_setting("physics/3d/default_gravity")
var player: Node3D = null

enum State { IDLE, TRACKING, WINDUP, CHARGING, RECOVERING }
var current_state: State = State.IDLE
var state_timer: float = 0.0

@onready var mesh = $CollisionShape3D/MeshInstance3D
# Assuming the mesh has a material we can override color on
@onready var original_material = StandardMaterial3D.new()

func _ready():
	original_material.albedo_color = Color.DARK_RED
	mesh.set_surface_override_material(0, original_material)
	# Find player in the scene (quick n dirty for prototype)
	player = get_tree().get_first_node_in_group("player")
	if not player:
		# Fallback to absolute path in prototype main scene
		player = get_node_or_null("/root/Main/Player")
	
	if player:
		current_state = State.TRACKING

func _physics_process(delta):
	# Add the gravity.
	if not is_on_floor():
		velocity.y -= gravity * delta

	match current_state:
		State.IDLE:
			if player:
				current_state = State.TRACKING
				
		State.TRACKING:
			if not player: return
			
			var direction = global_position.direction_to(player.global_position)
			# Flat projection
			direction.y = 0
			direction = direction.normalized()
			
			velocity.x = direction.x * speed
			velocity.z = direction.z * speed
			
			var look_target = global_position - direction
			if look_target.distance_to(global_position) > 0.1:
				look_at(look_target, Vector3.UP)
			
			if global_position.distance_to(player.global_position) < attack_range + 3.0:
				_start_windup()
				
		State.WINDUP:
			velocity.x = move_toward(velocity.x, 0, speed)
			velocity.z = move_toward(velocity.z, 0, speed)
			
			# Look at player during windup
			if player:
				var direction = global_position.direction_to(player.global_position)
				direction.y = 0
				var look_target = global_position - direction.normalized()
				if look_target.distance_to(global_position) > 0.1:
					look_at(look_target, Vector3.UP)

			state_timer -= delta
			if state_timer <= 0:
				_start_charge()
				
		State.CHARGING:
			state_timer -= delta
			if state_timer <= 0 or is_on_wall():
				_start_recovery()
				
		State.RECOVERING:
			velocity.x = move_toward(velocity.x, 0, speed)
			velocity.z = move_toward(velocity.z, 0, speed)
			state_timer -= delta
			if state_timer <= 0:
				_reset_to_tracking()

	move_and_slide()

func _start_windup():
	current_state = State.WINDUP
	state_timer = charge_windup
	# Visual tell: glow yellow
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color.YELLOW
	mat.emission_enabled = true
	mat.emission = Color.YELLOW * 2.0
	mesh.set_surface_override_material(0, mat)

func _start_charge():
	current_state = State.CHARGING
	state_timer = 0.5 # Charge duration
	
	# Visual tell: red
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color.RED
	mat.emission_enabled = true
	mat.emission = Color.RED * 4.0
	mesh.set_surface_override_material(0, mat)
	
	# Burst forward
	var forward = -transform.basis.z.normalized()
	velocity.x = forward.x * charge_speed
	velocity.z = forward.z * charge_speed

func _start_recovery():
	current_state = State.RECOVERING
	state_timer = 1.0 # Breather time
	# Visual tell: grey exhausted
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color.DIM_GRAY
	mesh.set_surface_override_material(0, mat)

func _reset_to_tracking():
	current_state = State.TRACKING
	mesh.set_surface_override_material(0, original_material)

extends CharacterBody3D

const SPEED = 5.0
const JUMP_VELOCITY = 4.5
const DODGE_VELOCITY = 10.0

# Stats
var max_health: float = 100.0
var current_health: float = 100.0
var max_stamina: float = 100.0
var current_stamina: float = 100.0
var stamina_regen_rate: float = 15.0
var dodge_stamina_cost: float = 25.0
var jump_stamina_cost: float = 15.0
var is_dodging: bool = false
var dodge_timer: float = 0.0
var dodge_duration: float = 0.3 # Reduced from 1.0 for snappier dodge
var move_direction: Vector3 = Vector3.ZERO

# Get the gravity from the project settings to be synced with RigidBody nodes.
var gravity = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var camera_pivot = $CameraPivot
# Only try to get UI if it exists as a child
@onready var stamina_bar = $PlayerUI/MarginContainer/VBoxContainer/StaminaBar if has_node("PlayerUI") else null

func _ready():
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _unhandled_input(event):
	if event is InputEventMouseMotion:
		# Rotate the player body horizontally based on mouse X
		rotate_y(-event.relative.x * 0.005)
		# Rotate the camera pivot vertically based on mouse Y
		camera_pivot.rotate_x(-event.relative.y * 0.005)
		camera_pivot.rotation.x = clamp(camera_pivot.rotation.x, -PI/4, PI/4)
	if event.is_action_pressed("ui_cancel"):
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _physics_process(delta):
	# Add the gravity.
	if not is_on_floor():
		velocity.y -= gravity * delta

	# Regenerate Stamina
	if current_stamina < max_stamina and not is_dodging:
		current_stamina += stamina_regen_rate * delta
		current_stamina = min(current_stamina, max_stamina)
		_update_stamina_ui()

	# Handle Dodge state
	if is_dodging:
		dodge_timer -= delta
		if dodge_timer <= 0:
			is_dodging = false
		else:
			# Continue dodge momentum
			velocity.x = move_direction.x * DODGE_VELOCITY
			velocity.z = move_direction.z * DODGE_VELOCITY
			move_and_slide()
			return # Skip normal movement input while dodging

	# Get the input direction
	var input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var direction = (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	
	# Handle Jump.
	if Input.is_action_just_pressed("ui_accept") and is_on_floor() and current_stamina >= jump_stamina_cost:
		velocity.y = JUMP_VELOCITY
		current_stamina -= jump_stamina_cost
		_update_stamina_ui()

	# Handle Dodge (using shift/sprint key commonly)
	# Assuming "ui_select" (Space) or we can use a new action. 
	# Let's use left shift if added to input map, otherwise just click
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and is_on_floor() and current_stamina >= dodge_stamina_cost and not is_dodging:
		if direction != Vector3.ZERO:
			move_direction = direction
		else:
			move_direction = -transform.basis.z # Dodge backward if no input
		
		is_dodging = true
		dodge_timer = dodge_duration
		current_stamina -= dodge_stamina_cost
		_update_stamina_ui()
		
		# Initial dodge burst
		velocity.x = move_direction.x * DODGE_VELOCITY
		velocity.z = move_direction.z * DODGE_VELOCITY
		move_and_slide()
		return

	# Handle normal movement/deceleration.
	if direction:
		velocity.x = direction.x * SPEED
		velocity.z = direction.z * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		velocity.z = move_toward(velocity.z, 0, SPEED)

	move_and_slide()

func _update_stamina_ui():
	if stamina_bar:
		stamina_bar.value = current_stamina

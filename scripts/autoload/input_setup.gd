extends Node
## Registers the complete input map at runtime so bindings live in readable code
## and work identically on a fresh checkout. Existing user bindings are preserved.

const DEADZONE := 0.22


func _ready() -> void:
	_register_keyboard_and_mouse()
	_register_gamepad()


func _ensure(action: String, deadzone: float = 0.2) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, deadzone)


func _key(action: String, keycode: Key) -> void:
	_ensure(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	InputMap.action_add_event(action, ev)


func _key_ctrl(action: String, keycode: Key) -> void:
	_ensure(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.ctrl_pressed = true
	InputMap.action_add_event(action, ev)


func _mouse(action: String, button: MouseButton) -> void:
	_ensure(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func _joy_button(action: String, button: JoyButton) -> void:
	_ensure(action)
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func _joy_axis(action: String, axis: JoyAxis, value: float) -> void:
	_ensure(action, DEADZONE)
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)


func _register_keyboard_and_mouse() -> void:
	_key("move_forward", KEY_W)
	_key("move_back", KEY_S)
	_key("move_left", KEY_A)
	_key("move_right", KEY_D)
	_key("jump", KEY_SPACE)
	_key("slide", KEY_C)
	_key("gear_shift", KEY_SHIFT)
	_key("parry", KEY_V)
	_key("launch_back", KEY_Q)
	_key("launch_forward", KEY_E)
	_key("overclock", KEY_F)
	_key("shield_charge", KEY_R)
	_key_ctrl("phase_dash", KEY_E)
	_key("grapple", KEY_G)
	_key("pause", KEY_ESCAPE)
	_key("restart", KEY_R)
	_key("toggle_help", KEY_H)
	_mouse("attack_light", MOUSE_BUTTON_LEFT)
	_mouse("throw_bomb", MOUSE_BUTTON_RIGHT)


func _register_gamepad() -> void:
	_joy_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_joy_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	_joy_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_joy_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_joy_axis("look_left", JOY_AXIS_RIGHT_X, -1.0)
	_joy_axis("look_right", JOY_AXIS_RIGHT_X, 1.0)
	_joy_axis("look_up", JOY_AXIS_RIGHT_Y, -1.0)
	_joy_axis("look_down", JOY_AXIS_RIGHT_Y, 1.0)
	_joy_button("jump", JOY_BUTTON_A)
	_joy_button("slide", JOY_BUTTON_B)
	_joy_button("gear_shift", JOY_BUTTON_LEFT_SHOULDER)
	_joy_button("attack_light", JOY_BUTTON_RIGHT_SHOULDER)
	_joy_button("throw_bomb", JOY_BUTTON_Y)
	_joy_button("parry", JOY_BUTTON_X)
	_joy_button("overclock", JOY_BUTTON_DPAD_DOWN)
	_joy_button("shield_charge", JOY_BUTTON_DPAD_UP)
	_joy_button("phase_dash", JOY_BUTTON_DPAD_RIGHT)
	_joy_button("grapple", JOY_BUTTON_DPAD_LEFT)
	_joy_button("pause", JOY_BUTTON_START)


func get_controls_text() -> String:
	return """KEYBOARD + MOUSE

W / A / D           Move forward + steer
S                   Brake, stop, then reverse
MOUSE              Look / aim
SPACE              Jump / double jump
C                  Slide  (press again to stand)
SHIFT (tap)        Downshift one gear
SHIFT (hold)       Spam drive: mash either LMB or RMB
LMB                Sword slash
RMB                Attract bomb (4–10 enemies)
Q / E              Back-throw / forward-throw
CTRL + LMB         Air-cut wave
CTRL + RMB         Time freeze / marked execution
V                  Parry
R                  Shield Charge
F                  Overclock Sacrifice
G                  Grapple Pivot
CTRL + E           Phase Dash (Gear 3)
S + SPACE          Kinetic Shockwave
ESC                Pause

GEAR SHIFTING
Hold SHIFT and keep W held. Mash either LMB or RMB — no alternation required.
The horizontal yellow-to-red meter fills with your click rate.
Each of the six gears demands a faster sustained rate than the last.
When the meter maxes, the next gear engages automatically.
Let the meter drop and the shift attempt cools down.
Tapping SHIFT alone downshifts one gear.
Releasing W cancels the active gear and applies a strong brake.
Holding S at a stop reverses; S while moving brakes.
Hitting a wall hard tears one gear away.

CONTROLLER
Left stick move · Right stick look · A jump · B slide
LB gear mode · mash X or Y · X parry · Y bomb · RB slash
DPAD LEFT grapple · DPAD RIGHT phase · Q/E are keyboard body-throws.
Pull the left stick down to brake/reverse."""

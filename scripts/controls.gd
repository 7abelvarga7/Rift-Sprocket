extends RefCounted
## Keyboard/mouse and standard Xbox-style inputs share the same gameplay contract.
const DEADZONE := 0.19
const MENU_DEADZONE := 0.56
const GAME_KEYS := [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SPACE,KEY_SHIFT,KEY_CTRL,KEY_F]
var using_controller := false
var device := -1
var axes: Dictionary = {}
var buttons: Dictionary = {}
var blocked_axes: Dictionary = {}
var blocked_buttons: Dictionary = {}
var blocked_keys: Dictionary = {}
var blocked_mouse: Dictionary = {}
var menu_last := Vector2i.ZERO
var menu_delay := 0.0
var menu_wait_neutral := false

func observe(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion or event is InputEventJoypadButton:
		if device!=event.device:
			clear_controller()
			device = event.device
		if event is InputEventJoypadMotion:
			axes[event.axis] = event.axis_value
			if absf(event.axis_value)<=DEADZONE: blocked_axes.erase(event.axis)
			if absf(event.axis_value)>DEADZONE: using_controller = true
			return true
		var was_down: bool = buttons.get(event.button_index,false)
		buttons[event.button_index] = event.pressed
		if not event.pressed: blocked_buttons.erase(event.button_index)
		if event.pressed: using_controller = true
		return event.pressed and not was_down and not blocked_buttons.has(event.button_index)
	if event is InputEventKey:
		if not event.pressed: blocked_keys.erase(event.physical_keycode)
		if event.pressed: using_controller = false
	elif event is InputEventMouseButton:
		if not event.pressed: blocked_mouse.erase(event.button_index)
		if event.pressed: using_controller = false
	elif event is InputEventMouseMotion and event.relative.length_squared()>4:
		using_controller = false
	return true

func clear_controller() -> void:
	axes.clear()
	buttons.clear()
	blocked_axes.clear()
	blocked_buttons.clear()
	device = -1
	using_controller = false
	reset_menu()

static func stick(x: float, y: float, deadzone := DEADZONE) -> Vector2:
	var raw := Vector2(x,y).limit_length(1)
	if raw.length()<=deadzone: return Vector2.ZERO
	return raw.normalized()*((raw.length()-deadzone)/(1-deadzone))

func axis_value(axis: int, raw := false) -> float:
	if not raw and blocked_axes.has(axis): return 0
	return float(axes.get(axis,0.0))

func button_down(button: int, raw := false) -> bool:
	return bool(buttons.get(button,false)) and (raw or not blocked_buttons.has(button))

func move_axis() -> Vector2:
	return stick(axis_value(JOY_AXIS_LEFT_X),axis_value(JOY_AXIS_LEFT_Y))

func look_axis() -> Vector2:
	return stick(axis_value(JOY_AXIS_RIGHT_X),axis_value(JOY_AXIS_RIGHT_Y))

func trigger(axis: int) -> float:
	return clampf((axis_value(axis)-DEADZONE)/(1-DEADZONE),0,1)

func keyboard(code: Key) -> float:
	var held := Input.is_physical_key_pressed(code)
	if blocked_keys.has(code):
		if not held: blocked_keys.erase(code)
		return 0
	return float(held)

func key_value(code: Key, context := "walk") -> float:
	var pad := 0.0
	var move := move_axis()
	match code:
		KEY_W: pad = maxf(-move.y,trigger(JOY_AXIS_TRIGGER_RIGHT) if context=="vehicle" else 0)
		KEY_S: pad = maxf(move.y,trigger(JOY_AXIS_TRIGGER_LEFT) if context=="vehicle" else 0)
		KEY_A: pad = maxf(-move.x,0)
		KEY_D: pad = maxf(move.x,0)
		KEY_SPACE: pad = float(button_down(JOY_BUTTON_A))
		KEY_CTRL: pad = float(button_down(JOY_BUTTON_LEFT_SHOULDER))
		KEY_SHIFT: pad = maxf(float(button_down(JOY_BUTTON_RIGHT_SHOULDER)),trigger(JOY_AXIS_TRIGGER_LEFT) if context=="rings" else 0)
		KEY_F: pad = float(button_down(JOY_BUTTON_RIGHT_STICK))
	return maxf(keyboard(code),pad)

func mouse_down(button: MouseButton) -> bool:
	var held := Input.is_mouse_button_pressed(button)
	if blocked_mouse.has(button):
		if not held: blocked_mouse.erase(button)
		return false
	return held

func primary_pressed() -> bool:
	return mouse_down(MOUSE_BUTTON_LEFT) or trigger(JOY_AXIS_TRIGGER_RIGHT)>0.05

func secondary_pressed() -> bool:
	return mouse_down(MOUSE_BUTTON_RIGHT) or trigger(JOY_AXIS_TRIGGER_LEFT)>0.05

func any_input() -> bool:
	return move_axis()!=Vector2.ZERO or look_axis()!=Vector2.ZERO or trigger(JOY_AXIS_TRIGGER_LEFT)>0 or trigger(JOY_AXIS_TRIGGER_RIGHT)>0 or buttons.values().has(true)

func consume(event: InputEvent) -> void:
	if event is InputEventKey: blocked_keys[event.physical_keycode] = true
	elif event is InputEventMouseButton: blocked_mouse[event.button_index] = true
	elif event is InputEventJoypadButton: blocked_buttons[event.button_index] = true

func gate_held() -> void:
	for axis: int in axes:
		if absf(float(axes[axis]))>DEADZONE: blocked_axes[axis] = true
	for button: int in buttons:
		if buttons[button]: blocked_buttons[button] = true
	for code: Key in GAME_KEYS:
		if Input.is_physical_key_pressed(code): blocked_keys[code] = true
	for button: MouseButton in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		if Input.is_mouse_button_pressed(button): blocked_mouse[button] = true
	reset_menu()

func raw_menu_direction() -> Vector2i:
	var x := axis_value(JOY_AXIS_LEFT_X,true)
	var y := axis_value(JOY_AXIS_LEFT_Y,true)
	if button_down(JOY_BUTTON_DPAD_LEFT,true): x = -1
	if button_down(JOY_BUTTON_DPAD_RIGHT,true): x = 1
	if button_down(JOY_BUTTON_DPAD_UP,true): y = -1
	if button_down(JOY_BUTTON_DPAD_DOWN,true): y = 1
	if maxf(absf(x),absf(y))<MENU_DEADZONE: return Vector2i.ZERO
	return Vector2i(signi(int(signf(x))),0) if absf(x)>absf(y) else Vector2i(0,signi(int(signf(y))))

func reset_menu() -> void:
	menu_last = Vector2i.ZERO
	menu_delay = 0
	menu_wait_neutral = raw_menu_direction()!=Vector2i.ZERO

func menu_step(dt: float) -> Vector2i:
	var direction := raw_menu_direction()
	if menu_wait_neutral:
		if direction==Vector2i.ZERO: menu_wait_neutral = false
		return Vector2i.ZERO
	if direction==Vector2i.ZERO:
		menu_last = Vector2i.ZERO
		menu_delay = 0
		return Vector2i.ZERO
	if direction!=menu_last:
		menu_last = direction
		menu_delay = 0.34
		return direction
	menu_delay -= dt
	if menu_delay<=0:
		menu_delay = 0.13
		return direction
	return Vector2i.ZERO

static func button_key(button: int, menu := false) -> Key:
	match button:
		JOY_BUTTON_A: return KEY_ENTER if menu else KEY_SPACE
		JOY_BUTTON_X: return KEY_E
		JOY_BUTTON_B: return KEY_ESCAPE
		JOY_BUTTON_Y, JOY_BUTTON_BACK: return KEY_M
	return KEY_NONE

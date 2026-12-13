extends Control
const Actor = preload("res://scripts/cast.gd")
const INK := Color("201d32")
const PAPER := Color("fff3d1")
const CYAN := Color("71f8ed")
const SUN := Color("ffdc65")
const HOT := Color("ff745d")
const MUTED := Color("b5bacd")
var game: Node
var font := ThemeDB.fallback_font
var bold := FontVariation.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	bold.base_font = font
	bold.variation_embolden = 0.7

func card(rect: Rect2, color: Color, r := 16, border := 4) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = INK
	style.set_border_width_all(border)
	style.set_corner_radius_all(r)
	draw_style_box(style,rect)

func label(pos: Vector2, title: String, px := 25, color := PAPER, strong := false, width := -1.0) -> void:
	draw_string(bold if strong else font,pos,title,HORIZONTAL_ALIGNMENT_LEFT,width,px,color)

func center(pos: Vector2, title: String, px := 25, color := PAPER) -> void:
	var w := bold.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	label(pos-Vector2(w*0.5,0),title,px,color,true)

func wrapped_lines(value: String, width: float, px := 26) -> PackedStringArray:
	var result := PackedStringArray()
	for paragraph in value.split("\n"):
		var line := ""
		for word in paragraph.split(" ",false):
			var candidate := word if line=="" else line+" "+word
			if line!="" and font.get_string_size(candidate,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
				result.append(line)
				line = word
			else: line = candidate
		result.append(line)
	return result

func paragraph(pos: Vector2, value: String, width: float, px := 26, color := PAPER, spacing := 35.0) -> void:
	var lines := wrapped_lines(value,width,px)
	for i in lines.size(): label(pos+Vector2(0,i*spacing),lines[i],px,color)

func target(p: Vector3, color: Color, name_tag: String) -> void:
	var camera: Camera3D = game.camera
	var screen := camera.unproject_position(p)
	if camera.is_position_behind(p):
		screen = Vector2(48 if screen.x>size.x*0.5 else size.x-48,size.y*0.5)
	screen = screen.clamp(Vector2(60,295 if game.mission.active else 180),size-Vector2(60,172))
	var pts := PackedVector2Array([screen+Vector2(0,11),screen+Vector2(-10,-6),screen+Vector2(10,-6),screen+Vector2(0,11)])
	draw_colored_polygon(pts,color)
	draw_polyline(pts,INK,3,true)
	if name_tag!="":
		var width := minf(size.x-40,bold.get_string_size(name_tag,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+26)
		var x := clampf(screen.x,width/2+12,size.x-width/2-12)
		card(Rect2(x-width/2,screen.y-48,width,35),INK)
		center(Vector2(x,screen.y-24),name_tag,20,color)

func settings_panel_rect() -> Rect2:
	var height: float = 178+game.settings_items().size()*70
	return Rect2(size*0.5-Vector2(430,height/2),Vector2(860,height))

func settings_rect(index: int) -> Rect2:
	var panel := settings_panel_rect()
	return Rect2(panel.position+Vector2(34,105+index*70),Vector2(792,60))

func destination_rect(index: int, exploration := true) -> Rect2:
	var count := 9 if exploration else 5
	var height := 198+count*64
	var origin := size*0.5-Vector2(430,height/2)
	return Rect2(origin+Vector2(32,120+index*64),Vector2(796,55))

func choice_rect(index: int) -> Rect2:
	return Rect2(size*0.5+Vector2(-625,8+index*86),Vector2(1250,72))

func menu_action_at(point: Vector2) -> String:
	if game.story.has_dialogue() and game.panel in ["choice","ending"]: return ""
	match game.panel:
		"pause":
			var items: Array[Dictionary] = game.settings_items()
			for i in items.size():
				if settings_rect(i).has_point(point): return "setting:"+items[i].id
		"explore","map":
			var exploration: bool = game.panel=="explore"
			for i in (9 if exploration else 5):
				if destination_rect(i,exploration).has_point(point): return game.panel+":"+str(i)
		"choice":
			for i in 2:
				if choice_rect(i).has_point(point): return "choice:"+str(i)
		"ending":
			if choice_rect(1).has_point(point): return "home"
		"designer":
			if Rect2(70,865,596,58).has_point(point): return "designer"
	return ""

func controller_hint() -> String:
	if game.mode=="flight":
		if game.mission.flight_active():
			return "LS  Thrust / turn     RS  Look     A / LB  Up / down     RB  Boost     Y  Destinations     Start  Pause"
		return "LS  Fly     RS  Look     A / LB  Up / down     RB  Boost     RT  Fire     LT  Shield     R3  Salvage     X  Use     Y  Places     Start  Pause"
	if game.playground.active:
		match game.playground.activity:
			"van": return "LS  Drive     RT / LT  Accelerate / reverse     A  Broadcast     B  Exit     Y  Destinations     Start  Pause"
			"truck","pickup","cruise": return "LS  Drive     RT / LT  Accelerate / reverse     RS  Look     B  Exit     Y  Destinations     Start  Pause"
			"rings": return "LS / RS  Aim     LT  Focus     A  Throw     B  Leave     Y  Destinations     Start  Pause"
			"silence": return "Release all controls to listen     B  Leave     Start  Pause"
			"seat": return "B  Stand up     Y  Destinations     Start  Pause"
	if game.mode=="home" and game.focus!="":
		return "X  "+game.action_name()+"     A  Jump     Y  Destinations     Start  Pause"
	return "LS  Move     RS  Look     A  Jump     RB  Run     X  Interact     Y  Destinations     Start  Pause"

func _draw() -> void:
	if not game or not game.ship: return
	var mid := size*0.5
	var dialogue: bool = game.story.has_dialogue() and game.panel in ["","choice","ending"]
	var pad: bool = game.controls.using_controller
	if game.playground.active and game.panel=="" and not dialogue:
		game.playground.overlay(self)
		if game.playground.drawing:
			if pad:
				draw_circle(game.controller_cursor,9,INK)
				draw_arc(game.controller_cursor,12,0,TAU,32,CYAN,3,true)
			return
	# A compact location card keeps the world visible and the current place legible.
	card(Rect2(32,30,510,100),INK,22)
	label(Vector2(55,60),"RIFT & SPROCKET",17,MUTED,true)
	label(Vector2(55,103),game.title,29,SUN,true,464)
	if game.mode in ["flight","transit"]:
		card(Rect2(size.x-375,30,343,100),INK,22)
		for i in 2:
			var pct: float = [game.ship.hull,game.ship.energy][i]
			label(Vector2(size.x-352,66+i*40),["HULL","CELL"][i],17,PAPER,true)
			draw_rect(Rect2(size.x-285,50+i*40,226,14),Color("554969"))
			draw_rect(Rect2(size.x-285,50+i*40,2.26*pct,14),[HOT,CYAN][i])
	if game.panel=="":
		if game.mission.active: game.mission.overlay(self)
		elif game.mode=="home":
			card(Rect2(size.x-546,30,514,142),INK,22)
			label(Vector2(size.x-520,62),"FIRST ADVENTURE",17,CYAN,true)
			label(Vector2(size.x-520,102),"The Great Sprocket Caper",26,SUN,true)
			label(Vector2(size.x-520,140),"Visit the gold console at Otto's garage",20,PAPER)
			if not dialogue:
				target(game.Mission.CONSOLE+Vector3.UP*2.0,SUN,"Replay the caper" if game.mission.completed else ("Resume the caper" if game.mission.suspended else "Start the caper"))
		if game.battle and not dialogue:
			for drone in game.battle.targets: target(drone.position+Vector3.UP*3.8,HOT,"")
		if game.mode=="flight" and not game.mission.flight_active() and not dialogue:
			var p: Vector3 = game.planet.anchor.position
			target(p+Vector3.UP*4,CYAN,"Anchor  %d m"%p.distance_to(game.ship.position))
		if game.campaign_active and not game.mission.active:
			if game.mode=="home" and game.story.stage!="finished" and not dialogue:
				target(game.campaign_goal()+Vector3.UP*2.5,CYAN,game.story.objective())
			card(Rect2(32,144,510,53),INK)
			label(Vector2(54,179),"Stability %d    Suspicion %d    Scrap %d"%[game.story.stability,game.story.suspicion,game.salvage],21,CYAN,true)
	if game.notice_time>0 and game.panel=="" and not dialogue:
		var lines := wrapped_lines(game.notice,minf(1400,size.x-180),24)
		var height := 30+lines.size()*31
		card(Rect2(mid.x-730,size.y-118-height,1460,height),PAPER,19)
		for i in lines.size(): center(Vector2(mid.x,size.y-118-height+37+i*31),lines[i],24,INK)
	if game.panel=="" and not dialogue:
		var hint: String = controller_hint() if pad else game.help_text
		if hint!="":
			var width := minf(size.x-64,bold.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+48)
			card(Rect2(mid.x-width/2,size.y-88,width,54),INK,20)
			center(Vector2(mid.x,size.y-53),hint,21)
	if game.profile:
		card(Rect2(32,size.y-150,440,44),INK)
		label(Vector2(50,size.y-120),"%d FPS   ·   %d draws   ·   %d tris"%[Engine.get_frames_per_second(),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)],19,CYAN,true)
	if game.panel!="" and not dialogue:
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.06,0.04,0.14,0.58))
		match game.panel:
			"pause": draw_settings(pad)
			"explore","map": draw_destinations(pad)
			"choice","ending": draw_choice(pad)
			"designer": draw_designer(pad)
	if dialogue: portrait(game.story.speaker,game.story.caption)

func draw_settings(pad: bool) -> void:
	var panel := settings_panel_rect()
	card(panel,PAPER,28)
	label(panel.position+Vector2(36,62),"PAUSED",38,INK,true)
	label(panel.position+Vector2(255,60),"Make yourself comfortable.",22,INK)
	var items: Array[Dictionary] = game.settings_items()
	for i in items.size():
		var rect := settings_rect(i)
		var chosen: bool = game.settings_selected==i
		var hover := not pad and rect.has_point(get_local_mouse_position())
		card(rect,SUN if chosen else (Color("e8dfc7") if hover else Color("f8ecd0")),12,2)
		label(rect.position+Vector2(20,39),items[i].title,25,INK,true)
		var value: String = items[i].value
		var width := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
		label(rect.position+Vector2(rect.size.x-width-24,38),value,21,INK)
	center(Vector2(size.x/2,panel.end.y-25),"D-pad / LS  Select     A  Activate     B / Start  Resume" if pad else "Click a setting   ·   ↑ ↓ Select   ·   Enter Activate   ·   Esc Resume   ·   Alt+Enter Fullscreen",19,INK)

func draw_destinations(pad: bool) -> void:
	var exploration: bool = game.panel=="explore"
	var count := 9 if exploration else 5
	var height := 198+count*64
	var origin := size*0.5-Vector2(430,height/2)
	card(Rect2(origin,Vector2(860,height)),INK,28)
	label(origin+Vector2(34,57),"FREE EXPLORATION" if exploration else "BENNY'S RIFT CHART",37,CYAN,true)
	label(origin+Vector2(35,93),"Every destination is open. Your adventure can wait." if exploration else "Choose the next rift anchor in Benny's adventure.",22,PAPER)
	for i in count:
		var rect := destination_rect(i,exploration)
		var chosen: bool = (game.explore_selected if exploration else game.selected)==i
		if chosen: card(rect,SUN,12,2)
		elif not pad and rect.has_point(get_local_mouse_position()): card(rect,Color("42405b"),12,0)
		label(rect.position+Vector2(22,37),"%02d"%i,21,INK if chosen else MUTED,true)
		label(rect.position+Vector2(82,37),game.Playground.NAMES[i] if exploration else game.Worlds.NAMES[i],27,INK if chosen else PAPER,true)
	center(Vector2(size.x/2,origin.y+height-23),"D-pad / LS  Choose     A  Visit     B / Y  Back" if pad else "Click a destination   ·   ↑ ↓ Choose   ·   Enter Visit   ·   Esc / M Back",21)

func draw_choice(pad: bool) -> void:
	var mid := size*0.5
	card(Rect2(mid-Vector2(680,247),Vector2(1360,494)),INK,28)
	if game.panel=="choice":
		var branch: Dictionary = game.story.data.choices[game.story.choices.size()]
		center(mid-Vector2(0,160),branch.title,40,SUN)
		center(mid-Vector2(0,96),branch.prompt,28)
		for i in 2:
			var rect := choice_rect(i)
			var chosen: bool = game.choice_selected==i
			card(rect,SUN if chosen else Color("414059"),12,0)
			label(rect.position+Vector2(22,45),str(i+1)+"   "+branch.options[i].line,25,INK if chosen else PAPER,true)
		center(mid+Vector2(0,216),"D-pad  Choose     A  Confirm     Start  Pause" if pad else "Click a choice   ·   ↑ ↓ Choose   ·   Enter Confirm   ·   1 / 2 Quick select",21,MUTED)
	else:
		var result: Array = game.story.ENDINGS[game.story.ending]
		center(mid-Vector2(0,140),result[0],42,SUN)
		paragraph(mid-Vector2(595,50),result[1],1190,26)
		card(choice_rect(1),SUN,12,0)
		center(mid+Vector2(0,140),"A   Return to Oakhaven" if pad else "Enter / Click   Return to Oakhaven",27,INK)

func draw_designer(pad: bool) -> void:
	card(Rect2(46,176,644,762),PAPER,28)
	label(Vector2(86,249),"SHIPYARD",39,INK,true)
	for i in game.Parts.SLOTS.size():
		var y: int = 314+i*55
		if game.slot==i: card(Rect2(70,y-36,596,50),SUN,12,3)
		label(Vector2(90,y),game.Parts.SLOTS[i],25,INK,true)
		label(Vector2(384,y),"‹  "+game.Parts.OPTIONS[i][game.parts.items[i]]+"  ›",25,INK)
	paragraph(Vector2(90,815),game.Parts.HINTS[game.slot],550,22)
	card(Rect2(70,865,596,58),SUN,12,2)
	center(Vector2(368,904),"D-pad  Select / Fit     A  Done" if pad else "↑ ↓ Slot     ← → Fit     Enter / Click Done",22,INK)

func portrait(person: String, line: String) -> void:
	var width := minf(1500,size.x-88)
	var lines := wrapped_lines(line,width-284,28)
	var height := maxf(230,112+lines.size()*38)
	var rect := Rect2(Vector2((size.x-width)/2,size.y-height-32),Vector2(width,height))
	card(rect,INK,27)
	card(Rect2(rect.position+Vector2(14,14),Vector2(200,height-28)),Color("494762"),17,0)
	var frame := 1 if sin(game.clock*22)>0 else 3
	if fmod(game.clock,4.9)>4.77: frame = 2
	var emotion := "neutral"
	if game.mission.active and game.mission.stage in ["sprocket_found","flight_done","finale"]: emotion = "happy"
	elif person=="Benny" and is_instance_valid(game.benny): emotion = game.benny.mood
	draw_texture_rect(Actor.portrait(person,emotion,frame,game.look),Rect2(rect.position+Vector2(14,height-216),Vector2(200,200)),false)
	label(rect.position+Vector2(242,48),person.to_upper(),25,CYAN,true)
	for i in lines.size(): label(rect.position+Vector2(242,94+i*38),lines[i],28,PAPER)
	var prompt := "A   CONTINUE" if game.controls.using_controller else "CLICK / ENTER / SPACE   CONTINUE"
	var prompt_width := bold.get_string_size(prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
	label(rect.position+Vector2(rect.size.x-prompt_width-30,rect.size.y-22),prompt,18,SUN,true)

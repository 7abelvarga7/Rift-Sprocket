extends Control
const INK := Color("201d32")
const PAPER := Color("fff3d1")
const CYAN := Color("71f8ed")
const SUN := Color("ffdc65")
const HOT := Color("ff745d")
var game: Node
var font := ThemeDB.fallback_font
var bold := FontVariation.new()
var last_device := ""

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

func target(p: Vector3, color: Color, name_tag: String) -> void:
	var camera: Camera3D = game.camera
	var screen := camera.unproject_position(p)
	if camera.is_position_behind(p):
		screen = Vector2(48 if screen.x>size.x*0.5 else size.x-48,size.y*0.5)
	screen = screen.clamp(Vector2(60,180),size-Vector2(60,172))
	var pts := PackedVector2Array([screen+Vector2(0,11),screen+Vector2(-10,-6),screen+Vector2(10,-6),screen+Vector2(0,11)])
	draw_colored_polygon(pts,color)
	draw_polyline(pts,INK,3,true)
	if name_tag!="":
		var width := bold.get_string_size(name_tag,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+26
		var x := clampf(screen.x,width/2+12,size.x-width/2-12)
		card(Rect2(x-width/2,screen.y-48,width,35),INK)
		center(Vector2(x,screen.y-24),name_tag,20,color)

func _draw() -> void:
	if not game or not game.ship:
		return
	var mid := size*0.5
	var s = game.ship
	card(Rect2(34,32,405,112),INK,22)
	label(Vector2(56,70),game.title,26,SUN,true)
	for i in 2:
		label(Vector2(56,100+i*26),["HULL","CELL"][i],17,PAPER,true)
		var pct: float = [s.hull,s.energy][i]
		draw_rect(Rect2(121,86+i*26,286,14),Color("554969"))
		draw_rect(Rect2(121,86+i*26,2.86*pct,14),[HOT,CYAN][i])
	if game.mode=="intro":
		card(Rect2(size.x-320,32,286,76),SUN,21)
		center(Vector2(size.x-177,81),"HOLD OUT    %02d" % ceili(game.timer),29,INK)
	if game.battle:
		for drone in game.battle.targets:
			target(drone.position+Vector3.UP*3.8,HOT,"")
	if game.notice_time>0:
		var w := bold.get_string_size(game.notice,HORIZONTAL_ALIGNMENT_LEFT,-1,28).x+76
		card(Rect2(mid.x-w/2,40,w,62),PAPER,26)
		center(Vector2(mid.x,81),game.notice,28,INK)
	if game.help_text!="":
		var w := bold.get_string_size(game.help_text,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+60
		card(Rect2(mid.x-w/2,size.y-86,w,54),INK,22)
		center(Vector2(mid.x,size.y-50),game.help_text,22)
	if game.profile:
		card(Rect2(34,157,405,48),INK)
		label(Vector2(54,190),"%d FPS     %d draws     %d tris" % [Engine.get_frames_per_second(),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)],20,CYAN,true)
	if game.panel=="pause":
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.06,0.04,0.14,0.46))
		card(Rect2(mid-Vector2(350,183),Vector2(700,366)),PAPER,26)
		center(mid+Vector2(0,-100),"RIFT & SPROCKET",47,INK)
		center(mid+Vector2(0,-26),"V    VSync    ‹  "+["On","Adaptive","Off"][game.sync_index]+"  ›",29,INK)
		center(mid+Vector2(0,30),"F3    Performance overlay",25,INK)
		center(mid+Vector2(0,112),"Esc   Resume        Q   Quit",25,INK)
	if game.panel=="designer":
		card(Rect2(46,176,644,762),PAPER,28)
		label(Vector2(86,249),"SHIPYARD   /   01",39,INK,true)
		for i in game.Parts.SLOTS.size():
			var y: int = 314+i*55
			if game.slot==i:
				card(Rect2(70,y-36,596,50),SUN,12,3)
			label(Vector2(90,y),game.Parts.SLOTS[i],25,INK,true)
			label(Vector2(384,y),"‹  "+game.Parts.OPTIONS[i][game.parts.items[i]]+"  ›",25,INK)
		label(Vector2(90,815),game.Parts.HINTS[game.slot],22,INK)
		label(Vector2(90,856),"Cruise   %d m/s     Turn   %.2f rad/s" % [s.top_speed,s.turn_rate],24,INK,true)
		label(Vector2(90,899),"↑ ↓   Slot       ← →   Fit       Enter   Done",22,INK)

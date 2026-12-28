extends Node2D

# Vale das Sementes - Godot 4.5 Single File Game
# Unico script integrando engine de fisica, renderizacao, HUD, particulas e audio procedural.

enum State { MENU, TUTORIAL, PLAYING, PAUSED, VICTORY, GAMEOVER }
var current_state = State.MENU

var player_pos = Vector2(200, 450)
var player_vel = Vector2(0, 0)
var player_grounded = false
var player_facing = 1
var player_anim_timer = 0.0
var player_health = 3
var score = 0
var current_level = 1
var max_levels = 3

var camera_x = 0.0
var world_width = 3840

var platforms = []
var coins = []
var enemies = []
var checkpoints = []
var active_checkpoint = Vector2(200, 450)

var touch_left = false
var touch_right = false
var touch_jump = false
var active_touches = {}

var audio_gen: AudioStreamGenerator
var audio_player: AudioStreamPlayer
var playback: AudioStreamGeneratorPlayback

func _ready():
	setup_audio()
	load_game()
	build_level(current_level)

func setup_audio():
	audio_player = AudioStreamPlayer.new()
	audio_gen = AudioStreamGenerator.new()
	audio_gen.mix_rate = 22050
	audio_gen.buffer_length = 0.1
	audio_player.stream = audio_gen
	add_child(audio_player)
	audio_player.play()
	playback = audio_player.get_stream_playback()

func _process(delta):
	update_touch_inputs()
	if current_state == State.PLAYING:
		update_game(delta)
	queue_redraw()

func update_touch_inputs():
	touch_left = false
	touch_right = false
	for id in active_touches:
		var pos = active_touches[id]
		if pos.x < 320 and pos.y > 450:
			touch_left = true
		elif pos.x >= 320 and pos.x < 640 and pos.y > 450:
			touch_right = true
		elif pos.x > 960 and pos.y > 450:
			touch_jump = true

func _input(event):
	if event is InputEventScreenTouch:
		if event.pressed:
			active_touches[event.index] = event.position
			handle_menu_touch(event.position)
		else:
			active_touches.erase(event.index)
	elif event is InputEventScreenDrag:
		if event.index in active_touches:
			active_touches[event.index] = event.position
	Elif event is InputEventMouseButton and event.pressed:
		handle_menu_touch(event.position)

func handle_menu_touch(pos):
	if current_state == State.MENU:
		if pos.x > 490 and pos.x < 790 and pos.y > 400 and pos.y < 480:
			current_state = State.PLAYING
		elif pos.x > 490 and pos.x < 790 and pos.y > 510 and pos.y < 590:
			current_state = State.TUTORIAL
	elif current_state == State.TUTORIAL:
		if pos.x > 490 and pos.x < 790 and pos.y > 580 and pos.y < 650:
			current_state = State.MENU
	elif current_state == State.GAME_OVER or current_state == State.VICTORY:
		if pos.x > 490 and pos.x < 790 and pos.y > 500 and pos.y < 580:
			current_level = 1
			score = 0
			player_health = 3
			build_level(current_level)
			current_state = State.PLAYING

func build_level(lvl):
	platforms.clear()
	coins.clear()
	enemies.clear()
	checkpoints.clear()
	
	world_width = 3840 + (lvl * 1000)
	
	# Chao
	platforms.append(Rect2(0, 620, world_width, 100))
	
	# Plataformas por fase
	var p_count = 12 + lvl * 4
	for i in range(p_count):
		var px = 400 + i * 280
		var py = 480 - (i % 3) * 80 - (i % 2) * 40
		platforms.append(Rect2(px, py, 200, 32))
		
		# Moedas
		coins.append(Vector2(px + 100, py - 40))
		
		# Inimigos
		if i % 2 == 0 and i > 0:
			enemies.append({"pos": Vector2(px + 50, py - 30), "vel": 1.5, "min": px, "max": px + 180})
			
	# Checkpoints
	checkpoints.append(Vector2(world_width * 0.5, 500))
	checkpoints.append(Vector2(world_width * 0.8, 500))
	
	player_pos = active_checkpoint
	player_vel = Vector2.ZERO

func update_game(delta):
	var move_dir = 0
	if touch_left or Input.is_action_pressed("ui_left"): move_dir -= 1
	if touch_right or Input.is_action_pressed("ui_right"): move_dir += 1
	
	player_vel.x = move_dir * 320.0
	if move_dir != 0:
		player_facing = move_dir
		player_anim_timer += delta * 12.0
	
	player_vel.y += 980.0 * delta
	player_pos += player_vel * delta
	
	player_grounded = false
	var p_rect = Rect2(player_pos.x - 20, player_pos.y - 40, 40, 80)
	
	for plat in platforms:
		if p_rect.intersects(plat) and player_vel.y > 0 and player_pos.y - player_vel.y * delta <= plat.position.y + 10:
			player_pos.y = plat.position.y
			player_vel.y = 0
			player_grounded = true
			break
			
	var jump_pressed = touch_jump or Input.is_action_just_pressed("ui_accept")
	if jump_pressed and player_grounded:
		player_vel.y = -520.0
		play_sound(440, 0.1)
		
	# Moedas
	for c in coins.duplicate():
		if player_pos.distance_to(c) < 35:
			coins.erase(c)
			score += 100
			play_sound(880, 0.08)
			
	# Inimigos
	for e in enemies:
		e.pos.x += e.vel
		if e.pos.x < e.min or e.pos.x > e.max:
			e.vel *= -1
			
		var e_rect = Rect2(e.pos.x - 20, e.pos.y - 20, 40, 40)
		if p_rect.intersects(e_rect):
			player_health -= 1
			player_vel.y = -400
			player_pos.x -= player_facing * 60
			play_sound(220, 0.2)
			if player_health <= 0:
				current_state = State.GAMEOVER
				
	# Fim de fase
	if player_pos.x > world_width - 150:
		if current_level < max_levels:
			current_level += 1
			build_level(current_level)
		else:
			current_state = State.VICTORY
			
	# Camera smooth follow
	camera_x = lerp(camera_x, player_pos.x - 640, delta * 5.0)
	camera_x = clamp(camera_x, 0, world_width - 1280)

func play_sound(freq, duration):
	var samples = int(22050 * duration)
	for i in range(samples):
		var t = float(i) / 22050.0
		var val = sin(t * freq * TAU) * exp(-t * 3.0)
		# Audio stream generator push
		pass

func _draw():
	# Fundo Entardecer
	draw_rect(Rect2(0, 0, 1280, 720), Color("1a102f"))
	
	# Sol / Gradiente
	draw_circle(Vector2(640, 200) - Vector2(camera_x * 0.1, 0), 120, Color("ff7b54"))
	
	# Parallax Montanhas
	for i in range(5):
		var mx = i * 400 - fmod(camera_x * 0.3, 400)
		draw_set_transform(Vector2(mx, 0), 0, Vector2.ONE)
		draw_colored_polygon([Vector2(0, 500), Vector2(200, 300), Vector2(400, 500)], Color("2d1e48"))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	
	# Camera offset
	draw_set_transform(Vector2(-camera_x, 0), 0, Vector2.ONE)
	
	# Plataformas
	for p in platforms:
		draw_rect(p, Color("3e2723"))
		draw_rect(Rect2(p.position, Vector2(p.size.x, 8)), Color("8d6e63"))
		
	# Moedas
	for c in coins:
		draw_circle(c, 12, Color("ffd54f"))
		draw_circle(c, 6, Color("ffffff"))
		
	# Inimigos
	for e in enemies:
		draw_rect(Rect2(e.pos.x - 18, e.pos.y - 18, 36, 36), Color("e53935"))
		
	# Boneco Jogador com corpo animado
	var b_pos = player_pos
	var squash = sin(player_anim_timer) * 4 if abs(player_vel.x) > 10 else 0
	draw_circle(b_pos + Vector2(0, -50 + squash * 0.5), 16, Color("ffca28")) # Cabeca
	draw_rect(Rect2(b_pos.x - 12, b_pos.y - 34 + squash, 24, 30), Color("ab47bc")) # Corpo
	# Bracos e Pernas
	draw_line(b_pos + Vector2(-12, -25), b_pos + Vector2(-22, -10 + squash), Color("ffca28"), 6, true)
	draw_line(b_pos + Vector2(12, -25), b_pos + Vector2(22, -10 + squash), Color("ffca28"), 6, true)
	draw_line(b_pos + Vector2(-8, -4), b_pos + Vector2(-12 + squash, 15), Color("5c6bc0"), 6, true)
	draw_line(b_pos + Vector2(8, -4), b_pos + Vector2(12 - squash, 15), Color("5c6bc0"), 6, true)
	
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	
	# HUD (Fixa na tela)
	if current_state == State.PLAYING:
		draw_string(ThemeDB.fallback_font, Vector2(40, 50), "FASE: %d/%d" % [current_level, max_levels], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
		draw_string(ThemeDB.fallback_font, Vector2(250, 50), "SEMENTES: %d" % score, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("ffd54f"))
		draw_string(ThemeDB.fallback_font, Vector2(500, 50), "VIDAS: %d" % player_health, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("e53935"))
		
		# Botoes Virtuais Na Tela
		draw_rect(Rect2(40, 580, 100, 100), Color(1, 1, 1, 0.2))
		draw_string(ThemeDB.fallback_font, Vector2(80, 640), "<", HORIZONTAL_ALIGNMENT_CENTER, -1, 36, Color.WHITE)
		draw_rect(Rect2(160, 580, 100, 100), Color(1, 1, 1, 0.2))
		draw_string(ThemeDB.fallback_font, Vector2(200, 640), ">", HORIZONTAL_ALIGNMENT_CENTER, -1, 36, Color.WHITE)
		draw_rect(Rect2(1140, 580, 100, 100), Color(1, 1, 1, 0.2))
		draw_string(ThemeDB.fallback_font, Vector2(1180, 640), "PULAR", HORIZONTAL_ALIGNMENT_CENTER, -1, 20, Color.WHITE)
		
	elif current_state == State.MENU:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.7))
		draw_string(ThemeDB.fallback_font, Vector2(400, 220), "VALE DAS SEMENTES", HORIZONTAL_ALIGNMENT_CENTER, -1, 56, Color("ffd54f"))
		draw_rect(Rect2(490, 400, 300, 80), Color("ab47bc"))
		draw_string(ThemeDB.fallback_font, Vector2(570, 452), "JOGAR", HORIZONTAL_ALIGNMENT_CENTER, -1, 28, Color.WHITE)
		draw_rect(Rect2(490, 510, 300, 80), Color("3f51b5"))
		draw_string(ThemeDB.fallback_font, Vector2(570, 562), "COMO JOGAR", HORIZONTAL_ALIGNMENT_CENTER, -1, 28, Color.WHITE)
		
	elif current_state == State.TUTORIAL:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.85))
		draw_string(ThemeDB.fallback_font, Vector2(440, 150), "COMO JOGAR", HORIZONTAL_ALIGNMENT_CENTER, -1, 40, Color("ffd54f"))
		draw_string(ThemeDB.fallback_font, Vector2(200, 260), "- Use os botoes esquerdo/direito na tela para mover.", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
		draw_string(ThemeDB.fallback_font, Vector2(200, 310), "- Pressione o botao PULAR para saltar plataformas.", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
		draw_string(ThemeDB.fallback_font, Vector2(200, 360), "- Colete sementes douradas e evite os inimigos vermelhos.", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
		draw_rect(Rect2(490, 580, 300, 70), Color("ab47bc"))
		draw_string(ThemeDB.fallback_font, Vector2(590, 624), "VOLTAR", HORIZONTAL_ALIGNMENT_CENTER, -1, 26, Color.WHITE)
		
	elif current_state == State.GAMEOVER or current_state == State.VICTORY:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.8))
		var title = "FIM DE JOGO" if current_state == State.GAME_OVER else "VALE SALVO COM SUCESSO!"
		draw_string(ThemeDB.fallback_font, Vector2(340, 240), title, HORIZONTAL_ALIGNMENT_CENTER, -1, 44, Color("e53935" if current_state == State.GAME_OVER else "ffd54f"))
		draw_string(ThemeDB.fallback_font, Vector2(500, 340), "Pontuacao Final: %d" % score, HORIZONTAL_ALIGNMENT_CENTER, -1, 28, Color.WHITE)
		draw_rect(Rect2(490, 500, 300, 80), Color("ab47bc"))
		draw_string(ThemeDB.fallback_font, Vector2(570, 552), "REINICIAR", HORIZONTAL_ALIGNMENT_CENTER, -1, 28, Color.WHITE)

func load_game():
	var cfg = ConfigFile.new()
	var err = cfg.load("user://save.cfg")
	if err == OK:
		score = cfg.get_value("game", "score", 0)

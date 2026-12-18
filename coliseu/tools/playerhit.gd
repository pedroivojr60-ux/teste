extends Node
## O jogador golpeia um bot parado a várias distâncias: conta acertos
## pela lâmina real (modelo de 3ª pessoa escondido do jogador).
var main: Node

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	main.start_game(0)
	await get_tree().create_timer(5.0).timeout
	var p: Player = Game.player
	p.input_enabled = false
	p.max_health = 1e9
	p.health = 1e9
	var bot: Bot = main.bots[0]
	bot.set_physics_process(false)
	bot.max_health = 1e9
	bot.health = 1e9
	for wi in Weapons.count():
		p.set_weapon(wi)
		var line := "%-15s" % Weapons.get_weapon(wi)["id"]
		for atk in [0, 1, 2]:
			var hits := 0
			for dist in [1.0, 1.4, float(p.weapon["reach"]) - 0.1]:
				bot.global_position = p.global_position + p.global_transform.basis * Vector3(0, 0, -dist)
				bot.look_at(p.global_position, Vector3.UP, true)
				p.stamina = p.max_stamina
				await get_tree().create_timer(0.3).timeout
				p.try_attack(atk)
				var got := false
				while p.state != Fighter.State.IDLE:
					await get_tree().physics_frame
					got = got or p.did_hit
				if got:
					hits += 1
			line += "  %s:%d/3" % [["corte", "cima", "estoc"][atk], hits]
		print(line)
	get_tree().quit()

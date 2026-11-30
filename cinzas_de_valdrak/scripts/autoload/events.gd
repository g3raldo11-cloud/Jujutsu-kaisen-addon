extends Node
## Barramento de eventos global (Events).
## Os sistemas se comunicam por sinais em vez de referências diretas (ver 0.4 do documento).

# --- Combate ---
signal damage_dealt(info: DamageInfo)          # OnDamageDealt
signal damage_taken(info: DamageInfo)          # OnDamageTaken (jogador recebeu)
signal enemy_killed(enemy: Node, info: DamageInfo)  # OnEnemyKilled
signal enemy_alerted(enemy: Node)
signal enemy_telegraph(enemy: Node, attack_id: String, duration: float, unblockable: bool)
signal posture_broken(enemy: Node)
signal parry_success(enemy: Node)
signal player_blocked(info: DamageInfo, heavy: bool)
signal player_died                              # OnPlayerDeath
signal player_respawned
signal combat_state_changed(in_combat: bool)
signal boss_engaged(enemy: Node)
signal boss_disengaged(enemy: Node)

# --- Progressão ---
signal xp_gained(amount: int, source: String)
signal level_up(new_level: int)                 # OnLevelUp
signal ability_unlocked(ability_id: String)
signal ability_used(ability_id: String)
signal stats_changed

# --- Mundo / itens ---
signal item_picked(item_id: String, count: int)
signal coins_changed(total: int)
signal lantern_lit(lantern: Node)
signal lantern_rested(lantern: Node)
signal note_read(note_id: String)
signal alarm_raised(camp_id: String, position: Vector3)
signal noise(position: Vector3, radius: float, source: Node)
signal location_discovered(location_key: String)
signal objective_changed(text_key: String)

# --- Interface ---
signal notify(text: String, color: Color)
signal hint(text_key: String)
signal subtitle(text: String)
signal screen_flash(color: Color, duration: float)
signal open_screen(screen_name: String)

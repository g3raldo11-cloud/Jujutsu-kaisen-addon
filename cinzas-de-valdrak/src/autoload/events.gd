## Barramento de eventos global. Sistemas se comunicam emitindo e ouvindo
## estes sinais, sem referências diretas entre si (regra 0.4 do documento).
extends Node

# --- Progressão ---
signal xp_gained(amount: int, source: String)
signal level_up(new_level: int)
signal attribute_points_changed()
signal skill_points_changed()
signal stats_changed()

# --- Combate ---
signal damage_dealt(info: Dictionary)          # {attacker, target, amount, type, crit, weak, blocked}
signal player_damaged(info: Dictionary)
signal enemy_killed(enemy: Node, killer: Node)
signal enemy_alerted(enemy: Node)
signal player_death()
signal player_respawned()
signal status_applied(target: Node, status_id: String)
signal posture_broken(target: Node)
signal parry_success(target: Node)
signal boss_started(boss: Node)
signal boss_phase(boss: Node, phase: int)
signal boss_defeated(boss_id: String)
signal ability_used(ability_id: String)

# --- Itens e economia ---
signal item_picked(item: Dictionary)
signal item_crafted(item: Dictionary)
signal inventory_changed()
signal equipment_changed()
signal gold_changed(total: int)
signal artifact_obtained(artifact_id: String)
signal artifact_awakened(artifact_id: String)
signal item_upgraded(item: Dictionary)
signal profession_leveled(profession: String, level: int)

# --- Mundo e história ---
signal region_entered(region_id: String)
signal location_discovered(location_id: String)
signal lantern_lit(lantern_id: String)
signal lantern_rested(lantern_id: String)
signal note_read(note_id: String)
signal quest_started(quest_id: String)
signal quest_updated(quest_id: String)
signal quest_completed(quest_id: String)
signal dialogue_started(npc_id: String)
signal dialogue_finished(npc_id: String)
signal time_phase_changed(phase: String)
signal weather_changed(kind: String)
signal resource_gathered(material_id: String, amount: int)
signal secret_found(secret_id: String)
signal ending_reached(ending_id: String)

# --- Interface ---
signal notify(text: String, kind: String)       # kind: info, good, bad, quest, loot
signal subtitle(speaker: String, text: String, seconds: float)
signal open_screen(screen_id: String, data: Dictionary)
signal close_screens()
signal interact_prompt(text: String)
signal settings_changed()

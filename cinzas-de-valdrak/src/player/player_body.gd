## Corpo do jogador visto de fora (2.9). Em primeira pessoa só a arma aparece, mas o corpo inteiro
## existe no mundo de duas formas:
##  - sombra: um modelo completo que não é desenhado, só projeta sombra no chão;
##  - reflexo: uma cópia espelhada abaixo da linha d'água, desenhada só pela câmera de reflexo
##    (camada 3); a água mostra essa imagem, em pixels, onde a superfície aparece na tela.
## Os dois seguem o equipamento, a aparência, o passo e os golpes do jogador.
class_name PlayerBody
extends Node3D

## tipo de arma do jogo -> forma da arma no modelo de corpo
const WEAPON_LOOK := {
	"sword": "sword", "shortsword": "shortsword", "greatsword": "greatsword", "dagger": "dagger",
	"axe": "axe", "waraxe": "waraxe", "mace": "club", "warhammer": "warhammer",
	"shortbow": "bow", "longbow": "bow", "crossbow": "crossbow", "staff": "totem_staff", "wand": "wand",
}
const SHIELD_LOOK := {"shield_small": "round", "shield_medium": "kite", "shield_tower": "tower"}
const REFLECT_RANGE := 4.0       # altura máxima acima da água para haver reflexo (m)

var pl: Player
var shadow_rig: Rig
var refl_rig: Rig
var refl_mat: ShaderMaterial
var _water: MeshInstance3D
var _refl := false


func setup(p: Player) -> void:
	pl = p
	refl_mat = ShaderMaterial.new()
	refl_mat.shader = Shaders.shader("reflect")
	rebuild()


## Monta de novo os dois modelos (troca de equipamento ou de aparência).
func rebuild() -> void:
	for r in [shadow_rig, refl_rig]:
		if r != null and is_instance_valid(r):
			r.queue_free()
	var d := describe()
	shadow_rig = Rig.new()
	shadow_rig.name = "ShadowBody"
	add_child(shadow_rig)
	shadow_rig.setup(d, true)
	for mi in shadow_rig.meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	refl_rig = Rig.new()
	refl_rig.name = "ReflectionBody"
	refl_rig.top_level = true
	add_child(refl_rig)
	refl_rig.setup(d, false)
	for mi in refl_rig.meshes:
		mi.layers = 1 << (PixelView.LAYER_REFLECTION - 1)
		mi.material_override = refl_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	refl_rig.visible = _refl


## Descrição do modelo: aparência escolhida + cores do equipamento + arma e escudo em uso.
func describe() -> Dictionary:
	var gp: Dictionary = Game.state.get("player", {})
	var d := Appearance.desc(gp.get("appearance", {}), str(gp.get("class_id", "warrior")), Appearance.gear_dyes())
	if Game.inv != null:
		var main_it: Dictionary = Game.inv.active_main()
		var off_it: Dictionary = Game.inv.active_off()
		var wt := str(main_it.get("type", ""))
		if WEAPON_LOOK.has(wt):
			d["weapon"] = WEAPON_LOOK[wt]
		var ot := str(off_it.get("type", ""))
		if SHIELD_LOOK.has(ot):
			d["shield"] = SHIELD_LOOK[ot]
	return d


func _process(_delta: float) -> void:
	if pl == null or shadow_rig == null:
		return
	var st := _state()
	var hv := Vector2(pl.velocity.x, pl.velocity.z).length()
	for r in [shadow_rig, refl_rig]:
		r.speed = hv
		r.play(st)
	_update_reflection()


## Pose do corpo a partir do que o jogador está fazendo.
func _state() -> String:
	if pl.dead:
		return "death"
	var c := pl.combat
	if c != null:
		if c.phase == "windup":
			return "windup_heavy" if c.charging_heavy else "windup"
		if c.phase == "active":
			return "strike"
		if c.blocking:
			return "block"
		if c.aiming:
			return "aim"
		if c.charging_spell:
			return "cast"
	var hv := Vector2(pl.velocity.x, pl.velocity.z).length()
	if not pl.is_on_floor() and not pl.swimming:
		return "leap"
	if hv > 4.2:
		return "run"
	if hv > 0.3:
		return "walk"
	return "idle"


func _update_reflection() -> void:
	var view: PixelView = Game.world.get("view") if Game.world != null else null
	var water: MeshInstance3D = Game.world.get("water_mesh") if Game.world != null else null
	var wl := -100.0
	if water != null and is_instance_valid(water):
		wl = water.global_position.y
	var gp := pl.global_position
	var on := view != null and water != null and is_instance_valid(water) and not pl.dead \
		and gp.y - wl < REFLECT_RANGE and gp.y - wl > -1.6 and not pl.underwater()
	if on != _refl or water != _water:
		_refl = on
		_water = water
		refl_rig.visible = on
		if view != null:
			view.set_reflection(on)
		if water != null and is_instance_valid(water):
			var m := water.material_override as ShaderMaterial
			if m != null:
				m.set_shader_parameter("refl_tex", view.refl_vp.get_texture() if view != null else null)
				m.set_shader_parameter("refl_on", 1.0 if on else 0.0)
	if on:
		# espelho no plano da água: mesma posição em x/z, altura refletida e eixo Y invertido
		var basis := Basis(Vector3.UP, pl.global_rotation.y) * Basis.from_scale(Vector3(1, -1, 1))
		refl_rig.global_transform = Transform3D(basis, Vector3(gp.x, 2.0 * wl - gp.y, gp.z))
		refl_mat.set_shader_parameter("clip_y", wl)


func _exit_tree() -> void:
	if _refl and Game.world != null:
		var view: PixelView = Game.world.get("view")
		if view != null and is_instance_valid(view):
			view.set_reflection(false)

class_name SkillManager
extends Node
## Owns the skill pool for a run: offers level-up choices and applies picks.

signal skill_acquired(data: SkillData, level: int)

const SKILL_DIR := "res://data/skills/"

var pool: Array[SkillData] = []
var machine_id: StringName = &"driller"

var _owned: Dictionary = {}  # StringName -> Skill
var _rng := RandomNumberGenerator.new()
var _player: Player
var _terrain: Terrain
var _collapse: Collapse


func setup(player: Player, terrain: Terrain, collapse: Collapse, run_seed: int) -> void:
	_player = player
	_terrain = terrain
	_collapse = collapse
	_rng.seed = run_seed
	_load_pool()


func level_of(id: StringName) -> int:
	return _owned[id].level if _owned.has(id) else 0


func owned_skills() -> Array:
	return _owned.values()


## Up to `count` distinct skills from a pool that can still be taken, weighted by rarity.
func offer(count := 3, from_pool := SkillData.Pool.ARTIFACT, min_rarity := SkillData.Rarity.COMMON) -> Array:
	var candidates := []
	var weights := []
	for skill in pool:
		if skill.pool != from_pool or skill.rarity < min_rarity or skill.is_maxed(level_of(skill.id)):
			continue
		if skill.min_depth > Run.max_depth:
			continue
		if not skill.machines.is_empty() and not skill.machines.has(machine_id):
			continue
		candidates.append(skill)
		weights.append(skill.weight())
	return WeightedRandom.pick_unique(candidates, weights, count, _rng)


func acquire(data: SkillData) -> void:
	var skill: Skill = _owned.get(data.id)
	if skill == null:
		skill = data.effect.new()
		skill.name = String(data.id)
		skill.data = data
		skill.player = _player
		skill.terrain = _terrain
		skill.collapse = _collapse
		add_child(skill)
		_owned[data.id] = skill
	skill.apply_level(skill.level + 1)
	skill_acquired.emit(data, skill.level)
	Events.publish(&"skill_acquired", {"id": data.id, "level": skill.level})


## Removes an owned skill and every stat modifier it added.
func remove(id: StringName) -> void:
	var skill: Skill = _owned.get(id)
	if skill == null:
		return
	_owned.erase(id)
	_player.stats.remove_source(skill.source())
	skill.queue_free()


func _load_pool() -> void:
	pool.clear()
	for file in ResourceLoader.list_directory(SKILL_DIR):
		if file.ends_with(".tres") or file.ends_with(".res"):
			var data := load(SKILL_DIR + file) as SkillData
			if data and data.effect:
				pool.append(data)

# res://tests/battle_smoke_test.gd
# Headless smoke test: unit checks for past bugs, every game system, and full
# auto-played battles through Battle.tscn.
# Run:  godot --headless res://tests/battle_smoke_test.tscn   (exit code 0 = pass)
# The checks live in tests/smoke/ by area, chained: smoke_base -> combat ->
# battle_runs -> economy -> world -> social -> explore -> this runner (each part extends
# the one before, so checks call the shared helpers directly).
extends "res://tests/smoke/explore_checks.gd"

func _ready():
	Engine.time_scale = 25.0
	await get_tree().process_frame
	WorldShare.use_dir("user://smoke_worlds/")   # never touch the player's worlds
	RandomManager.seed = 20261127   # the same dice every run: chance-based checks don't flake
	seed(20261127)
	_unit_checks()
	_phase0_checks()
	_explore_checks()
	GameEvents.enemy_killed.connect(func(_e, _loc, _f, _b): kills_seen += 1)
	await _battle_run("single enemy", 1, false, -1)
	await _battle_run("three enemies", 3, false, -1)
	await _battle_run("boss", 1, true, -1)
	await _battle_run("forced defeat", 3, false, 1)   # 1 HP vs three: a lucky dodge streak could beat two
	await _battle_run("victory vs three", 3, false, -2)
	await _battle_run("victory vs boss", 1, true, -2)
	await _party_battle_run()
	await _encounter_battle_run("saboteur", "mid")
	await _encounter_battle_run("saboteur", "after")
	await _encounter_battle_run("helper", "mid")
	await _clan_battle_run()
	await _bounty_hunter_run()
	await _shadow_job_run()
	await _outlaw_run()
	await _morale_run()
	await _levelup_on_breather_check()
	await _expedition_picker_checks()
	await _uikit_checks()
	print("SMOKE RESULT: %d passed, %d failed" % [passes, failures.size()])
	for f in failures:
		print("  FAILED -> ", f)
	# test characters never stay in the player's character list
	for f in DirAccess.get_files_at("user://saves/"):
		if f.begins_with("ZZ_SmokeTest") and f.ends_with(".json"):
			SaveManager.delete_character(f.get_basename())
	for f in DirAccess.get_files_at("user://smoke_worlds/"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://smoke_worlds/" + f))
	get_tree().quit(1 if failures.size() > 0 else 0)

# ------------------------------------------------------------------ unit checks

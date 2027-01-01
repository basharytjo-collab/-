extends Node3D
class_name SoldierVisual

const CHARACTER_SCENE_PATH := "res://assets/Rifle Idle.fbx"
const ANIM_FILES := {
	"idle": "res://assets/Rifle Idle.fbx",
	"run": "res://assets/Rifle Run.fbx",
	"fire": "res://assets/Firing Rifle.fbx",
	"reload": "res://assets/Reloading.fbx",
	"jump": "res://assets/Rifle Jump In Place.fbx",
}
const LOOPING_ANIMS := ["idle", "run"]

var character_model: Node3D
var skeleton: Skeleton3D
var anim_player: AnimationPlayer

var weapon_mount: Node3D
var held_grenade_root: Node3D
var muzzle_point: Node3D
var muzzle_flash: Node3D
var muzzle_light: OmniLight3D

var _weapon_models: Dictionary = {}
var _weapon_muzzles: Dictionary = {}
var _current_weapon_id: int = WeaponData.WeaponId.ASSAULT_RIFLE
var _held_frag: Node3D
var _held_smoke: Node3D

var _right_hand_bone := -1
var _left_hand_bone := -1
var _has_cached_rh_offset := false
var _cached_rh_offset := Transform3D.IDENTITY

var _loaded_anims: Dictionary = {}
var _current_anim := ""
var _one_shot_anim := ""
var _fire_anim_timer := 0.0
var _jump_anim_active := false
var _reload_anim_active := false
var _reload_speed_scale := 1.0

var _flash_timer := 0.0
var _recoil_kick := 0.0
var _is_aiming := false
var _is_reloading := false
var _reload_progress := 0.0
var _switch_progress := 0.0
var _grenade_charge := 0.0
var _grenade_throw_anim := 0.0
var _active_grenade_type := 0
var _aim_pitch := 0.0


func _ready() -> void:
	_setup_character_model()
	_setup_animations()
	_build_weapon_rig()
	set_equipped_weapon(_current_weapon_id)
	_play_anim("idle", 0.0, 1.0)


func _setup_character_model() -> void:
	character_model = get_node_or_null("CharacterModel") as Node3D
	if character_model == null and ResourceLoader.exists(CHARACTER_SCENE_PATH):
		var packed := load(CHARACTER_SCENE_PATH) as PackedScene
		if packed != null:
			character_model = packed.instantiate() as Node3D
			character_model.name = "CharacterModel"
			# Mixamo FBX characters face +Z; rotate 180 deg so forward is Godot's -Z
			character_model.rotation_degrees = Vector3(0.0, 180.0, 0.0)
			character_model.position = Vector3.ZERO
			add_child(character_model)

	if character_model == null:
		push_warning("SoldierVisual: Could not load character model from %s" % CHARACTER_SCENE_PATH)
		return

	skeleton = _find_node_of_type(character_model, "Skeleton3D") as Skeleton3D
	anim_player = _find_node_of_type(character_model, "AnimationPlayer") as AnimationPlayer
	if anim_player == null:
		anim_player = AnimationPlayer.new()
		anim_player.name = "AnimationPlayer"
		character_model.add_child(anim_player)

	# Safety guard: Godot 4.8 ufbx auto-converts cm->m (~1.80m tall).
	# If an importer setting ever leaves the mesh in centimeters, normalize it.
	var mesh_height := _measure_mesh_height(character_model)
	if mesh_height > 10.0:
		character_model.scale *= 0.01

	if skeleton != null:
		_right_hand_bone = _find_bone_flexible(skeleton, ["mixamorig_RightHand", "mixamorig:RightHand", "RightHand"])
		_left_hand_bone = _find_bone_flexible(skeleton, ["mixamorig_LeftHand", "mixamorig:LeftHand", "LeftHand"])


func _setup_animations() -> void:
	if anim_player == null or skeleton == null:
		return

	var anim_root: Node = anim_player.get_node_or_null(anim_player.root_node)
	if anim_root == null:
		anim_root = character_model
		anim_player.root_node = anim_player.get_path_to(anim_root)

	var skel_rel_path := String(anim_root.get_path_to(skeleton))

	var lib: AnimationLibrary
	if anim_player.has_animation_library(""):
		lib = anim_player.get_animation_library("")
	else:
		lib = AnimationLibrary.new()
		anim_player.add_animation_library("", lib)

	# Extract idle from the already-instanced CharacterModel first
	var idle_src := _pick_best_animation(anim_player)
	if idle_src != null:
		var idle_copy := _remap_animation_to_skeleton(idle_src, skel_rel_path, skeleton, true)
		_store_animation(lib, "idle", idle_copy)

	# Extract all remaining Mixamo animations (and idle fallback if needed)
	for anim_key in ANIM_FILES.keys():
		if anim_key == "idle" and _loaded_anims.has("idle"):
			continue
		var path: String = ANIM_FILES[anim_key]
		if not ResourceLoader.exists(path):
			push_warning("SoldierVisual: Animation FBX not found: %s" % path)
			continue
		var packed := load(path) as PackedScene
		if packed == null:
			push_warning("SoldierVisual: Failed to load animation scene: %s" % path)
			continue
		var temp_inst := packed.instantiate()
		var temp_ap := _find_node_of_type(temp_inst, "AnimationPlayer") as AnimationPlayer
		if temp_ap != null:
			var src_anim := _pick_best_animation(temp_ap)
			if src_anim != null:
				var should_loop := anim_key in LOOPING_ANIMS
				var remapped := _remap_animation_to_skeleton(src_anim, skel_rel_path, skeleton, should_loop)
				_store_animation(lib, anim_key, remapped)
			else:
				push_warning("SoldierVisual: No valid animation track found in %s" % path)
		else:
			push_warning("SoldierVisual: No AnimationPlayer found in %s" % path)
		temp_inst.free()

	anim_player.playback_default_blend_time = 0.14
	anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	if not anim_player.animation_finished.is_connected(_on_animation_finished):
		anim_player.animation_finished.connect(_on_animation_finished)


func _pick_best_animation(ap: AnimationPlayer) -> Animation:
	var best_anim: Animation = null
	var best_score := -1.0
	for lib_name in ap.get_animation_library_list():
		var lib := ap.get_animation_library(lib_name)
		if lib == null:
			continue
		for anim_name in lib.get_animation_list():
			var name_str := String(anim_name)
			if name_str.to_upper() == "RESET":
				continue
			var a := lib.get_animation(anim_name)
			if a == null or a.get_track_count() <= 0:
				continue
			# Prefer real Mixamo animation stack over empty Take 001
			var score := float(a.get_track_count()) * 100.0 + a.length
			if "mixamo" in name_str.to_lower():
				score += 10000.0
			if score > best_score:
				best_score = score
				best_anim = a
	return best_anim


func _remap_animation_to_skeleton(src: Animation, skel_rel_path: String, target_skel: Skeleton3D, loop_enabled: bool) -> Animation:
	var anim := src.duplicate(true) as Animation
	anim.loop_mode = Animation.LOOP_LINEAR if loop_enabled else Animation.LOOP_NONE

	for i in range(anim.get_track_count()):
		var track_path := anim.track_get_path(i)
		if track_path.get_subname_count() <= 0:
			continue
		var bone_sub := String(track_path.get_concatenated_subnames())
		var bone_idx := _resolve_bone_index(target_skel, bone_sub)
		if bone_idx >= 0:
			var target_bone_name := target_skel.get_bone_name(bone_idx)
			anim.track_set_path(i, NodePath("%s:%s" % [skel_rel_path, target_bone_name]))

	return anim


func _resolve_bone_index(skel: Skeleton3D, raw_name: String) -> int:
	var idx := skel.find_bone(raw_name)
	if idx >= 0:
		return idx
	var alt_us := raw_name.replace(":", "_")
	idx = skel.find_bone(alt_us)
	if idx >= 0:
		return idx
	var alt_col := raw_name.replace("_", ":")
	idx = skel.find_bone(alt_col)
	if idx >= 0:
		return idx
	# Match suffix after mixamorig prefix if renamed
	var target_lower := alt_us.to_lower()
	for b in range(skel.get_bone_count()):
		var bn := skel.get_bone_name(b).replace(":", "_").to_lower()
		if bn == target_lower:
			return b
	return -1


func _find_bone_flexible(skel: Skeleton3D, candidates: Array[String]) -> int:
	for c in candidates:
		var idx := _resolve_bone_index(skel, c)
		if idx >= 0:
			return idx
	for b in range(skel.get_bone_count()):
		var bn := skel.get_bone_name(b).to_lower()
		for c in candidates:
			var key := c.to_lower().replace("mixamorig_", "").replace("mixamorig:", "")
			if bn.ends_with(key):
				return b
	return -1


func _store_animation(lib: AnimationLibrary, anim_name: String, anim: Animation) -> void:
	if lib.has_animation(anim_name):
		lib.remove_animation(anim_name)
	lib.add_animation(anim_name, anim)
	_loaded_anims[anim_name] = anim


func _build_weapon_rig() -> void:
	weapon_mount = Node3D.new()
	weapon_mount.name = "WeaponMount"
	weapon_mount.position = Vector3(0.20, 1.25, -0.42)
	add_child(weapon_mount)

	var weapon_mats := WeaponTable.create_weapon_materials()
	for wid in WeaponData.ORDER:
		var built := WeaponTable.build_weapon_model(wid, weapon_mats)
		var wn: Node3D = built["node"]
		wn.visible = false
		weapon_mount.add_child(wn)
		_weapon_models[wid] = wn
		_weapon_muzzles[wid] = built["muzzle_local"]

	held_grenade_root = Node3D.new()
	held_grenade_root.name = "HeldGrenadeRoot"
	held_grenade_root.position = Vector3(0.22, 1.32, -0.34)
	held_grenade_root.visible = false
	add_child(held_grenade_root)
	_held_frag = WeaponTable.build_grenade_model(WeaponData.GrenadeType.FRAG, weapon_mats)
	_held_smoke = WeaponTable.build_grenade_model(WeaponData.GrenadeType.SMOKE, weapon_mats)
	held_grenade_root.add_child(_held_frag)
	held_grenade_root.add_child(_held_smoke)

	muzzle_point = Node3D.new()
	muzzle_point.position = Vector3(0.0, 0.042, -0.78)
	weapon_mount.add_child(muzzle_point)

	muzzle_flash = Node3D.new()
	muzzle_flash.position = Vector3(0.0, 0.042, -0.82)
	muzzle_flash.visible = false
	weapon_mount.add_child(muzzle_flash)

	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.albedo_color = Color(1.0, 0.84, 0.34, 0.92)
	fmat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for deg in [0.0, 90.0]:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.32, 0.36)
		q.mesh = qm
		q.rotation_degrees = Vector3(0.0, deg, 0.0)
		q.material_override = fmat
		muzzle_flash.add_child(q)

	muzzle_light = OmniLight3D.new()
	muzzle_light.position = Vector3(0.0, 0.042, -0.84)
	muzzle_light.light_color = Color(1.0, 0.78, 0.36)
	muzzle_light.light_energy = 0.0
	muzzle_light.omni_range = 6.5
	weapon_mount.add_child(muzzle_light)


func _find_node_of_type(node: Node, type_name: String) -> Node:
	if node.get_class() == type_name:
		return node
	for child in node.get_children():
		var found := _find_node_of_type(child, type_name)
		if found != null:
			return found
	return null


func _measure_mesh_height(node: Node) -> float:
	var min_y := INF
	var max_y := -INF
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var aabb := mi.get_aabb()
				min_y = minf(min_y, aabb.position.y)
				max_y = maxf(max_y, aabb.position.y + aabb.size.y)
		for ch in cur.get_children():
			stack.append(ch)
	if min_y == INF or max_y == -INF:
		return 0.0
	return max_y - min_y


func has_animation(anim_name: String) -> bool:
	return _loaded_anims.has(anim_name) and anim_player != null and anim_player.has_animation(anim_name)


func get_current_animation() -> String:
	return _current_anim


func set_equipped_weapon(weapon_id: int) -> void:
	_current_weapon_id = weapon_id
	for wid in _weapon_models.keys():
		(_weapon_models[wid] as Node3D).visible = (wid == weapon_id)
	if _weapon_muzzles.has(weapon_id):
		var ml: Vector3 = _weapon_muzzles[weapon_id]
		if muzzle_point != null:
			muzzle_point.position = ml
		if muzzle_flash != null:
			muzzle_flash.position = ml + Vector3(0.0, 0.0, -0.04)
		if muzzle_light != null:
			muzzle_light.position = ml + Vector3(0.0, 0.0, -0.06)


func trigger_muzzle_flash(strength: float = 1.0) -> void:
	_flash_timer = 0.055
	if muzzle_flash != null:
		muzzle_flash.visible = true
		muzzle_flash.rotation.z = randf() * TAU
		var s := randf_range(0.85, 1.30) * strength
		muzzle_flash.scale = Vector3(s, s, s)
	if muzzle_light != null:
		muzzle_light.light_energy = 2.6 * strength


func get_muzzle_world_position() -> Vector3:
	if muzzle_point != null and is_inside_tree():
		return muzzle_point.global_position
	return global_position + Vector3(0.2, 1.32, -0.8)


func trigger_fire_anim() -> void:
	if _reload_anim_active or not has_animation("fire"):
		return
	var fire_anim := _loaded_anims["fire"] as Animation
	_fire_anim_timer = maxf(fire_anim.length, 0.24)
	_one_shot_anim = "fire"
	anim_player.speed_scale = 1.0
	if _current_anim == "fire" and anim_player.is_playing():
		anim_player.seek(0.0, true)
	else:
		_current_anim = "fire"
		anim_player.play("fire", 0.05)


func trigger_reload_anim(duration: float = 1.35) -> void:
	if not has_animation("reload"):
		return
	var rel_anim := _loaded_anims["reload"] as Animation
	_reload_speed_scale = clampf(rel_anim.length / maxf(duration, 0.25), 0.75, 3.0)
	_reload_anim_active = true
	_fire_anim_timer = 0.0
	_one_shot_anim = "reload"
	_play_anim("reload", 0.14, _reload_speed_scale)


func cancel_reload_anim() -> void:
	if not _reload_anim_active:
		return
	_reload_anim_active = false
	if _one_shot_anim == "reload":
		_one_shot_anim = ""


func trigger_jump_anim() -> void:
	if not has_animation("jump"):
		return
	_jump_anim_active = true
	_fire_anim_timer = 0.0
	_one_shot_anim = "jump"
	_play_anim("jump", 0.08, 1.35)


func _play_anim(anim_name: String, blend: float, speed: float = 1.0) -> void:
	if not has_animation(anim_name):
		return
	anim_player.speed_scale = speed
	if _current_anim == anim_name and anim_player.is_playing():
		return
	_current_anim = anim_name
	anim_player.play(anim_name, blend)


func _on_animation_finished(anim_name: StringName) -> void:
	var finished := String(anim_name)
	if finished == _one_shot_anim:
		_one_shot_anim = ""
	if finished == "reload":
		_reload_anim_active = false
	if finished == "jump":
		_jump_anim_active = false


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			if muzzle_flash != null:
				muzzle_flash.visible = false
			if muzzle_light != null:
				muzzle_light.light_energy = 0.0

	_update_hand_attachments()


func _update_hand_attachments() -> void:
	if weapon_mount == null or held_grenade_root == null or not is_inside_tree():
		return

	var show_grenade := _grenade_charge > 0.01 or _grenade_throw_anim > 0.01
	held_grenade_root.visible = show_grenade
	if _held_frag != null:
		_held_frag.visible = (_active_grenade_type == WeaponData.GrenadeType.FRAG)
	if _held_smoke != null:
		_held_smoke.visible = (_active_grenade_type == WeaponData.GrenadeType.SMOKE)
	weapon_mount.visible = (not show_grenade) or (_grenade_throw_anim > 0.68)

	if skeleton == null or _right_hand_bone < 0:
		return

	var skel_global := skeleton.global_transform
	var rh_global := skel_global * skeleton.get_bone_global_pose(_right_hand_bone)
	var rh_pos := rh_global.origin

	if show_grenade:
		var char_fwd := -global_transform.basis.z.normalized()
		var throw_lift := sin(_grenade_throw_anim * PI) * 0.14 if _grenade_throw_anim > 0.01 else _grenade_charge * 0.08
		held_grenade_root.global_position = rh_pos + Vector3(0.0, throw_lift, 0.0) + char_fwd * 0.04
		return

	var use_two_hand := (
		_left_hand_bone >= 0
		and not _is_reloading
		and not _reload_anim_active
		and _current_weapon_id != WeaponData.WeaponId.PISTOL
	)

	var target_global := Transform3D.IDENTITY
	var char_fwd := -global_transform.basis.z.normalized()
	var up_ref := Vector3.UP

	if use_two_hand:
		var lh_pos := (skel_global * skeleton.get_bone_global_pose(_left_hand_bone)).origin
		var delta_hands := lh_pos - rh_pos
		var hand_dist := delta_hands.length()
		if hand_dist > 0.12:
			var barrel_dir := delta_hands / hand_dist
			var safe_up := up_ref if absf(barrel_dir.dot(up_ref)) < 0.96 else char_fwd
			var mount_basis := Basis.looking_at(barrel_dir, safe_up)
			# Place weapon grip slightly inside the right palm; kick backward (+Z) on recoil
			var grip_pos := rh_pos + barrel_dir * 0.06 + mount_basis.y * 0.045 + mount_basis.z * (_recoil_kick * 0.045)
			if _switch_progress > 0.001:
				var dip := sin(_switch_progress * PI)
				grip_pos.y -= dip * 0.22
				mount_basis = mount_basis.rotated(mount_basis.x, -dip * 0.72)
			target_global = Transform3D(mount_basis, grip_pos)
			_cached_rh_offset = rh_global.affine_inverse() * target_global
			_has_cached_rh_offset = true
		else:
			target_global = _fallback_weapon_transform(rh_global, char_fwd)
	elif _has_cached_rh_offset and (_is_reloading or _reload_anim_active):
		# Keep weapon naturally anchored to the right hand while left hand reloads magazine
		target_global = rh_global * _cached_rh_offset
	else:
		target_global = _fallback_weapon_transform(rh_global, char_fwd)

	weapon_mount.global_transform = target_global


func _fallback_weapon_transform(rh_global: Transform3D, char_fwd: Vector3) -> Transform3D:
	var aim_dir := (char_fwd + Vector3(0.0, sin(_aim_pitch) * 0.65, 0.0)).normalized()
	var safe_up := Vector3.UP if absf(aim_dir.dot(Vector3.UP)) < 0.96 else Vector3.BACK
	var mount_basis := Basis.looking_at(aim_dir, safe_up)
	var pos := rh_global.origin + mount_basis.y * 0.04 + aim_dir * (0.04 - _recoil_kick * 0.04)
	if _switch_progress > 0.001:
		var dip := sin(_switch_progress * PI)
		pos.y -= dip * 0.22
		mount_basis = mount_basis.rotated(mount_basis.x, -dip * 0.72)
	return Transform3D(mount_basis, pos)


func animate(
	delta: float,
	speed_ratio: float,
	_local_vel: Vector3,
	is_grounded: bool,
	_is_crouching: bool,
	is_aiming: bool,
	aim_pitch: float,
	recoil_kick: float,
	reload_progress: float,
	switch_progress: float = 0.0,
	grenade_charge: float = 0.0,
	grenade_throw_anim: float = 0.0,
	active_grenade_type: int = 0
) -> void:
	_is_aiming = is_aiming
	_aim_pitch = clampf(aim_pitch, -0.92, 0.85)
	_recoil_kick = recoil_kick
	_reload_progress = reload_progress
	_is_reloading = reload_progress > 0.001
	_switch_progress = switch_progress
	_grenade_charge = grenade_charge
	_grenade_throw_anim = grenade_throw_anim
	_active_grenade_type = active_grenade_type

	if _fire_anim_timer > 0.0:
		_fire_anim_timer = maxf(_fire_anim_timer - delta, 0.0)
		if _fire_anim_timer <= 0.0 and _one_shot_anim == "fire":
			_one_shot_anim = ""

	if not _is_reloading and _reload_anim_active:
		cancel_reload_anim()

	if anim_player == null:
		return

	# Priority: 1. reload (one-shot) -> 2. jump (one-shot) -> 3. fire (one-shot) -> 4. run (loop) -> 5. idle (loop)
	if _is_reloading and has_animation("reload"):
		_reload_anim_active = true
		_one_shot_anim = "reload"
		_play_anim("reload", 0.14, _reload_speed_scale)
		return

	if not is_grounded and has_animation("jump"):
		if not _jump_anim_active:
			_jump_anim_active = true
			_one_shot_anim = "jump"
			_play_anim("jump", 0.10, 1.35)
		return

	if is_grounded and _jump_anim_active and (speed_ratio > 0.15 or _fire_anim_timer > 0.0):
		_jump_anim_active = false
		if _one_shot_anim == "jump":
			_one_shot_anim = ""

	if _jump_anim_active and has_animation("jump"):
		return

	if _fire_anim_timer > 0.0 and has_animation("fire"):
		return

	if speed_ratio > 0.12 and has_animation("run"):
		var run_speed := clampf(0.75 + speed_ratio * 0.55, 0.75, 1.35)
		_play_anim("run", 0.18, run_speed)
	else:
		_play_anim("idle", 0.18, 1.0)

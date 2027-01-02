extends Node3D
class_name SoldierVisual

const CHARACTER_SCENE_PATH: String = "res://assets/Rifle Idle.fbx"
const ANIM_FILES: Dictionary = {
	"idle": "res://assets/Rifle Idle.fbx",
	"walk": "res://assets/Walk With Rifle.fbx",
	"run": "res://assets/Rifle Run.fbx",
	"crouch_idle": "res://assets/Idle Crouching.fbx",
	"crouch_walk": "res://assets/Crouch Walk.fbx",
	"fire": "res://assets/Firing Rifle.fbx",
	"reload": "res://assets/Reloading.fbx",
	"crouch_reload": "res://assets/Crouch Reload.fbx",
	"jump": "res://assets/Rifle Jump In Place.fbx",
	"grenade": "res://assets/Toss Grenade.fbx",
	"strafe_forward": "res://assets/Strafe Forward.fbx",
	"strafe_backward": "res://assets/Strafe Backward.fbx",
	"strafe_left": "res://assets/Strafe Left.fbx",
	"strafe_right": "res://assets/Strafe Right.fbx",
	"pistol_idle": "res://assets/Pistol Idle.fbx",
	"pistol_fire": "res://assets/Pistol Fire.fbx",
}
const LOOPING_ANIMS: Array[String] = [
	"idle",
	"walk",
	"run",
	"crouch_idle",
	"crouch_walk",
	"strafe_forward",
	"strafe_backward",
	"strafe_left",
	"strafe_right",
	"pistol_idle",
]

const MOVE_ANIM_THRESHOLD: float = 0.1
const RUN_ENTER_THRESHOLD: float = 0.7
const RUN_EXIT_THRESHOLD: float = 0.62
const STRAFE_REF_SPEED: float = 3.47
const GRENADE_ANIM_SPEED: float = 1.8
const GRENADE_FALLBACK_LENGTH: float = 3.2
const GRENADE_RELEASE_FRAC: float = 0.54
const GRENADE_HIDE_WEAPON_TIME: float = 2.2

@export var lobby_idle_only: bool = false

var character_model: Node3D
var skeleton: Skeleton3D
var anim_player: AnimationPlayer
var anim_tree: AnimationTree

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

var _right_hand_bone: int = -1
var _left_hand_bone: int = -1
var _skel_rel_path: String = ""
var _has_cached_rh_offset: bool = false
var _cached_rh_offset: Transform3D = Transform3D.IDENTITY

var _loaded_anims: Dictionary = {}
var _using_anim_tree: bool = false
var _current_anim: String = ""
var _current_loco_state: String = ""
var _one_shot_anim: String = ""
var _action_mode: String = ""
var _fire_anim_timer: float = 0.0
var _jump_anim_active: bool = false
var _jump_elapsed: float = 0.0
var _jump_duration: float = 0.65
var _reload_anim_active: bool = false
var _reload_anim_key: String = "reload"
var _reload_elapsed: float = 0.0
var _reload_target_duration: float = 1.35
var _reload_speed_scale: float = 1.0
var _grenade_anim_active: bool = false
var _grenade_elapsed: float = 0.0
var _grenade_released: bool = false
var _is_running_anim: bool = false
var _strafe_blend_pos: Vector2 = Vector2.ZERO
var _pistol_blend_amount: float = 0.0

var _flash_timer: float = 0.0
var _recoil_kick: float = 0.0
var _is_aiming: bool = false
var _is_firing_combat: bool = false
var _is_crouching: bool = false
var _is_reloading: bool = false
var _reload_progress: float = 0.0
var _switch_progress: float = 0.0
var _grenade_charge: float = 0.0
var _grenade_throw_anim: float = 0.0
var _active_grenade_type: int = 0
var _aim_pitch: float = 0.0


func _ready() -> void:
	_setup_character_model()
	_setup_animations()
	_build_weapon_rig()
	set_equipped_weapon(_current_weapon_id)
	if _using_anim_tree:
		_set_loco_state("idle")
		_current_anim = "idle"
	else:
		_play_anim("idle", 0.0, 1.0)


func _setup_character_model() -> void:
	character_model = get_node_or_null("CharacterModel") as Node3D
	if character_model == null and ResourceLoader.exists(CHARACTER_SCENE_PATH):
		var packed: PackedScene = load(CHARACTER_SCENE_PATH) as PackedScene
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
	var mesh_height: float = _measure_mesh_height(character_model)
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

	_skel_rel_path = String(anim_root.get_path_to(skeleton))

	var lib: AnimationLibrary
	if anim_player.has_animation_library(""):
		lib = anim_player.get_animation_library("")
	else:
		lib = AnimationLibrary.new()
		anim_player.add_animation_library("", lib)

	# Extract idle from the already-instanced CharacterModel first
	var idle_src: Animation = _pick_best_animation(anim_player)
	if idle_src != null:
		var idle_copy: Animation = _remap_animation_to_skeleton(idle_src, _skel_rel_path, skeleton, true)
		_store_animation(lib, "idle", idle_copy)

	if lobby_idle_only and _loaded_anims.has("idle"):
		anim_player.playback_default_blend_time = 0.16
		anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		return

	# Extract all remaining Mixamo animations (and idle fallback if needed)
	for anim_key_var: Variant in ANIM_FILES.keys():
		var anim_key: String = String(anim_key_var)
		if anim_key == "idle" and _loaded_anims.has("idle"):
			continue
		var path: String = String(ANIM_FILES[anim_key])
		if not ResourceLoader.exists(path):
			push_warning("SoldierVisual: Animation FBX not found: %s" % path)
			continue
		var packed: PackedScene = load(path) as PackedScene
		if packed == null:
			push_warning("SoldierVisual: Failed to load animation scene: %s" % path)
			continue
		var temp_inst: Node = packed.instantiate()
		var temp_ap: AnimationPlayer = _find_node_of_type(temp_inst, "AnimationPlayer") as AnimationPlayer
		if temp_ap != null:
			var src_anim: Animation = _pick_best_animation(temp_ap)
			if src_anim != null:
				var should_loop: bool = anim_key in LOOPING_ANIMS
				var remapped: Animation = _remap_animation_to_skeleton(src_anim, _skel_rel_path, skeleton, should_loop)
				_store_animation(lib, anim_key, remapped)
			else:
				push_warning("SoldierVisual: No valid animation track found in %s" % path)
		else:
			push_warning("SoldierVisual: No AnimationPlayer found in %s" % path)
		temp_inst.free()

	anim_player.playback_default_blend_time = 0.16
	anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	if not anim_player.animation_finished.is_connected(_on_animation_finished):
		anim_player.animation_finished.connect(_on_animation_finished)

	_setup_animation_tree(anim_root)


func _anim_or_fallback(preferred: String, fallback: String) -> String:
	if _loaded_anims.has(preferred):
		return preferred
	if _loaded_anims.has(fallback):
		return fallback
	return "idle"


func _make_anim_node(anim_key: String) -> AnimationNodeAnimation:
	var node: AnimationNodeAnimation = AnimationNodeAnimation.new()
	node.animation = StringName(anim_key)
	return node


func _collect_upper_body_bone_paths(skel: Skeleton3D, skel_rel_path: String) -> Array[NodePath]:
	var paths: Array[NodePath] = []
	var spine_idx: int = _find_bone_flexible(
		skel,
		[
			"mixamorig_Spine",
			"mixamorig:Spine",
			"Spine",
			"mixamorig_Spine1",
			"mixamorig:Spine1",
			"Spine1",
		]
	)
	if spine_idx < 0:
		return paths

	var bone_count: int = skel.get_bone_count()
	for b: int in range(bone_count):
		var cur: int = b
		var is_upper: bool = false
		var safety: int = 0
		while cur >= 0 and safety < 128:
			if cur == spine_idx:
				is_upper = true
				break
			cur = skel.get_bone_parent(cur)
			safety += 1
		if is_upper:
			var bone_name: String = skel.get_bone_name(b)
			paths.append(NodePath("%s:%s" % [skel_rel_path, bone_name]))
	return paths


func _setup_animation_tree(anim_root: Node) -> void:
	if not _loaded_anims.has("idle"):
		return

	var tree: AnimationNodeBlendTree = AnimationNodeBlendTree.new()

	# Lower-body & standard locomotion clips
	var idle_node: AnimationNodeAnimation = _make_anim_node("idle")
	var walk_node: AnimationNodeAnimation = _make_anim_node(_anim_or_fallback("walk", "idle"))
	var walk_scale: AnimationNodeTimeScale = AnimationNodeTimeScale.new()
	var run_node: AnimationNodeAnimation = _make_anim_node(_anim_or_fallback("run", "walk"))
	var run_scale: AnimationNodeTimeScale = AnimationNodeTimeScale.new()
	var crouch_idle_node: AnimationNodeAnimation = _make_anim_node(_anim_or_fallback("crouch_idle", "idle"))
	var crouch_walk_node: AnimationNodeAnimation = _make_anim_node(_anim_or_fallback("crouch_walk", "crouch_idle"))
	var crouch_walk_scale: AnimationNodeTimeScale = AnimationNodeTimeScale.new()

	# Omnidirectional combat strafe BlendSpace2D mapped to local (strafe_x, forward_z)
	var strafe_bs: AnimationNodeBlendSpace2D = AnimationNodeBlendSpace2D.new()
	strafe_bs.min_space = Vector2(-1.0, -1.0)
	strafe_bs.max_space = Vector2(1.0, 1.0)
	strafe_bs.blend_mode = AnimationNodeBlendSpace2D.BLEND_MODE_INTERPOLATED
	strafe_bs.add_blend_point(_make_anim_node("idle"), Vector2(0.0, 0.0))
	strafe_bs.add_blend_point(_make_anim_node(_anim_or_fallback("strafe_forward", "walk")), Vector2(0.0, 1.0))
	strafe_bs.add_blend_point(_make_anim_node(_anim_or_fallback("strafe_backward", "walk")), Vector2(0.0, -1.0))
	strafe_bs.add_blend_point(_make_anim_node(_anim_or_fallback("strafe_left", "walk")), Vector2(-1.0, 0.0))
	strafe_bs.add_blend_point(_make_anim_node(_anim_or_fallback("strafe_right", "walk")), Vector2(1.0, 0.0))
	var strafe_scale: AnimationNodeTimeScale = AnimationNodeTimeScale.new()

	var loco_trans: AnimationNodeTransition = AnimationNodeTransition.new()
	loco_trans.xfade_time = 0.16
	loco_trans.input_count = 6
	loco_trans.set_input_name(0, "idle")
	loco_trans.set_input_name(1, "walk")
	loco_trans.set_input_name(2, "run")
	loco_trans.set_input_name(3, "crouch_idle")
	loco_trans.set_input_name(4, "crouch_walk")
	loco_trans.set_input_name(5, "strafe")

	tree.add_node(&"idle_anim", idle_node)
	tree.add_node(&"walk_anim", walk_node)
	tree.add_node(&"walk_scale", walk_scale)
	tree.add_node(&"run_anim", run_node)
	tree.add_node(&"run_scale", run_scale)
	tree.add_node(&"crouch_idle_anim", crouch_idle_node)
	tree.add_node(&"crouch_walk_anim", crouch_walk_node)
	tree.add_node(&"crouch_walk_scale", crouch_walk_scale)
	tree.add_node(&"strafe_blend", strafe_bs)
	tree.add_node(&"strafe_scale", strafe_scale)
	tree.add_node(&"loco_trans", loco_trans)

	tree.connect_node(&"walk_scale", 0, &"walk_anim")
	tree.connect_node(&"run_scale", 0, &"run_anim")
	tree.connect_node(&"crouch_walk_scale", 0, &"crouch_walk_anim")
	tree.connect_node(&"strafe_scale", 0, &"strafe_blend")

	tree.connect_node(&"loco_trans", 0, &"idle_anim")
	tree.connect_node(&"loco_trans", 1, &"walk_scale")
	tree.connect_node(&"loco_trans", 2, &"run_scale")
	tree.connect_node(&"loco_trans", 3, &"crouch_idle_anim")
	tree.connect_node(&"loco_trans", 4, &"crouch_walk_scale")
	tree.connect_node(&"loco_trans", 5, &"strafe_scale")

	# Upper-body bone mask (spine + chest + neck + head + shoulders + arms + hands)
	var upper_bone_paths: Array[NodePath] = _collect_upper_body_bone_paths(skeleton, _skel_rel_path)

	# Upper-body Pistol Idle blend over any lower-body locomotion/crouch/strafe pose
	var pistol_idle_node: AnimationNodeAnimation = _make_anim_node(_anim_or_fallback("pistol_idle", "idle"))
	var pistol_idle_blend: AnimationNodeBlend2 = AnimationNodeBlend2.new()
	pistol_idle_blend.filter_enabled = not upper_bone_paths.is_empty()
	for bp: NodePath in upper_bone_paths:
		pistol_idle_blend.set_filter_path(bp, true)

	tree.add_node(&"pistol_idle_anim", pistol_idle_node)
	tree.add_node(&"pistol_idle_blend", pistol_idle_blend)
	tree.connect_node(&"pistol_idle_blend", 0, &"loco_trans")
	tree.connect_node(&"pistol_idle_blend", 1, &"pistol_idle_anim")

	# Upper-body Fire OneShot (supports Rifle & Pistol firing cleanly over strafe or crouch)
	var rifle_fire_node: AnimationNodeAnimation = _make_anim_node(_anim_or_fallback("fire", "idle"))
	var pistol_fire_node: AnimationNodeAnimation = _make_anim_node(_anim_or_fallback("pistol_fire", "fire"))
	var fire_trans: AnimationNodeTransition = AnimationNodeTransition.new()
	fire_trans.xfade_time = 0.0
	fire_trans.input_count = 2
	fire_trans.set_input_name(0, "rifle_fire")
	fire_trans.set_input_name(1, "pistol_fire")
	var fire_scale: AnimationNodeTimeScale = AnimationNodeTimeScale.new()
	var fire_oneshot: AnimationNodeOneShot = AnimationNodeOneShot.new()
	fire_oneshot.autorestart = false
	fire_oneshot.fadein_time = 0.04
	fire_oneshot.fadeout_time = 0.12
	fire_oneshot.mix_mode = AnimationNodeOneShot.MIX_MODE_BLEND
	fire_oneshot.filter_enabled = not upper_bone_paths.is_empty()
	for bp: NodePath in upper_bone_paths:
		fire_oneshot.set_filter_path(bp, true)

	tree.add_node(&"rifle_fire_anim", rifle_fire_node)
	tree.add_node(&"pistol_fire_anim", pistol_fire_node)
	tree.add_node(&"fire_trans", fire_trans)
	tree.add_node(&"fire_scale", fire_scale)
	tree.add_node(&"fire_oneshot", fire_oneshot)
	tree.connect_node(&"fire_trans", 0, &"rifle_fire_anim")
	tree.connect_node(&"fire_trans", 1, &"pistol_fire_anim")
	tree.connect_node(&"fire_scale", 0, &"fire_trans")
	tree.connect_node(&"fire_oneshot", 0, &"pistol_idle_blend")
	tree.connect_node(&"fire_oneshot", 1, &"fire_scale")

	# Full-body Action OneShot (Reload / Crouch Reload / Grenade Toss / Jump)
	var reload_node: AnimationNodeAnimation = _make_anim_node(_anim_or_fallback("reload", "idle"))
	var crouch_reload_node: AnimationNodeAnimation = _make_anim_node(_anim_or_fallback("crouch_reload", "reload"))
	var grenade_node: AnimationNodeAnimation = _make_anim_node(_anim_or_fallback("grenade", "idle"))
	var jump_node: AnimationNodeAnimation = _make_anim_node(_anim_or_fallback("jump", "idle"))
	var action_trans: AnimationNodeTransition = AnimationNodeTransition.new()
	action_trans.xfade_time = 0.0
	action_trans.input_count = 4
	action_trans.set_input_name(0, "reload")
	action_trans.set_input_name(1, "crouch_reload")
	action_trans.set_input_name(2, "grenade")
	action_trans.set_input_name(3, "jump")
	var action_scale: AnimationNodeTimeScale = AnimationNodeTimeScale.new()
	var action_oneshot: AnimationNodeOneShot = AnimationNodeOneShot.new()
	action_oneshot.autorestart = false
	action_oneshot.fadein_time = 0.10
	action_oneshot.fadeout_time = 0.14
	action_oneshot.mix_mode = AnimationNodeOneShot.MIX_MODE_BLEND

	tree.add_node(&"reload_anim", reload_node)
	tree.add_node(&"crouch_reload_anim", crouch_reload_node)
	tree.add_node(&"grenade_anim", grenade_node)
	tree.add_node(&"jump_anim", jump_node)
	tree.add_node(&"action_trans", action_trans)
	tree.add_node(&"action_scale", action_scale)
	tree.add_node(&"action_oneshot", action_oneshot)
	tree.connect_node(&"action_trans", 0, &"reload_anim")
	tree.connect_node(&"action_trans", 1, &"crouch_reload_anim")
	tree.connect_node(&"action_trans", 2, &"grenade_anim")
	tree.connect_node(&"action_trans", 3, &"jump_anim")
	tree.connect_node(&"action_scale", 0, &"action_trans")
	tree.connect_node(&"action_oneshot", 0, &"fire_oneshot")
	tree.connect_node(&"action_oneshot", 1, &"action_scale")
	tree.connect_node(&"output", 0, &"action_oneshot")

	anim_tree = AnimationTree.new()
	anim_tree.name = "AnimationTree"
	character_model.add_child(anim_tree)
	anim_tree.tree_root = tree
	anim_tree.root_node = anim_tree.get_path_to(anim_root)
	anim_tree.anim_player = anim_tree.get_path_to(anim_player)
	anim_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	anim_tree.active = true

	# Initialize default parameter values
	anim_tree.set("parameters/loco_trans/transition_request", "idle")
	anim_tree.set("parameters/walk_scale/scale", 1.0)
	anim_tree.set("parameters/run_scale/scale", 1.0)
	anim_tree.set("parameters/crouch_walk_scale/scale", 1.0)
	anim_tree.set("parameters/strafe_blend/blend_position", Vector2.ZERO)
	anim_tree.set("parameters/strafe_scale/scale", 1.0)
	anim_tree.set("parameters/pistol_idle_blend/blend_amount", 0.0)
	anim_tree.set("parameters/fire_trans/transition_request", "rifle_fire")
	anim_tree.set("parameters/fire_scale/scale", 1.0)
	anim_tree.set("parameters/action_trans/transition_request", "reload")
	anim_tree.set("parameters/action_scale/scale", 1.0)
	_using_anim_tree = true
	_current_loco_state = "idle"


func _pick_best_animation(ap: AnimationPlayer) -> Animation:
	var best_anim: Animation = null
	var best_score: float = -1.0
	for lib_name: StringName in ap.get_animation_library_list():
		var lib: AnimationLibrary = ap.get_animation_library(lib_name)
		if lib == null:
			continue
		for anim_name: StringName in lib.get_animation_list():
			var name_str: String = String(anim_name)
			if name_str.to_upper() == "RESET":
				continue
			var a: Animation = lib.get_animation(anim_name)
			if a == null or a.get_track_count() <= 0:
				continue
			# Prefer real Mixamo animation stack over empty Take 001
			var score: float = float(a.get_track_count()) * 100.0 + a.length
			if "mixamo" in name_str.to_lower():
				score += 10000.0
			if score > best_score:
				best_score = score
				best_anim = a
	return best_anim


func _remap_animation_to_skeleton(src: Animation, skel_rel_path: String, target_skel: Skeleton3D, loop_enabled: bool) -> Animation:
	var anim: Animation = src.duplicate(true) as Animation
	anim.loop_mode = Animation.LOOP_LINEAR if loop_enabled else Animation.LOOP_NONE

	for i: int in range(anim.get_track_count()):
		var track_path: NodePath = anim.track_get_path(i)
		if track_path.get_subname_count() <= 0:
			continue
		var bone_sub: String = String(track_path.get_concatenated_subnames())
		var bone_idx: int = _resolve_bone_index(target_skel, bone_sub)
		if bone_idx >= 0:
			var target_bone_name: String = target_skel.get_bone_name(bone_idx)
			anim.track_set_path(i, NodePath("%s:%s" % [skel_rel_path, target_bone_name]))

	return anim


func _resolve_bone_index(skel: Skeleton3D, raw_name: String) -> int:
	var idx: int = skel.find_bone(raw_name)
	if idx >= 0:
		return idx
	var alt_us: String = raw_name.replace(":", "_")
	idx = skel.find_bone(alt_us)
	if idx >= 0:
		return idx
	var alt_col: String = raw_name.replace("_", ":")
	idx = skel.find_bone(alt_col)
	if idx >= 0:
		return idx
	# Match suffix after mixamorig prefix if renamed
	var target_lower: String = alt_us.to_lower()
	for b: int in range(skel.get_bone_count()):
		var bn: String = skel.get_bone_name(b).replace(":", "_").to_lower()
		if bn == target_lower:
			return b
	return -1


func _find_bone_flexible(skel: Skeleton3D, candidates: Array[String]) -> int:
	for c: String in candidates:
		var idx: int = _resolve_bone_index(skel, c)
		if idx >= 0:
			return idx
	for b: int in range(skel.get_bone_count()):
		var bn: String = skel.get_bone_name(b).to_lower()
		for c: String in candidates:
			var key: String = c.to_lower().replace("mixamorig_", "").replace("mixamorig:", "")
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

	var weapon_mats: Dictionary = WeaponTable.create_weapon_materials()
	for wid_var: Variant in WeaponData.ORDER:
		var wid: int = int(wid_var)
		var built: Dictionary = WeaponTable.build_weapon_model(wid, weapon_mats)
		var wn: Node3D = built["node"] as Node3D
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

	var fmat: StandardMaterial3D = StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.albedo_color = Color(2.2, 1.5, 0.52, 0.94)
	fmat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for deg: float in [0.0, 90.0]:
		var q: MeshInstance3D = MeshInstance3D.new()
		var qm: QuadMesh = QuadMesh.new()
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
	for child: Node in node.get_children():
		var found: Node = _find_node_of_type(child, type_name)
		if found != null:
			return found
	return null


func _measure_mesh_height(node: Node) -> float:
	var min_y: float = INF
	var max_y: float = -INF
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var aabb: AABB = mi.get_aabb()
				min_y = minf(min_y, aabb.position.y)
				max_y = maxf(max_y, aabb.position.y + aabb.size.y)
		for ch: Node in cur.get_children():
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
	for wid_var: Variant in _weapon_models.keys():
		var wid: int = int(wid_var)
		var wn: Node3D = _weapon_models[wid] as Node3D
		if wn != null:
			wn.visible = (wid == weapon_id)
	if _weapon_muzzles.has(weapon_id):
		var ml: Vector3 = _weapon_muzzles[weapon_id] as Vector3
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
		var s: float = randf_range(0.85, 1.30) * strength
		muzzle_flash.scale = Vector3(s, s, s)
	if muzzle_light != null:
		muzzle_light.light_energy = 2.6 * strength


func get_muzzle_world_position() -> Vector3:
	if muzzle_point != null and is_inside_tree():
		return muzzle_point.global_position
	return global_position + Vector3(0.2, 1.32, -0.8)


func get_right_hand_world_position() -> Vector3:
	if skeleton != null and _right_hand_bone >= 0 and is_inside_tree():
		var rh_global: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(_right_hand_bone)
		return rh_global.origin
	return global_position + Vector3(0.22, 1.36, -0.25)


func get_grenade_anim_length() -> float:
	if _loaded_anims.has("grenade"):
		var ga: Animation = _loaded_anims["grenade"] as Animation
		if ga != null and ga.length > 0.1:
			return ga.length
	return GRENADE_FALLBACK_LENGTH


func get_grenade_anim_duration() -> float:
	return get_grenade_anim_length() / maxf(GRENADE_ANIM_SPEED, 0.1)


func get_grenade_release_time() -> float:
	return get_grenade_anim_duration() * GRENADE_RELEASE_FRAC


func get_grenade_progress() -> float:
	if not _grenade_anim_active:
		return 0.0
	if _using_anim_tree:
		return clampf(_grenade_elapsed / maxf(get_grenade_anim_duration(), 0.1), 0.0, 1.0)
	if anim_player == null or _current_anim != "grenade":
		return 0.0
	return clampf(anim_player.current_animation_position / maxf(get_grenade_anim_length(), 0.1), 0.0, 1.0)


func is_grenade_anim_active() -> bool:
	return _grenade_anim_active


func set_grenade_released(released: bool) -> void:
	_grenade_released = released


func reset_weapon_action_fx() -> void:
	_flash_timer = 0.0
	_fire_anim_timer = 0.0
	if _one_shot_anim == "fire" or _one_shot_anim == "pistol_fire":
		_one_shot_anim = ""
	if _using_anim_tree and anim_tree != null:
		anim_tree.set("parameters/fire_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	if muzzle_flash != null:
		muzzle_flash.visible = false
	if muzzle_light != null:
		muzzle_light.light_energy = 0.0


func trigger_fire_anim(crouching: bool = false) -> void:
	if _reload_anim_active or _grenade_anim_active:
		return
	var is_pistol: bool = (_current_weapon_id == WeaponData.WeaponId.PISTOL)
	var fire_key: String = "pistol_fire" if (is_pistol and has_animation("pistol_fire")) else "fire"
	if not has_animation(fire_key):
		return

	if _using_anim_tree and anim_tree != null:
		# Upper-body bone-filtered one-shot fires cleanly over idle, strafe, OR crouch_idle
		var fire_anim_t: Animation = _loaded_anims[fire_key] as Animation
		_fire_anim_timer = maxf(fire_anim_t.length, 0.22)
		_one_shot_anim = fire_key
		var req_name: String = "pistol_fire" if fire_key == "pistol_fire" else "rifle_fire"
		anim_tree.set("parameters/fire_trans/transition_request", req_name)
		anim_tree.set("parameters/fire_scale/scale", 1.0)
		anim_tree.set("parameters/fire_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		return

	if crouching or _is_crouching:
		_fire_anim_timer = 0.0
		if _one_shot_anim == "fire":
			_one_shot_anim = ""
		return
	var fire_anim: Animation = _loaded_anims[fire_key] as Animation
	_fire_anim_timer = maxf(fire_anim.length, 0.24)
	_one_shot_anim = fire_key
	anim_player.speed_scale = 1.0
	if _current_anim == fire_key and anim_player.is_playing():
		anim_player.seek(0.0, true)
	else:
		_current_anim = fire_key
		anim_player.play(fire_key, 0.05)


func trigger_reload_anim(duration: float = 1.35, crouching: bool = false) -> void:
	if _grenade_anim_active:
		return
	var use_crouch_reload: bool = (crouching or _is_crouching) and has_animation("crouch_reload")
	var rel_key: String = "crouch_reload" if use_crouch_reload else "reload"
	if not has_animation(rel_key):
		return
	var rel_anim: Animation = _loaded_anims[rel_key] as Animation
	_reload_target_duration = maxf(duration, 0.25)
	_reload_speed_scale = clampf(rel_anim.length / _reload_target_duration, 0.4, 5.0)
	_reload_anim_key = rel_key
	_reload_elapsed = 0.0
	_reload_anim_active = true
	_fire_anim_timer = 0.0
	_one_shot_anim = rel_key
	_action_mode = rel_key
	if _using_anim_tree and anim_tree != null:
		anim_tree.set("parameters/fire_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		anim_tree.set("parameters/action_trans/transition_request", rel_key)
		anim_tree.set("parameters/action_scale/scale", _reload_speed_scale)
		anim_tree.set("parameters/action_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		_current_anim = rel_key
	else:
		_play_anim(rel_key, 0.14, _reload_speed_scale)


func cancel_reload_anim() -> void:
	if not _reload_anim_active:
		return
	_reload_anim_active = false
	_reload_elapsed = 0.0
	if _one_shot_anim == "reload" or _one_shot_anim == "crouch_reload":
		_one_shot_anim = ""
	if _using_anim_tree and anim_tree != null and (_action_mode == "reload" or _action_mode == "crouch_reload"):
		_action_mode = ""
		anim_tree.set("parameters/action_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


func trigger_jump_anim() -> void:
	if not has_animation("jump"):
		return
	if _grenade_anim_active:
		cancel_grenade_anim()
	if _reload_anim_active:
		cancel_reload_anim()
	var jump_anim: Animation = _loaded_anims["jump"] as Animation
	var jump_speed: float = 1.35
	_jump_duration = maxf(jump_anim.length / jump_speed, 0.35)
	_jump_elapsed = 0.0
	_jump_anim_active = true
	_fire_anim_timer = 0.0
	_one_shot_anim = "jump"
	_action_mode = "jump"
	if _using_anim_tree and anim_tree != null:
		anim_tree.set("parameters/action_trans/transition_request", "jump")
		anim_tree.set("parameters/action_scale/scale", jump_speed)
		anim_tree.set("parameters/action_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		_current_anim = "jump"
	else:
		_play_anim("jump", 0.08, jump_speed)


func trigger_grenade_anim() -> void:
	if not has_animation("grenade"):
		return
	_grenade_anim_active = true
	_grenade_elapsed = 0.0
	_grenade_released = false
	_fire_anim_timer = 0.0
	_jump_anim_active = false
	_reload_anim_active = false
	_one_shot_anim = "grenade"
	_action_mode = "grenade"
	if _using_anim_tree and anim_tree != null:
		anim_tree.set("parameters/fire_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		anim_tree.set("parameters/action_trans/transition_request", "grenade")
		anim_tree.set("parameters/action_scale/scale", GRENADE_ANIM_SPEED)
		anim_tree.set("parameters/action_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		_current_anim = "grenade"
	else:
		anim_player.speed_scale = GRENADE_ANIM_SPEED
		if _current_anim == "grenade" and anim_player.is_playing():
			anim_player.seek(0.0, true)
		else:
			_current_anim = "grenade"
			anim_player.play("grenade", 0.10)


func cancel_grenade_anim() -> void:
	_grenade_released = false
	if not _grenade_anim_active:
		return
	_grenade_anim_active = false
	_grenade_elapsed = 0.0
	if _one_shot_anim == "grenade":
		_one_shot_anim = ""
	if _using_anim_tree and anim_tree != null and _action_mode == "grenade":
		_action_mode = ""
		anim_tree.set("parameters/action_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


func _is_grenade_weapon_hidden() -> bool:
	if not _grenade_anim_active:
		return false
	if _using_anim_tree:
		return (_grenade_elapsed * GRENADE_ANIM_SPEED) < GRENADE_HIDE_WEAPON_TIME
	if anim_player == null or _current_anim != "grenade":
		return false
	return anim_player.current_animation_position < GRENADE_HIDE_WEAPON_TIME


func _set_loco_state(state_name: String) -> void:
	if _current_loco_state == state_name:
		return
	_current_loco_state = state_name
	if anim_tree != null:
		anim_tree.set("parameters/loco_trans/transition_request", state_name)


func _play_anim(anim_name: String, blend: float, speed: float = 1.0) -> void:
	if not has_animation(anim_name):
		return
	anim_player.speed_scale = speed
	if _current_anim == anim_name and anim_player.is_playing():
		return
	_current_anim = anim_name
	anim_player.play(anim_name, blend)


func _on_animation_finished(anim_name: StringName) -> void:
	if _using_anim_tree:
		return
	var finished: String = String(anim_name)
	if finished == _one_shot_anim:
		_one_shot_anim = ""
	if finished == "reload" or finished == "crouch_reload":
		_reload_anim_active = false
	if finished == "jump":
		_jump_anim_active = false
	if finished == "grenade":
		_grenade_anim_active = false
		_grenade_released = false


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

	var throwing_held: bool = _grenade_throw_anim > 0.001 and not _grenade_released and _grenade_throw_anim < GRENADE_RELEASE_FRAC
	var show_grenade: bool = (_grenade_charge > 0.01) or throwing_held
	var hide_weapon: bool = (_grenade_charge > 0.01) or _is_grenade_weapon_hidden() or throwing_held
	held_grenade_root.visible = show_grenade
	if _held_frag != null:
		_held_frag.visible = (_active_grenade_type == WeaponData.GrenadeType.FRAG)
	if _held_smoke != null:
		_held_smoke.visible = (_active_grenade_type == WeaponData.GrenadeType.SMOKE)
	weapon_mount.visible = not hide_weapon
	weapon_mount.scale = Vector3.ONE

	if skeleton == null or _right_hand_bone < 0:
		return

	var skel_global: Transform3D = skeleton.global_transform
	var rh_global: Transform3D = skel_global * skeleton.get_bone_global_pose(_right_hand_bone)
	var rh_pos: Vector3 = rh_global.origin

	if show_grenade:
		var char_fwd_g: Vector3 = -global_transform.basis.z.normalized()
		held_grenade_root.global_position = rh_pos + char_fwd_g * 0.03 + Vector3(0.0, 0.015, 0.0)
		return

	var is_pistol: bool = (_current_weapon_id == WeaponData.WeaponId.PISTOL)
	var use_two_hand: bool = (
		_left_hand_bone >= 0
		and not _is_reloading
		and not _reload_anim_active
		and not _grenade_anim_active
		and not is_pistol
	)

	var target_global: Transform3D = Transform3D.IDENTITY
	var char_fwd: Vector3 = -global_transform.basis.z.normalized()
	var up_ref: Vector3 = Vector3.UP

	if use_two_hand:
		var lh_pos: Vector3 = (skel_global * skeleton.get_bone_global_pose(_left_hand_bone)).origin
		var delta_hands: Vector3 = lh_pos - rh_pos
		var hand_dist: float = delta_hands.length()
		if hand_dist > 0.12:
			var barrel_dir: Vector3 = delta_hands / hand_dist
			var safe_up: Vector3 = up_ref if absf(barrel_dir.dot(up_ref)) < 0.96 else char_fwd
			var mount_basis: Basis = Basis.looking_at(barrel_dir, safe_up).orthonormalized()
			# Place weapon grip slightly inside the right palm; kick backward (+Z) and tilt up slightly on recoil
			var grip_pos: Vector3 = rh_pos + barrel_dir * 0.06 + mount_basis.y * 0.045 + mount_basis.z * (_recoil_kick * 0.05)
			if _recoil_kick > 0.01:
				var recoil_pitch: float = _recoil_kick * (0.09 if _is_crouching else 0.04)
				mount_basis = mount_basis.rotated(mount_basis.x, recoil_pitch)
			if _switch_progress > 0.001:
				var raise_t: float = 1.0 - clampf(_switch_progress, 0.0, 1.0)
				var ease_raise: float = raise_t * raise_t
				grip_pos.y -= ease_raise * 0.24
				mount_basis = mount_basis.rotated(mount_basis.x, -ease_raise * 0.78)
			target_global = Transform3D(mount_basis, grip_pos)
			_cached_rh_offset = rh_global.affine_inverse() * target_global
			_has_cached_rh_offset = true
		else:
			target_global = _fallback_weapon_transform(rh_global, char_fwd, is_pistol)
	elif _has_cached_rh_offset and not is_pistol and (_is_reloading or _reload_anim_active):
		# Keep rifle/launcher naturally anchored to the right hand while left hand reloads magazine
		target_global = rh_global * _cached_rh_offset
	else:
		target_global = _fallback_weapon_transform(rh_global, char_fwd, is_pistol)

	weapon_mount.global_transform = target_global


func _fallback_weapon_transform(rh_global: Transform3D, char_fwd: Vector3, is_pistol: bool) -> Transform3D:
	var aim_dir: Vector3 = (char_fwd + Vector3(0.0, sin(_aim_pitch) * 0.65, 0.0)).normalized()
	var safe_up: Vector3 = Vector3.UP if absf(aim_dir.dot(Vector3.UP)) < 0.96 else Vector3.BACK
	var mount_basis: Basis = Basis.looking_at(aim_dir, safe_up).orthonormalized()
	var pos: Vector3 = Vector3.ZERO
	if is_pistol:
		# Align pistol grip center (0, -0.042, 0.018) directly inside RightHand palm (no mirroring)
		pos = rh_global.origin + mount_basis.y * 0.042 + mount_basis.z * (-0.018 + _recoil_kick * 0.035)
	else:
		pos = rh_global.origin + mount_basis.y * 0.04 + aim_dir * (0.04 - _recoil_kick * 0.045)
	if _recoil_kick > 0.01:
		var recoil_pitch: float = _recoil_kick * (0.09 if _is_crouching else 0.04)
		mount_basis = mount_basis.rotated(mount_basis.x, recoil_pitch)
	if _switch_progress > 0.001:
		var raise_t: float = 1.0 - clampf(_switch_progress, 0.0, 1.0)
		var ease_raise: float = raise_t * raise_t
		pos.y -= ease_raise * 0.24
		mount_basis = mount_basis.rotated(mount_basis.x, -ease_raise * 0.78)
	return Transform3D(mount_basis, pos)


func animate(
	delta: float,
	speed_ratio: float,
	local_vel: Vector3,
	is_grounded: bool,
	is_crouching: bool,
	is_aiming: bool,
	aim_pitch: float,
	recoil_kick: float,
	reload_progress: float,
	switch_progress: float = 0.0,
	grenade_charge: float = 0.0,
	grenade_throw_anim: float = 0.0,
	active_grenade_type: int = 0,
	input_mag: float = -1.0,
	is_running: bool = false,
	is_firing_combat: bool = false
) -> void:
	_is_aiming = is_aiming
	_is_firing_combat = is_firing_combat
	_is_crouching = is_crouching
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
		if _fire_anim_timer <= 0.0 and (_one_shot_anim == "fire" or _one_shot_anim == "pistol_fire"):
			_one_shot_anim = ""

	if not _is_reloading and _reload_anim_active and _reload_elapsed > 0.02:
		cancel_reload_anim()

	if _using_anim_tree and anim_tree != null:
		_animate_with_tree(delta, speed_ratio, local_vel, is_grounded, is_crouching, is_aiming, input_mag, is_running, is_firing_combat)
		return

	if is_crouching:
		_fire_anim_timer = 0.0
		if _one_shot_anim == "fire" or _one_shot_anim == "pistol_fire":
			_one_shot_anim = ""

	if anim_player == null:
		return

	var eff_mag: float = input_mag if input_mag >= 0.0 else speed_ratio
	var is_moving: bool = eff_mag >= MOVE_ANIM_THRESHOLD or speed_ratio > 0.08
	if not is_moving or is_crouching or is_aiming or is_firing_combat:
		_is_running_anim = false
	elif is_running:
		_is_running_anim = true
	elif eff_mag >= RUN_ENTER_THRESHOLD:
		_is_running_anim = true
	elif eff_mag <= RUN_EXIT_THRESHOLD:
		_is_running_anim = false

	if _is_reloading:
		var rel_key: String = "crouch_reload" if (is_crouching and has_animation("crouch_reload")) else "reload"
		if has_animation(rel_key):
			_reload_anim_active = true
			_one_shot_anim = rel_key
			_play_anim(rel_key, 0.14, _reload_speed_scale)
			return

	if _grenade_anim_active and has_animation("grenade"):
		return

	if not is_grounded and has_animation("jump"):
		if not _jump_anim_active:
			_jump_anim_active = true
			_one_shot_anim = "jump"
			_play_anim("jump", 0.10, 1.35)
		return

	if is_grounded and _jump_anim_active and (is_moving or _fire_anim_timer > 0.0):
		_jump_anim_active = false
		if _one_shot_anim == "jump":
			_one_shot_anim = ""

	if _jump_anim_active and has_animation("jump"):
		return

	if is_crouching:
		if is_moving and not (is_aiming or is_firing_combat) and has_animation("crouch_walk"):
			var c_speed: float = clampf(0.75 + speed_ratio * 0.95, 0.75, 1.30)
			_play_anim("crouch_walk", 0.16, c_speed)
			return
		if has_animation("crouch_idle"):
			_play_anim("crouch_idle", 0.16, 1.0)
			return

	if _fire_anim_timer > 0.0 and has_animation("fire"):
		return

	if is_moving:
		if _is_running_anim and has_animation("run"):
			var run_speed: float = clampf(0.85 + speed_ratio * 0.35, 0.85, 1.25)
			_play_anim("run", 0.18, run_speed)
			return
		if has_animation("walk"):
			var walk_speed: float = clampf(0.75 + speed_ratio * 0.75, 0.75, 1.30)
			_play_anim("walk", 0.18, walk_speed)
			return
		if has_animation("run"):
			var fallback_run_speed: float = clampf(0.75 + speed_ratio * 0.55, 0.75, 1.35)
			_play_anim("run", 0.18, fallback_run_speed)
			return

	_play_anim("idle", 0.18, 1.0)


func _animate_with_tree(
	delta: float,
	speed_ratio: float,
	local_vel: Vector3,
	is_grounded: bool,
	is_crouching: bool,
	is_aiming: bool,
	input_mag: float,
	is_running: bool,
	is_firing_combat: bool
) -> void:
	# Advance one-shot action timers cleanly
	if _reload_anim_active:
		_reload_elapsed += delta
		if _reload_elapsed >= _reload_target_duration:
			_reload_anim_active = false
			_reload_elapsed = 0.0
			if _one_shot_anim == "reload" or _one_shot_anim == "crouch_reload":
				_one_shot_anim = ""
			if _action_mode == "reload" or _action_mode == "crouch_reload":
				_action_mode = ""

	if _grenade_anim_active:
		_grenade_elapsed += delta
		if _grenade_elapsed >= get_grenade_anim_duration():
			_grenade_anim_active = false
			_grenade_released = false
			_grenade_elapsed = 0.0
			if _one_shot_anim == "grenade":
				_one_shot_anim = ""
			if _action_mode == "grenade":
				_action_mode = ""

	if _jump_anim_active:
		_jump_elapsed += delta
		if _jump_elapsed >= _jump_duration:
			_jump_anim_active = false
			_jump_elapsed = 0.0
			if _one_shot_anim == "jump":
				_one_shot_anim = ""
			if _action_mode == "jump":
				_action_mode = ""

	var h_speed: float = Vector2(local_vel.x, local_vel.z).length()
	var eff_mag: float = input_mag if input_mag >= 0.0 else speed_ratio
	var in_combat: bool = is_aiming or is_firing_combat
	var is_moving: bool = h_speed > 0.12 or (eff_mag >= MOVE_ANIM_THRESHOLD and not (is_crouching and in_combat))

	if not is_moving or is_crouching or in_combat:
		_is_running_anim = false
	elif is_running:
		_is_running_anim = true
	elif eff_mag >= RUN_ENTER_THRESHOLD:
		_is_running_anim = true
	elif eff_mag <= RUN_EXIT_THRESHOLD:
		_is_running_anim = false

	# Smoothly blend upper-body Pistol Idle over lower-body locomotion/crouch/strafe
	var is_pistol: bool = (_current_weapon_id == WeaponData.WeaponId.PISTOL)
	var target_pistol_blend: float = 1.0 if (is_pistol and not _reload_anim_active and not _grenade_anim_active and not _jump_anim_active) else 0.0
	_pistol_blend_amount = lerpf(_pistol_blend_amount, target_pistol_blend, minf(delta * 10.0, 1.0))
	anim_tree.set("parameters/pistol_idle_blend/blend_amount", _pistol_blend_amount)

	# Trigger jump animation when airborne and not performing higher-priority reload/grenade
	if not is_grounded and not _reload_anim_active and not _grenade_anim_active and has_animation("jump"):
		if not _jump_anim_active:
			trigger_jump_anim()
	elif is_grounded and _jump_anim_active and (is_moving or _fire_anim_timer > 0.0):
		_jump_anim_active = false
		_jump_elapsed = 0.0
		if _one_shot_anim == "jump":
			_one_shot_anim = ""
		if _action_mode == "jump":
			_action_mode = ""
			anim_tree.set("parameters/action_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)

	# Lower-body & standard locomotion state selection
	if is_crouching:
		if in_combat:
			# STRICT CROUCH LOCK: stay firmly planted in crouch idle while aiming or firing
			_set_loco_state("crouch_idle")
			_strafe_blend_pos = _strafe_blend_pos.lerp(Vector2.ZERO, minf(delta * 14.0, 1.0))
			anim_tree.set("parameters/strafe_blend/blend_position", _strafe_blend_pos)
		elif is_moving:
			var c_speed: float = clampf(0.75 + speed_ratio * 0.95, 0.75, 1.30)
			anim_tree.set("parameters/crouch_walk_scale/scale", c_speed)
			_set_loco_state("crouch_walk")
		else:
			_set_loco_state("crouch_idle")
	elif in_combat and is_moving:
		# Omnidirectional combat strafe BlendSpace2D mapped to local (strafe_x, forward_z)
		var raw_strafe: Vector2 = Vector2(local_vel.x, -local_vel.z) / STRAFE_REF_SPEED
		var target_strafe: Vector2 = raw_strafe.limit_length(1.0)
		_strafe_blend_pos = _strafe_blend_pos.lerp(target_strafe, minf(delta * 12.0, 1.0))
		anim_tree.set("parameters/strafe_blend/blend_position", _strafe_blend_pos)
		var strafe_spd: float = clampf(h_speed / STRAFE_REF_SPEED, 0.50, 1.35)
		anim_tree.set("parameters/strafe_scale/scale", strafe_spd)
		_set_loco_state("strafe")
	elif is_moving:
		_strafe_blend_pos = _strafe_blend_pos.lerp(Vector2.ZERO, minf(delta * 10.0, 1.0))
		anim_tree.set("parameters/strafe_blend/blend_position", _strafe_blend_pos)
		if _is_running_anim:
			var run_spd: float = clampf(0.85 + speed_ratio * 0.35, 0.85, 1.25)
			anim_tree.set("parameters/run_scale/scale", run_spd)
			_set_loco_state("run")
		else:
			var walk_spd: float = clampf(0.75 + speed_ratio * 0.75, 0.75, 1.30)
			anim_tree.set("parameters/walk_scale/scale", walk_spd)
			_set_loco_state("walk")
	else:
		_strafe_blend_pos = _strafe_blend_pos.lerp(Vector2.ZERO, minf(delta * 12.0, 1.0))
		anim_tree.set("parameters/strafe_blend/blend_position", _strafe_blend_pos)
		_set_loco_state("idle")

	if _reload_anim_active:
		_current_anim = _reload_anim_key
	elif _grenade_anim_active:
		_current_anim = "grenade"
	elif _jump_anim_active:
		_current_anim = "jump"
	elif _fire_anim_timer > 0.0:
		_current_anim = "pistol_fire" if is_pistol else "fire"
	elif is_pistol and _current_loco_state == "idle":
		_current_anim = "pistol_idle"
	else:
		_current_anim = _current_loco_state

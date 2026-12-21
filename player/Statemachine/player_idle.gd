extends Motion

var _is_first_time: bool = true

func _enter() -> void:
	if owner.HP <= 0 or ("pending_die_after_hit" in owner and owner.pending_die_after_hit):
		finished.emit("Die")
		return
	owner.aim_bone_on(true)
	if Input.is_action_pressed("aim") and not owner.aim_blocked_until_release and owner.can_aim():
		owner.is_aimming = true
		finished.emit("Aim")
		return
	elif not Input.is_action_pressed("aim"):
		owner.aim_blocked_until_release = false
		
	if owner.is_aimming and owner.can_aim():
		finished.emit("Aim")
	print(name)
	
	var pb = owner.anim.get(owner.anim_playback)
	if pb:
		if _is_first_time:
			_is_first_time = false
			pb.start("Idle")
		else:
			pb.travel("Idle")
	
	set_gun_anim(true)

func _update(_delta:float) -> void:
	if owner.HP <= 0 or ("pending_die_after_hit" in owner and owner.pending_die_after_hit):
		finished.emit("Die")
		return
	if not Input.is_action_pressed("aim"):
		owner.aim_blocked_until_release = false
		
	if owner.try_consume_shotgun_reload_queue():
		finished.emit("Reload")
		return

	# Allow continuous R hold into SuperPump
	if Input.is_action_pressed("Reload"):
		var gun = owner.gun_controller.current_gun if owner.gun_controller else null
		var is_pistol = gun and (gun.gun_name == "Water pistol" or owner.gun_controller.current_gun_index == 0)
		if is_pistol and gun.air >= gun.max_air and not gun.is_super_active and owner.superpump_cooldown <= 0.0:
			finished.emit("Reload")
			return

	set_direction()
	calculate_velocity(SPEED,direction,_delta)
	if direction != Vector3.ZERO:
		finished.emit("Run")

func _state_input(_event: InputEvent) -> void:
	var can_qt = owner.can_quick_turn() if owner.has_method("can_quick_turn") else (not owner.is_quick_turn and owner.quick_turn_cooldown <= 0.0)
	var wants_qt = owner.is_quick_turn_input_just_pressed() if owner.has_method("is_quick_turn_input_just_pressed") else Input.is_action_just_pressed("quick_turn")
	if wants_qt and can_qt:
		finished.emit("Quick_turn")
	if Input.is_action_pressed("aim") and not owner.aim_blocked_until_release and owner.can_aim():
		finished.emit("Aim")
	if Input.is_action_just_pressed("Reload") or Input.is_action_pressed("Reload"):
		var gun = owner.gun_controller.current_gun
		if gun and gun.is_super_active:
			return
		var is_pistol = gun and (gun.gun_name == "Water pistol" or owner.gun_controller.current_gun_index == 0)
		var is_shotgun = gun and (gun.gun_name == "Water shotgun" or owner.gun_controller.current_gun_index == 1)
		var is_superpump_attempt = (is_pistol or is_shotgun) and gun.air >= gun.max_air
		if Input.is_action_just_pressed("Reload") or (is_pistol and is_superpump_attempt and not gun.is_super_active):
			if not (is_superpump_attempt and owner.superpump_cooldown > 0.0):
				if is_shotgun and owner.is_shotgun_fail_hud_fading():
					if Input.is_action_just_pressed("Reload"):
						owner.is_shotgun_reload_queued = true
						get_viewport().set_input_as_handled()
				else:
					get_viewport().set_input_as_handled()
					finished.emit("Reload")
	if Input.is_action_pressed("Gun1"):
		switch_gun(0)
	if Input.is_action_pressed("Gun2"):
		switch_gun(1)
	if Input.is_action_pressed("Gun3"):
		switch_gun(2)
	if Input.is_action_pressed("Takedown") and owner.is_near_stunt:
		# Trigger any nearby enemy takedownable state, then transition
		if owner.attempt_takedown():
			finished.emit("Takedown")



func switch_gun(num:int):
	if owner.gun_controller:
		owner.gun_controller.switch_gun(num)
		set_gun_anim(false)
		#one shot anim
	
func set_gun_anim(instant: bool = false):
	if not owner.gun_controller or not owner.gun_controller.current_gun:
		if owner.has_method("sync_gun_animation_state"):
			owner.sync_gun_animation_state()
		return
	var gun_name = owner.gun_controller.current_gun.get_gun_name()
	if gun_name == "Water pistol":
		owner.anim.set("parameters/Main/Idle/conditions/pis", true)
		owner.anim.set("parameters/Main/Idle/conditions/shot", false)
		owner.anim.set("parameters/Main/Idle/conditions/rifle", false)
		var pb = owner.anim.get("parameters/Main/Idle/playback")
		if pb and pb.get_current_node() != "Pis":
			if instant:
				pb.start("Pis", true)
			else:
				pb.travel("Pis")
	elif gun_name == "Water shotgun":
		owner.anim.set("parameters/Main/Idle/conditions/pis", false)
		owner.anim.set("parameters/Main/Idle/conditions/shot", true)
		owner.anim.set("parameters/Main/Idle/conditions/rifle", false)
		var pb = owner.anim.get("parameters/Main/Idle/playback")
		if pb and pb.get_current_node() != "Shotgun":
			if instant:
				pb.start("Shotgun", true)
			else:
				pb.travel("Shotgun")
	elif gun_name == "Water sniper":
		owner.anim.set("parameters/Main/Idle/conditions/pis", false)
		owner.anim.set("parameters/Main/Idle/conditions/shot", false)
		owner.anim.set("parameters/Main/Idle/conditions/rifle", true)
		var pb = owner.anim.get("parameters/Main/Idle/playback")
		if pb and pb.get_current_node() != "Rifle":
			if instant:
				pb.start("Rifle", true)
			else:
				pb.travel("Rifle")
	if owner.has_method("sync_gun_animation_state"):
		owner.sync_gun_animation_state()
	print(owner.anim.get("parameters/Main/Idle/playback").get_current_node())

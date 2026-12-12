HiddenPowerDamage:
; Override Hidden Power's power based on the user's DVs (61-100),
; and its type with one that is super effective against the target.

	ld hl, wBattleMonDVs
	ldh a, [hBattleTurn]
	and a
	jr z, .got_dvs
	ld hl, wEnemyMonDVs
.got_dvs

; Power:

; Take the top bit from each stat

	; Attack
	ld a, [hl]
	swap a
	and %1000

	; Defense
	ld b, a
	ld a, [hli]
	and %1000
	srl a
	or b

	; Speed
	ld b, a
	ld a, [hl]
	swap a
	and %1000
	srl a
	srl a
	or b

	; Special
	ld b, a
	ld a, [hl]
	and %1000
	srl a
	srl a
	srl a
	or b

; Multiply by 5
	ld b, a
	add a
	add a
	add b

; Add Special & 3
	ld b, a
	ld a, [hld]
	and %0011
	add b

; Divide by 2 and add 60 + 1 (61-100)
	srl a
	add 60
	inc a

	ld d, a

; Type:

	; Def & 3
	ld a, [hl]
	and %0011
	ld b, a

	; + (Atk & 3) << 2
	ld a, [hl]
	and %0011 << 4
	swap a
	add a
	add a
	or b

; Skip Normal
	inc a

; Skip Bird
	cp BIRD
	jr c, .done
	inc a

; Skip unused types
	cp UNUSED_TYPES
	jr c, .done
	add UNUSED_TYPES_END - UNUSED_TYPES

.done

; Use a random type that is super effective against the target instead.
; Keep the DV type only if no type is super effective.
	ld e, a
	push de
	call HiddenPower_PickSuperEffectiveType
	pop de
	and a
	jr nz, .got_type
	ld a, e
.got_type

; Overwrite the current move type.
	push af
	ld a, BATTLE_VARS_MOVE_TYPE
	call GetBattleVarAddr
	pop af
	ld [hl], a

; Get the rest of the damage formula variables
; based on the new type, but keep base power.
	ld a, d
	push af
	farcall BattleCommand_DamageStats ; damagestats
	pop af
	ld d, a
	ret

HiddenPower_PickSuperEffectiveType:
; Return in a a random type that is super effective against the target,
; or 0 if there is none. Clobbers bc, de, hl.
	ld hl, wEnemyMonType1
	ldh a, [hBattleTurn]
	and a
	jr z, .got_types
	ld hl, wBattleMonType1
.got_types
	ld a, [hli]
	ld b, a
	ld c, [hl]

; Count the super-effective types.
	ld e, 0
	ld hl, .AttackTypes
.count
	ld a, [hli]
	cp -1
	jr z, .counted
	call .IsSuperEffective
	jr nc, .count
	inc e
	jr .count

.counted
	ld a, e
	and a
	ret z

; Pick one of them at random.
	call BattleRandom
.mod
	cp e
	jr c, .got_index
	sub e
	jr .mod

.got_index
	ld e, a
	ld hl, .AttackTypes
.pick
	ld a, [hli]
	call .IsSuperEffective
	jr nc, .pick
	ld a, e
	and a
	jr z, .picked
	dec e
	jr .pick

.picked
	ld a, d
	ret

.IsSuperEffective:
; Return carry if attacking type a is super effective against
; defender types b and c. Returns the attacking type in d.
	ld d, a
	push hl
	push de
	ld e, $80 ; net count of super-effective (+1) and resisted (-1) matchups
	ld hl, TypeMatchups
.loop
	ld a, BANK(TypeMatchups)
	call GetFarByte
	inc hl
	cp -1
	jr z, .end
	cp -2 ; Foresight separator
	jr z, .loop
	cp d
	jr nz, .skip
	ld a, BANK(TypeMatchups)
	call GetFarByte
	cp b
	jr z, .match
	cp c
	jr nz, .skip
.match
	inc hl
	ld a, BANK(TypeMatchups)
	call GetFarByte
	inc hl
	and a ; NO_EFFECT
	jr z, .immune
	cp SUPER_EFFECTIVE
	jr nz, .not_super
	inc e
	jr .loop

.not_super
	cp NOT_VERY_EFFECTIVE
	jr nz, .loop
	dec e
	jr .loop

.skip
	inc hl
	inc hl
	jr .loop

.end
	ld a, $80
	cp e
	pop de
	pop hl
	ret

.immune
	pop de
	pop hl
	and a
	ret

.AttackTypes:
	db FIGHTING, FLYING, POISON, GROUND, ROCK, BUG, GHOST, STEEL
	db FIRE, WATER, GRASS, ELECTRIC, PSYCHIC_TYPE, ICE, DRAGON, DARK
	db -1

; Based on an old commit of Rangi's Polished Crystal, which was in turn based off TPP Anniversary Crystal
; https://github.com/Rangi42/polishedcrystal/blob/39bf603531d74254e7ab2740677d38ec3ef9b6bd/event/move_reminder.asm
; https://github.com/TwitchPlaysPokemon/tppcrystal251pub/blob/public/event/move_relearner.asm
EggMoveReminder::
	ld hl, Text_EggMoveReminderIntro
	call RemindStart
	ret c
	call GetEggRemindableMoves
	jp ReminderGotMove

MoveReminder::
	ld hl, Text_MoveReminderIntro
	call RemindStart
	ret c
	call GetRemindableMoves
	jp ReminderGotMove

RemindStart:
	call PrintText
	call YesNoBox
	jp c, .cancel

	ld hl, Text_MoveReminderWhichMon
	call PrintText
	call JoyWaitAorB

	farcall SelectMonFromParty
	jr c, .cancel

	ld a, [wCurPartySpecies]
	cp EGG
	jr z, .egg

	call IsAPokemon
	jr c, .no_mon
	ret
.cancel
	ld hl, Text_MoveReminderCancel
	jr .done
.egg
	ld hl, Text_MoveReminderEgg
	jr .done
.no_mon
	ld hl, Text_MoveReminderNoMon
.done	
	call PrintText
	scf
	ret

ReminderGotMove:
	jr z, .no_moves

	ld hl, Text_MoveReminderWhichMove
	call PrintText
	call JoyWaitAorB

	call ChooseMoveToLearn
	jr c, .skip_learn

	ld a, [wMenuSelection]
    ld [wTempByteValue], a ; ld [wd265], a
	call GetMoveName
	ld hl, wStringBuffer1
	ld de, wStringBuffer2
	ld bc, wStringBuffer2 - wStringBuffer1
	call CopyBytes
	ld b, 0
	predef LearnMove
	ld a, b
	and a
	jr z, .skip_learn
	; fallthrough
.skip_learn
	call ReturnToMapWithSpeechTextbox
	ld hl, Text_MoveReminderCancel
	jp PrintText

.no_moves
	ld hl, Text_MoveReminderNoMoves
	jp PrintText

GetRemindableMoves::
; Get moves remindable by CurPartyMon
; Returns z if no moves can be reminded.

    ld hl, wd002
	xor a
	ld [hli], a
	ld [hl], $ff

	ld a, MON_SPECIES
	call GetPartyParamLocation
	ld a, [hl]
	ld [wCurPartySpecies], a

	push af
	ld a, MON_LEVEL
	call GetPartyParamLocation
	ld a, [hl]
	ld [wCurPartyLevel], a

	ld b, 0
    ld de, wd002 + 1

; Based on GetEggMove in engine/pokemon/breeding.asm
	ld a, [wCurPartySpecies]
	dec a
	push bc
	ld c, a
	ld hl, EvosAttacksPointers
	add hl, bc
	add hl, bc
	ld a, BANK(EvosAttacksPointers)
	call GetFarWord
.skip_evos
	ld a, BANK("Evolutions and Attacks")
	call GetFarByte
	inc hl
	and a
	jr nz, .skip_evos

.loop_moves
	ld a, BANK("Evolutions and Attacks")
	call GetFarByte
	inc hl
	and a
	jr z, .done
	ld c, a
	ld a, [wCurPartyLevel]
	cp c
	ld a, BANK("Evolutions and Attacks")
	call GetFarByte
	inc hl
	jr c, .loop_moves

	ld c, a
	call CheckAlreadyInList
	jr c, .loop_moves
	call CheckPokemonAlreadyKnowsMove
	jr c, .loop_moves
	ld a, c
	ld [de], a
	inc de
	ld a, $ff
	ld [de], a
	pop bc
	inc b
	push bc
	jr .loop_moves

.done

	pop bc
	pop af
	ld [wCurPartySpecies], a
	ld a, b
    ld [wd002], a
	and a
	ret

GetEggRemindableMoves:
; Get moves remindable by CurPartyMon
; Returns z if no moves can be reminded.

    ld hl, wd002
	xor a
	ld [hli], a
	ld [hl], $ff

	ld a, MON_SPECIES
	call GetPartyParamLocation
	ld a, [hl]
	ld [wCurPartySpecies], a

	push af
	ld a, MON_LEVEL
	call GetPartyParamLocation
	ld a, [hl]
	ld [wCurPartyLevel], a

	ld b, 0
    ld de, wd002 + 1

; Based on GetEggMove in engine/pokemon/breeding.asm
	ld a, [wCurPartySpecies]
	dec a
	push bc
	ld c, a
	ld hl, EggMovePointers ; EvosAttacksPointers
	add hl, bc
	add hl, bc
	ld a, BANK(EggMovePointers)
	call GetFarWord

.loop_moves
	ld a, BANK("Egg Moves")
	call GetFarByte
	inc hl
    cp -1 ; last entry in egg move table is -1
	jr z, .done
	ld c, a
    
	call CheckAlreadyInList
	jr c, .loop_moves
	call CheckPokemonAlreadyKnowsMove
	jr c, .loop_moves
	ld a, c
	ld [de], a
	inc de
	ld a, $ff
	ld [de], a
	pop bc
	inc b
	push bc
	jr .loop_moves

.done
	pop bc
	pop af
	ld [wCurPartySpecies], a
	ld a, b
    ld [wd002], a
	and a
	ret
CheckAlreadyInList::
	push hl
    ld hl, wd002 + 1
.loop
	ld a, [hli]
	inc a
	jr z, .nope
	dec a
	cp c
	jr nz, .loop
	pop hl
	scf
	ret
.nope
	pop hl
	and a
	ret

CheckPokemonAlreadyKnowsMove::
	push hl
	push bc
	ld a, MON_MOVES
	call GetPartyParamLocation
	ld b, 4
.loop
	ld a, [hli]
	cp c
	jr z, .yes
	dec b
	jr nz, .loop
	pop bc
	pop hl
	and a
	ret
.yes
	pop bc
	pop hl
	scf
	ret

ChooseMoveToLearn::
; Number of items stored in wd002
; List of items stored in wd002 + 1
	call FadeToMenu
	farcall BlankScreen
	call UpdateSprites
	ld hl, .MenuHeader
	call CopyMenuHeader
	xor a
	ld [wMenuCursorPosition], a
	ld [wMenuScrollPosition], a
	call ScrollingMenu
	call SpeechTextbox
	ld a, [wMenuJoypad]
	cp B_BUTTON
	jr z, .carry
	ld a, [wMenuSelection]
	ld [wPutativeTMHMMove], a
	and a
	ret

.carry
	scf
	ret

.MenuHeader:
	db MENU_BACKUP_TILES ; flags
	menu_coords 1, 1, SCREEN_WIDTH - 1, 11
	dw .MenuData
	db 1 ; default option

.MenuData:
	db SCROLLINGMENU_DISPLAY_ARROWS | SCROLLINGMENU_ENABLE_FUNCTION3 ; item format
	db 5, SCREEN_WIDTH + 2 ; rows, columns
	db SCROLLINGMENU_ITEMS_NORMAL
	; dba  wd002
    dba  wd002
	dba .PrintMoveName
	dba .PrintDetails
	dba .PrintMoveDesc

.PrintMoveName
	push de
	ld a, [wMenuSelection]
    ld [wTempByteValue], a ; ld [wd265], a
	call GetMoveName
	pop hl
	jp PlaceString

.PrintDetails
	ld hl, wStringBuffer1
	ld bc, wStringBuffer2 - wStringBuffer1
	ld a, " "
	call ByteFill
	ld a, [wMenuSelection]
	inc a
	ret z
	dec a
	push de
	dec a

; a = move id - 1. Copy the move's data to wStringBuffer2.
	ld bc, MOVE_LENGTH
	ld hl, Moves
	call AddNTimes
	ld de, wStringBuffer2
	ld bc, MOVE_LENGTH
	ld a, BANK(Moves)
	call FarCopyBytes

; Line: TYP/POW/ACC/PP, e.g. "FIR/ 95/100/15"
	ld a, [wStringBuffer2 + MOVE_TYPE]
	add a
	add a
	ld c, a
	ld b, 0
	ld hl, .Types
	add hl, bc
	ld d, h
	ld e, l
	ld hl, wStringBuffer1
	call PlaceString
	ld hl, wStringBuffer1 + 3
	ld [hl], "/"

	ld a, [wStringBuffer2 + MOVE_POWER]
	ld hl, wStringBuffer1 + 4
	cp 2 ; 0 = status move, 1 = fixed or variable damage
	jr c, .no_power
	ld [wTempByteValue], a
	ld de, wTempByteValue
	lb bc, 1, 3
	call PrintNum
	jr .got_power
.no_power
	ld de, .ThreeDashes
	call PlaceString
.got_power
	ld hl, wStringBuffer1 + 7
	ld [hl], "/"

; accuracy is stored out of 255: percent = ceil(acc * 100 / 255)
	ld a, [wStringBuffer2 + MOVE_ACC]
	ldh [hMultiplicand + 2], a
	xor a
	ldh [hMultiplicand + 0], a
	ldh [hMultiplicand + 1], a
	ld a, 100
	ldh [hMultiplier], a
	call Multiply
	ldh a, [hProduct + 3]
	add 254
	ldh [hProduct + 3], a
	ldh a, [hProduct + 2]
	adc 0
	ldh [hProduct + 2], a
	ld a, 255
	ldh [hDivisor], a
	ld b, 4
	call Divide
	ldh a, [hQuotient + 3]
	ld [wTempByteValue], a
	ld hl, wStringBuffer1 + 8
	ld de, wTempByteValue
	lb bc, 1, 3
	call PrintNum
	ld hl, wStringBuffer1 + 11
	ld [hl], "/"

	ld a, [wStringBuffer2 + MOVE_PP]
	ld [wTempByteValue], a
	ld hl, wStringBuffer1 + 12
	ld de, wTempByteValue
	lb bc, 1, 2
	call PrintNum
	ld hl, wStringBuffer1 + 14
	ld [hl], "@"

	pop hl
	ld de, wStringBuffer1
	jp PlaceString

.ThreeDashes
	db "---@"
	
.Types
	db "NRM@"
	db "FGT@"
	db "FLY@"
	db "PSN@"
	db "GRD@"
	db "RCK@"
	db "BRD@"
	db "BUG@"
	db "GHT@"
	db "STL@"
	db "NRM@"
	db "NRM@"
	db "NRM@"
	db "NRM@"
	db "NRM@"
	db "NRM@"
	db "NRM@"
	db "NRM@"
	db "NRM@"
	db "???@"
	db "FIR@"
	db "WTR@"
	db "GRS@"
	db "ELC@"
	db "PSY@"
	db "ICE@"
	db "DRG@"
	db "DRK@"
	db "FRY@"

.PrintMoveDesc
	push de
	call SpeechTextbox
	ld a, [wMenuSelection]
	inc a
	pop de
	ret z
	dec a
	ld [wCurSpecies], a
	hlcoord 1, 14
	predef_jump PrintMoveDescription


Text_EggMoveReminderIntro:
	text_far _EggMoveReminderIntro
	text_end
Text_MoveReminderIntro:
	text_far _MoveReminderIntro
	text_end
	
Text_MoveReminderWhichMon:
	text_far _MoveReminderWhichMon
	text_end

Text_MoveReminderWhichMove:
	text_far _MoveReminderWhichMove
	text_end

Text_MoveReminderCancel:
	text_far _MoveReminderCancel
	text_end
	
Text_MoveReminderEgg:
	text_far _MoveReminderEgg
	text_end

Text_MoveReminderNoMon:
	text_far _MoveReminderNoMon
	text_end
	
Text_MoveReminderNoMoves:
	text_far _MoveReminderNoMoves
    text_end
; Mom's Move Relearner (Pokémon Center): one list with every level-up move
; up to the current level, the base form's Egg moves, and the move tutor
; moves the species can learn.
MomMoveReminderSelected::
; Called by MomMoveReminder (pokecenter_mom.asm) once a Pokémon is picked;
; it's party mon wCurPartyMon (a boxed one is swapped in for the moment).
	call GetMomRemindableMoves
	jr z, .no_moves

	ld hl, Text_MoveReminderWhichMove
	call PrintText
	call JoyWaitAorB

	call ChooseMoveToLearn
	jr c, .done

	ld a, [wMenuSelection]
	ld [wTempByteValue], a
	call GetMoveName
	ld hl, wStringBuffer1
	ld de, wStringBuffer2
	ld bc, wStringBuffer2 - wStringBuffer1
	call CopyBytes
	ld b, 0
	predef LearnMove
.done
	jp ReturnToMapWithSpeechTextbox

.no_moves
	ld hl, .NoMovesText
	jp PrintText

.NoMovesText:
	text "There's nothing"
	line "new for it to"
	cont "learn right now."
	prompt

GetMomRemindableMoves:
; Returns z if no moves can be reminded.
	ld a, MON_SPECIES
	call GetPartyParamLocation
	ld a, [hl]
	ld [wCurPartySpecies], a
	ld a, MON_LEVEL
	call GetPartyParamLocation
	ld a, [hl]
	ld [wCurPartyLevel], a

	ld hl, wd002
	xor a
	ld [hli], a
	ld [hl], -1

	call .LevelUpMoves
	call .EggMoves
	call .TutorMoves
	call .ExtraMoves

	ld a, [wd002]
	and a
	ret

.LevelUpMoves:
	ld a, [wCurPartySpecies]
	call MomGetEvosAttacksPointer
	call MomSkipEvolutions
.level_loop
	ld a, BANK("Evolutions and Attacks")
	call GetFarByte
	inc hl
	and a
	ret z
	ld b, a
	ld a, BANK("Evolutions and Attacks")
	call GetFarByte
	inc hl
	ld c, a
	ld a, [wCurPartyLevel]
	cp b
	jr c, .level_loop ; learned at a higher level
	call MomAppendRemindMove
	jr .level_loop

.EggMoves:
; Only base forms have Egg moves, so use the earliest pre-evolution.
	ld a, [wCurPartySpecies]
	call MomGetBaseSpecies
	dec a
	ld c, a
	ld b, 0
	ld hl, EggMovePointers
	add hl, bc
	add hl, bc
	ld a, BANK(EggMovePointers)
	call GetFarWord
.egg_loop
	ld a, BANK("Egg Moves")
	call GetFarByte
	inc hl
	cp -1
	ret z
	ld c, a
	call MomAppendRemindMove
	jr .egg_loop

.TutorMoves:
	ld hl, TMHMMoves + NUM_TMS + NUM_HMS
.tutor_loop
	ld a, BANK(TMHMMoves)
	call GetFarByte
	inc hl
	and a
	ret z
	ld [wPutativeTMHMMove], a
	push hl
	farcall CanLearnTMHMMove
	pop hl
	ld a, c
	and a
	jr z, .tutor_loop
	ld a, [wPutativeTMHMMove]
	ld c, a
	call MomAppendRemindMove
	jr .tutor_loop

.ExtraMoves:
; Moves the species learns in later generations that it can't otherwise
; learn here (data/pokemon/mom_extra_moves.asm).
	ld a, [wCurPartySpecies]
	dec a
	ld c, a
	ld b, 0
	ld hl, MomExtraMovePointers
	add hl, bc
	add hl, bc
	ld a, BANK(MomExtraMovePointers)
	call GetFarWord
.extra_loop
	ld a, BANK(MomExtraMovePointers)
	call GetFarByte
	inc hl
	cp -1
	ret z
	ld c, a
	call MomAppendRemindMove
	jr .extra_loop

MomAppendRemindMove:
; Add move c to the list at wd002 unless it's already there or known.
; Preserves hl.
	call CheckAlreadyInList
	ret c
	call CheckPokemonAlreadyKnowsMove
	ret c
	push hl
	ld hl, wd002
	ld a, [hl]
	inc [hl]
	inc a
	ld e, a
	ld d, 0
	add hl, de
	ld [hl], c
	inc hl
	ld [hl], -1
	pop hl
	ret

MomGetEvosAttacksPointer:
; hl = EvosAttacks entry of species a
	dec a
	ld c, a
	ld b, 0
	ld hl, EvosAttacksPointers
	add hl, bc
	add hl, bc
	ld a, BANK(EvosAttacksPointers)
	jp GetFarWord

MomSkipEvolutions:
; Advance hl past the evolution entries.
	ld a, BANK("Evolutions and Attacks")
	call GetFarByte
	inc hl
	and a
	ret z
	cp EVOLVE_STAT
	jr nz, .not_stat
	inc hl
.not_stat
	inc hl
	inc hl
	jr MomSkipEvolutions

MomGetBaseSpecies:
; a = species -> a = its earliest pre-evolution
.again
	ld d, a
	ld e, 1
.species_loop
	push de
	ld a, e
	call MomGetEvosAttacksPointer
	pop de
.evo_loop
	ld a, BANK("Evolutions and Attacks")
	call GetFarByte
	inc hl
	and a
	jr z, .next_species
	cp EVOLVE_STAT
	jr nz, .not_stat
	inc hl
.not_stat
	inc hl
	ld a, BANK("Evolutions and Attacks")
	call GetFarByte
	inc hl
	cp d
	jr nz, .evo_loop
	ld a, e ; e evolves into d
	jr .again

.next_species
	inc e
	ld a, e
	cp NUM_POKEMON + 1
	jr c, .species_loop
	ld a, d
	ret

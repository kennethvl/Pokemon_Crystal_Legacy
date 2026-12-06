; Mom helps out in every Pokémon Center, for free:
; - MAX DVs:  raise a stat's DV (or all of them) to 15
; - STAT EXP: max out every Stat Exp value
; - HAPPY:    max out happiness
; - MOVES:    relearn level-up moves, the base form's Egg moves and tutor moves
; - DAY/TIME: set the day of the week, hour and minute

PokecenterMomScript::
	faceplayer
	opentext
	checkevent EVENT_DEFEATED_RED
	iftrue .GreetRed
	checkevent EVENT_BEAT_ELITE_FOUR
	iftrue .GreetChampion
	checkflag ENGINE_RISINGBADGE
	iftrue .GreetBadges
	writetext PokecenterMomGreetingText
	sjump .Greeted

.GreetBadges:
	writetext PokecenterMomGreetingBadgesText
	sjump .Greeted

.GreetChampion:
	writetext PokecenterMomGreetingChampionText
	sjump .Greeted

.GreetRed:
	writetext PokecenterMomGreetingRedText
.Greeted:
	promptbutton

.Menu:
	writetext PokecenterMomWhatText
	loadmenu .MenuHeader
	_2dmenu
	closewindow
	ifequal 1, .MaxDVs
	ifequal 2, .StatExp
	ifequal 3, .Happiness
	ifequal 4, .Moves
	ifequal 5, .Day
	writetext PokecenterMomByeText
	waitbutton
	closetext
	end

.MaxDVs:
	special MomHyperTraining
	sjump .Menu

.StatExp:
	special MomMaxStatExp
	sjump .Menu

.Happiness:
	special MomMaxHappiness
	sjump .Menu

.Moves:
	special MomMoveReminder
	sjump .Menu

.Day:
	special MomChangeDayTime
	sjump .Menu

.MenuHeader:
	db MENU_BACKUP_TILES ; flags
	menu_coords 0, 0, 19, 8
	dw .MenuData
	db 1 ; default option

.MenuData:
	db STATICMENU_CURSOR ; flags
	dn 3, 2 ; rows, columns
	db 9 ; spacing
	dba .Text
	dbw BANK(@), NULL

.Text:
	db "MAX DVs@"
	db "STAT EXP@"
	db "HAPPY@"
	db "MOVES@"
	db "DAY/TIME@"
	db "CANCEL@"

PokecenterMomGreetingText:
	text "<PLAYER>! Did I"
	line "surprise you?"

	para "I'm helping out at"
	line "#MON CENTERS so"
	cont "I can look after"
	cont "your #MON too!"
	done

PokecenterMomGreetingBadgesText:
	text "<PLAYER>! All eight"
	line "JOHTO BADGES!"

	para "I'm so proud of"
	line "you. Let me help"
	cont "your #MON!"
	done

PokecenterMomGreetingChampionText:
	text "My <PLAYER>, the"
	line "CHAMPION!"

	para "I always knew you"
	line "could do it!"
	done

PokecenterMomGreetingRedText:
	text "<PLAYER>! You beat"
	line "the legend on MT."
	cont "SILVER?"

	para "There's nothing my"
	line "child can't do!"
	done

PokecenterMomWhatText:
	text "What can I do for"
	line "your #MON?"
	done

PokecenterMomByeText:
	text "Take care, dear!"
	line "Don't forget to"
	cont "call me!"
	done

; Common start for the per-Pokémon services: print hl, then pick a Pokémon
; from the party or from any PC box. A boxed Pokémon is swapped into party
; slot 1 while Mom works on it; MomFinishMon puts everything back.
; Returns carry if cancelled, or (after explaining) for an Egg.
; Callers must always end with MomFinishMon.
MomSelectMon:
	push hl
	ld a, BANK(sMomBoxMode)
	call OpenSRAM
	xor a
	ld [sMomBoxMode], a
	call CloseSRAM
	pop hl
	call PrintText
	ld hl, .WhereMenuHeader
	call LoadMenuHeader
	call VerticalMenu
	push af
	call CloseWindow
	pop af
	ret c
	ld a, [wMenuCursorY]
	cp 1
	jr z, .party
	cp 2
	jr z, .box
	scf
	ret

.party
	farcall SelectMonFromParty
	ret c
	jr .got_mon

.box
	call MomPickBoxMon
	call ReturnToMapWithSpeechTextbox
	ret c
	call MomSwapInBoxMon

.got_mon
	ld a, [wCurPartySpecies]
	cp EGG
	jr z, .egg
	call GetCurNickname
	xor a ; PARTYMON
	ld [wMonType], a
	and a
	ret

.egg
	ld hl, .EggText
	call PrintText
	scf
	ret

.EggText:
	text "That's an EGG!"
	line "Let it hatch"
	cont "first, dear."
	prompt

.WhereMenuHeader:
	db MENU_BACKUP_TILES ; flags
	menu_coords 11, 4, SCREEN_WIDTH - 1, 11
	dw .WhereMenuData
	db 1 ; default option

.WhereMenuData:
	db STATICMENU_CURSOR ; flags
	db 3 ; items
	db "PARTY@"
	db "BOX@"
	db "CANCEL@"

; Box layout (same for the active box sBox and the stored boxes)
MOMBOX_SPECIES EQU 1
MOMBOX_MONS    EQU MOMBOX_SPECIES + MONS_PER_BOX + 1
MOMBOX_OTS     EQU MOMBOX_MONS + MONS_PER_BOX * BOXMON_STRUCT_LENGTH
MOMBOX_NICKS   EQU MOMBOX_OTS + MONS_PER_BOX * NAME_LENGTH

; picker scratch: box index, slot index, number to print
wMomPickBox  EQUS "wStringBuffer5"
wMomPickSlot EQUS "(wStringBuffer5 + 1)"
wMomPickNum  EQUS "(wStringBuffer5 + 2)"

MomGetBoxBase:
; a = box index -> b = SRAM bank, hl = start of that box's data
; (the current box lives in sBox; the others in their own slots)
	ld c, a
	ld a, [wCurBox]
	cp c
	jr nz, .stored
	ld b, BANK(sBox)
	ld hl, sBox
	ret

.stored
	ld a, c
	ld hl, BoxAddresses
	ld bc, 5
	call AddNTimes
	ld a, BANK(BoxAddresses)
	call GetFarByte
	push af
	inc hl
	ld a, BANK(BoxAddresses)
	call GetFarWord
	pop af
	ld b, a
	ret

MomGetBoxMonField:
; a = box, c = slot, de = field offset in the box, e.g. MOMBOX_MONS,
; l = field size -> b = SRAM bank, hl = address of slot c's field
	push de
	push hl
	push bc
	call MomGetBoxBase
	pop de ; e = slot
	ld d, b ; bank
	pop bc ; c = size
	ld a, e
	ld b, 0
	call AddNTimes
	pop bc ; field offset
	add hl, bc
	ld b, d
	ret

MomPickBoxMon:
; Pick a box, then a Pokémon in it. Returns carry if cancelled.
	farcall BlankScreen
.pick_box
	ld hl, wd002
	ld a, NUM_BOXES
	ld [hli], a
	ld c, 1
.fill_boxes
	ld [hl], c
	inc hl
	inc c
	ld a, c
	cp NUM_BOXES + 1
	jr c, .fill_boxes
	ld [hl], -1
	ld hl, .BoxMenuHeader
	call .RunMenu
	ret c
	dec a
	ld [wMomPickBox], a

; list the box's Pokémon
	ld a, [wMomPickBox]
	call MomGetBoxBase
	ld a, b
	call OpenSRAM
	ld a, [hl]
	call CloseSRAM
	and a
	jr z, .pick_box ; empty
	ld b, a
	ld hl, wd002
	ld [hli], a
	ld c, 1
.fill_mons
	ld [hl], c
	inc hl
	ld a, c
	inc c
	cp b
	jr c, .fill_mons
	ld [hl], -1
	ld hl, .MonMenuHeader
	call .RunMenu
	jr c, .pick_box
	dec a
	ld [wMomPickSlot], a
	and a
	ret

.RunMenu:
; hl = menu header; returns carry on cancel, else a = selection
	call CopyMenuHeader
	xor a
	ld [wMenuCursorPosition], a
	ld [wMenuScrollPosition], a
	hlcoord 0, 0
	lb bc, SCREEN_HEIGHT, SCREEN_WIDTH
	call ClearBox
	call ScrollingMenu
	ld a, [wMenuJoypad]
	cp B_BUTTON
	jr z, .cancel
	ld a, [wMenuSelection]
	cp -1
	jr z, .cancel
	and a
	ret

.cancel
	scf
	ret

.BoxMenuHeader:
	db MENU_BACKUP_TILES ; flags
	menu_coords 0, 0, SCREEN_WIDTH - 1, SCREEN_HEIGHT - 1
	dw .BoxMenuData
	db 1 ; default option

.BoxMenuData:
	db SCROLLINGMENU_DISPLAY_ARROWS ; item format
	db 8, 11 ; rows, column of the second field
	db SCROLLINGMENU_ITEMS_NORMAL
	dba wd002
	dba .PrintBoxName
	dba .PrintBoxCount
	dba NULL

.MonMenuHeader:
	db MENU_BACKUP_TILES ; flags
	menu_coords 0, 0, SCREEN_WIDTH - 1, SCREEN_HEIGHT - 1
	dw .MonMenuData
	db 1 ; default option

.MonMenuData:
	db SCROLLINGMENU_DISPLAY_ARROWS ; item format
	db 8, 11 ; rows, column of the second field
	db SCROLLINGMENU_ITEMS_NORMAL
	dba wd002
	dba .PrintMonName
	dba .PrintMonLevel
	dba NULL

.PrintBoxName:
	push de
	ld a, [wMenuSelection]
	dec a
	ld hl, wBoxNames
	ld bc, BOX_NAME_LENGTH
	call AddNTimes
	ld d, h
	ld e, l
	pop hl
	jp PlaceString

.PrintBoxCount:
	push de
	ld a, [wMenuSelection]
	dec a
	call MomGetBoxBase
	ld a, b
	call OpenSRAM
	ld a, [hl]
	call CloseSRAM
	ld [wMomPickNum], a
	pop hl
	ld de, wMomPickNum
	lb bc, 1, 2
	call PrintNum
	ld [hl], "/"
	inc hl
	ld [hl], "2"
	inc hl
	ld [hl], "0"
	ret

.PrintMonName:
	push de
	ld a, [wMenuSelection]
	dec a
	ld c, a
	ld a, [wMomPickBox]
	ld de, MOMBOX_NICKS
	ld l, MON_NAME_LENGTH
	call MomGetBoxMonField
	ld a, b
	call OpenSRAM
	ld de, wStringBuffer3
	ld bc, MON_NAME_LENGTH
	call CopyBytes
	call CloseSRAM
	ld de, wStringBuffer3
	pop hl
	jp PlaceString

.PrintMonLevel:
	push de
	ld a, [wMenuSelection]
	dec a
	ld c, a
	ld a, [wMomPickBox]
	ld de, MOMBOX_MONS + MON_LEVEL
	ld l, BOXMON_STRUCT_LENGTH
	call MomGetBoxMonField
	ld a, b
	call OpenSRAM
	ld a, [hl]
	call CloseSRAM
	ld [wMomPickNum], a
	pop hl
	ld [hl], "<LV>"
	inc hl
	ld de, wMomPickNum
	lb bc, PRINTNUM_LEFTALIGN | 1, 3
	jp PrintNum

MomSwapInBoxMon:
; Back up party mon 1, then put the picked box mon in its place.
	ld a, BANK(sMomBoxMode)
	call OpenSRAM
	ld a, [wPartySpecies]
	ld [sMomBackupSpecies], a
	ld hl, wPartyMon1
	ld de, sMomBackupMon
	ld bc, PARTYMON_STRUCT_LENGTH
	call CopyBytes
	ld hl, wPartyMonOTs
	ld de, sMomBackupOT
	ld bc, NAME_LENGTH
	call CopyBytes
	ld hl, wPartyMonNicknames
	ld de, sMomBackupNickname
	ld bc, MON_NAME_LENGTH
	call CopyBytes
	ld a, [wMomPickBox]
	ld [sMomBoxIndex], a
	ld a, [wMomPickSlot]
	ld [sMomBoxSlot], a
	ld a, TRUE
	ld [sMomBoxMode], a
	call CloseSRAM

	ld de, MOMBOX_MONS
	ld b, BOXMON_STRUCT_LENGTH
	ld hl, wPartyMon1
	call MomBoxFieldCopyIn
	ld de, MOMBOX_OTS
	ld b, NAME_LENGTH
	ld hl, wPartyMonOTs
	call MomBoxFieldCopyIn
	ld de, MOMBOX_NICKS
	ld b, MON_NAME_LENGTH
	ld hl, wPartyMonNicknames
	call MomBoxFieldCopyIn

; fill in the party-only fields
	xor a
	ld [wCurPartyMon], a
	ld [wPartyMon1Status], a
	ld a, [wPartyMon1Species]
	ld [wPartySpecies], a
	ld [wCurPartySpecies], a
	ld [wCurSpecies], a
	call GetBaseData
	ld a, [wPartyMon1Level]
	ld [wCurPartyLevel], a
	ld de, wPartyMon1MaxHP
	ld hl, wPartyMon1StatExp - 1
	ld b, TRUE
	predef CalcMonStats
	ld a, [wPartyMon1MaxHP]
	ld [wPartyMon1HP], a
	ld a, [wPartyMon1MaxHP + 1]
	ld [wPartyMon1HP + 1], a
	ret

MomFinishMon:
; If a boxed Pokémon was swapped in, write it back to its box and restore
; party mon 1.
	ld a, BANK(sMomBoxMode)
	call OpenSRAM
	ld a, [sMomBoxMode]
	and a
	jp z, CloseSRAM
	xor a
	ld [sMomBoxMode], a
	ld a, [sMomBoxIndex]
	ld [wMomPickBox], a
	ld a, [sMomBoxSlot]
	ld [wMomPickSlot], a
	call CloseSRAM

	ld de, MOMBOX_MONS
	ld b, BOXMON_STRUCT_LENGTH
	ld hl, wPartyMon1
	call MomBoxFieldCopyOut

	ld a, BANK(sMomBoxMode)
	call OpenSRAM
	ld a, [sMomBackupSpecies]
	ld [wPartySpecies], a
	ld hl, sMomBackupMon
	ld de, wPartyMon1
	ld bc, PARTYMON_STRUCT_LENGTH
	call CopyBytes
	ld hl, sMomBackupOT
	ld de, wPartyMonOTs
	ld bc, NAME_LENGTH
	call CopyBytes
	ld hl, sMomBackupNickname
	ld de, wPartyMonNicknames
	ld bc, MON_NAME_LENGTH
	call CopyBytes
	jp CloseSRAM

MomBoxFieldCopyIn:
; Copy a field of the picked box mon (de = field offset, b = size)
; to WRAM at hl.
	push hl
	push bc
	ld l, b
	ld a, [wMomPickSlot]
	ld c, a
	ld a, [wMomPickBox]
	call MomGetBoxMonField
	ld a, b
	call OpenSRAM
	pop bc
	ld c, b
	ld b, 0
	pop de
	call CopyBytes
	jp CloseSRAM

MomBoxFieldCopyOut:
; Copy b bytes from WRAM at hl to a field of the picked box mon
; (de = field offset).
	push hl
	push bc
	ld l, b
	ld a, [wMomPickSlot]
	ld c, a
	ld a, [wMomPickBox]
	call MomGetBoxMonField
	ld a, b
	call OpenSRAM
	ld d, h
	ld e, l
	pop bc
	ld c, b
	ld b, 0
	pop hl
	call CopyBytes
	jp CloseSRAM

MomRecalcStats:
; Recalculate the party mon's stats, keeping the HP it has lost.
	ld a, [wCurPartySpecies]
	ld [wCurSpecies], a
	call GetBaseData
	ld a, MON_LEVEL
	call GetPartyParamLocation
	ld a, [hl]
	ld [wCurPartyLevel], a

	ld a, MON_MAXHP
	call GetPartyParamLocation
	ld a, [hli]
	ld b, a
	ld c, [hl]
	push bc ; old max HP
	ld a, MON_MAXHP
	call GetPartyParamLocation
	ld d, h
	ld e, l
	ld a, MON_STAT_EXP - 1
	call GetPartyParamLocation
	ld b, TRUE
	predef CalcMonStats
	pop bc

; HP += new max HP - old max HP (unless fainted); if the max went down,
; just keep HP within it.
	ld a, MON_HP
	call GetPartyParamLocation
	ld a, [hli]
	or [hl]
	ret z
	ld a, MON_MAXHP + 1
	call GetPartyParamLocation
	ld a, [hld]
	sub c
	ld c, a
	ld a, [hl]
	sbc b
	ld b, a ; bc = new max HP - old max HP
	jr c, .clamp
	ld a, MON_HP + 1
	call GetPartyParamLocation
	ld a, [hl]
	add c
	ld [hld], a
	ld a, [hl]
	adc b
	ld [hl], a
	ret

.clamp
	ld a, MON_MAXHP
	call GetPartyParamLocation
	ld a, [hli]
	ld b, a
	ld c, [hl] ; bc = new max HP
	ld a, MON_HP + 1
	call GetPartyParamLocation
	ld a, c
	sub [hl]
	dec hl
	ld a, b
	sbc [hl]
	ret nc ; HP <= max HP
	ld [hl], b
	inc hl
	ld [hl], c
	ret

; Max DVs

; scratch values, kept in a string buffer the service doesn't otherwise use
wMomDVChoice  EQUS "wStringBuffer4"
wMomOldDVs    EQUS "(wStringBuffer4 + 1)" ; 2 bytes
wMomOldGender EQUS "(wStringBuffer4 + 3)"
wMomWasShiny  EQUS "(wStringBuffer4 + 4)"

MOMDV_ATTACK EQU 1
MOMDV_DEFENSE EQU 2
MOMDV_SPEED EQU 3
MOMDV_SPECIAL EQU 4
MOMDV_ALL EQU 5

MomHyperTraining::
	call .Service
	jp MomFinishMon

.Service:
	ld hl, .WhichMonText
	call MomSelectMon
	ret c
	ld a, [wCurPartySpecies]
	cp UNOWN
	jr nz, .not_unown
	ld hl, .UnownText
	jp PrintText

.not_unown
	ld hl, .WhichStatText
	call PrintText
	ld hl, .MenuHeader
	call LoadMenuHeader
	call _2DMenu
	push af
	call CloseWindow
	pop af
	ret c
	cp MOMDV_ALL + 1
	ret nc
	ld [wMomDVChoice], a

; remember the old DVs, gender and shininess
	ld a, MON_DVS
	call GetPartyParamLocation
	ld a, [hli]
	ld [wMomOldDVs], a
	ld a, [hl]
	ld [wMomOldDVs + 1], a
	call .GetGender
	ld [wMomOldGender], a
	ld a, MON_DVS
	call GetPartyParamLocation
	ld b, h
	ld c, l
	farcall CheckShininess
	sbc a ; $ff if shiny
	ld [wMomWasShiny], a

; max the chosen DVs
	ld a, MON_DVS
	call GetPartyParamLocation
	ld a, [wMomDVChoice]
	cp MOMDV_ATTACK
	call z, .MaxAttack
	cp MOMDV_DEFENSE
	call z, .MaxDefense
	cp MOMDV_SPEED
	call z, .MaxSpeed
	cp MOMDV_SPECIAL
	call z, .MaxSpecial
	cp MOMDV_ALL
	jr nz, .maxed
	call .MaxAttack
	call .MaxDefense
	call .MaxSpeed
	call .MaxSpecial
.maxed

; A shiny keeps its shiny Defense, Speed and Special DVs.
	ld a, [wMomWasShiny]
	and a
	jr z, .shine_ok
	ld a, [hl]
	and $f0
	or SHINY_DEF_VAL
	ld [hli], a
	ld a, SHINY_SPD_VAL << 4 | SHINY_SPC_VAL
	ld [hld], a
.shine_ok

; Keep the gender: lower Attack until it matches again.
; (A shiny's Attack also has to keep its shiny bit.)
.gender_loop
	call .GetGender
	ld b, a
	ld a, [wMomOldGender]
	cp b
	jr nz, .lower_attack
	ld a, [wMomWasShiny]
	and a
	jr z, .gender_ok
	ld a, MON_DVS
	call GetPartyParamLocation
	bit SHINY_ATK_BIT, [hl]
	jr nz, .gender_ok
.lower_attack
	ld a, MON_DVS
	call GetPartyParamLocation
	ld a, [hl]
	cp $10
	jr c, .gender_ok ; can't go lower
	sub $10
	ld [hl], a
	jr .gender_loop
.gender_ok

; did anything change?
	ld a, MON_DVS
	call GetPartyParamLocation
	ld a, [wMomOldDVs]
	cp [hl]
	jr nz, .changed
	inc hl
	ld a, [wMomOldDVs + 1]
	cp [hl]
	jr nz, .changed
	ld a, [wMomWasShiny]
	and a
	jr z, .already
	ld a, [wMomDVChoice]
	cp MOMDV_ATTACK
	jr z, .already
	ld hl, .ShinyText
	jp PrintText

.already
	ld hl, MomAlreadyMaxedText
	jp PrintText

.changed
	call MomRecalcStats
	ld hl, .TrainedText
	call PrintText
	ld a, [wMomWasShiny]
	and a
	ret z
	ld a, [wMomDVChoice]
	cp MOMDV_ALL
	ret nz
	ld hl, .ShinyKeptText
	jp PrintText

.MaxAttack:
	set 4, [hl]
	set 5, [hl]
	set 6, [hl]
	set 7, [hl]
	ret

.MaxDefense:
	push af
	ld a, [hl]
	or $0f
	ld [hl], a
	pop af
	ret

.MaxSpeed:
	inc hl
	set 4, [hl]
	set 5, [hl]
	set 6, [hl]
	set 7, [hl]
	dec hl
	ret

.MaxSpecial:
	inc hl
	push af
	ld a, [hl]
	or $0f
	ld [hl], a
	pop af
	dec hl
	ret

.GetGender:
; a = 0 female, 1 male, 2 genderless
	ld a, PARTYMON
	ld [wMonType], a
	farcall GetGender
	ret nc
	ld a, 2
	ret

.MenuHeader:
	db MENU_BACKUP_TILES ; flags
	menu_coords 0, 0, 19, 8
	dw .MenuData
	db 1 ; default option

.MenuData:
	db STATICMENU_CURSOR ; flags
	dn 3, 2 ; rows, columns
	db 9 ; spacing
	dba .Text
	dbw BANK(@), NULL

.Text:
	db "ATTACK@"
	db "DEFENSE@"
	db "SPEED@"
	db "SPECIAL@"
	db "ALL@"
	db "CANCEL@"

.WhichMonText:
	text "Which #MON"
	line "should I train?"
	done

.UnownText:
	text "UNOWN's shape"
	line "depends on its"
	cont "potential."

	para "Better leave it"
	line "just as it is!"
	prompt

.WhichStatText:
	text "Which stat should"
	line "I train?"
	done

.TrainedText:
	text_ram wStringBuffer1
	text "'s"
	line "potential is now"
	cont "at its peak!"
	prompt

.ShinyText:
	text "Training that"
	line "would dull its"
	cont "shine. I'll leave"
	cont "it be!"
	prompt

.ShinyKeptText:
	text "I left DEFENSE,"
	line "SPEED and SPECIAL"
	cont "alone so it keeps"
	cont "its shine!"
	prompt

MomAlreadyMaxedText:
	text_ram wStringBuffer1
	text " is"
	line "already at its"
	cont "best there!"
	prompt

; Move Relearner (the list and learning live in move_reminder.asm)

MomMoveReminder::
	ld hl, .WhichMonText
	call MomSelectMon
	jp c, MomFinishMon
	farcall MomMoveReminderSelected
	jp MomFinishMon

.WhichMonText:
	text "Which #MON"
	line "should remember"
	cont "a move?"
	done

; Max Stat Exp

MomMaxStatExp::
	call .Service
	jp MomFinishMon

.Service:
	ld hl, .WhichMonText
	call MomSelectMon
	ret c
	ld a, MON_STAT_EXP
	call GetPartyParamLocation
	ld b, NUM_EXP_STATS * 2
	ld c, 0
.loop
	ld a, [hl]
	cp $ff
	jr z, .next
	inc c
	ld [hl], $ff
.next
	inc hl
	dec b
	jr nz, .loop
	ld a, c
	and a
	jr nz, .changed
	ld hl, MomAlreadyMaxedText
	jp PrintText

.changed
	call MomRecalcStats
	ld hl, .DoneText
	jp PrintText

.WhichMonText:
	text "Which #MON"
	line "should I toughen"
	cont "up?"
	done

.DoneText:
	text_ram wStringBuffer1
	text "'s"
	line "STAT EXP is now"
	cont "at the max!"
	prompt

; Max happiness

MomMaxHappiness::
	call .Service
	jp MomFinishMon

.Service:
	ld hl, .WhichMonText
	call MomSelectMon
	ret c
	ld a, MON_HAPPINESS
	call GetPartyParamLocation
	ld a, [hl]
	inc a
	jr z, .already ; already 255
	ld [hl], $ff
	ld hl, .DoneText
	jp PrintText

.already
	ld hl, .AlreadyText
	jp PrintText

.WhichMonText:
	text "Which #MON"
	line "needs some love?"
	done

.DoneText:
	text_ram wStringBuffer1
	text " looks"
	line "so happy now!"
	prompt

.AlreadyText:
	text_ram wStringBuffer1
	text " already"
	line "adores you!"
	prompt

; Set the day and time

MomChangeDayTime::
; Uses the Restart Clock picker (day, hour, minute), which re-bases the
; game's day/hour/minute offsets against the cartridge clock.
	ld hl, .IntroText
	call PrintText
	farcall MomSetClock
	and a
	ret nz ; cancelled
	call UpdateTime
	call UpdateTimePals
	ld hl, .DoneText
	jp PrintText

.IntroText:
	text "Let's set the day"
	line "and time, dear."
	prompt

.DoneText:
	text "There! The clock"
	line "is all set."
	prompt

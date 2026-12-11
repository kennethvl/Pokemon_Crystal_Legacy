; Mom helps out in every Pokémon Center, for free:
; - MAX DVs:  raise a stat's DV (or all of them) to 15
; - STAT EXP: max out every Stat Exp value
; - HAPPY:    max out happiness
; - MOVES:    relearn level-up moves, the base form's Egg moves and tutor moves
; - DAY/TIME: set the day of the week, hour and minute
; - TRAIN:    battle Mom's six Splash-only Blissey, at your party's top level
; - DECOR:    ask Mom to order any decoration you don't have yet

; Box layout (same for the active box sBox and the stored boxes)
MOMBOX_SPECIES EQU 1
MOMBOX_MONS    EQU MOMBOX_SPECIES + MONS_PER_BOX + 1
MOMBOX_OTS     EQU MOMBOX_MONS + MONS_PER_BOX * BOXMON_STRUCT_LENGTH
MOMBOX_NICKS   EQU MOMBOX_OTS + MONS_PER_BOX * NAME_LENGTH

; picker scratch: box index, slot index, number to print
wMomPickBox  EQUS "wStringBuffer5"
wMomPickSlot EQUS "(wStringBuffer5 + 1)"
wMomPickNum  EQUS "(wStringBuffer5 + 2)"
wMomTmpService EQUS "(wStringBuffer5 + 3)"
wMomTmpRatio   EQUS "(wStringBuffer5 + 4)"
wMomTmpShiny   EQUS "(wStringBuffer5 + 5)"
wMomTmpFemale  EQUS "(wStringBuffer5 + 6)"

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
	ifequal 6, .Spar
	ifequal 7, .Decor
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

.Decor:
	writetext PokecenterMomDecorText
	promptbutton
	special MomDecorOrder
	sjump .Menu

.Spar:
	writetext PokecenterMomSparText
	yesorno
	iffalse .Menu
	closetext
	winlosstext PokecenterMomSparWinText, PokecenterMomSparLossText
	loadtrainer MOMTRAINER, MOM_SPAR
	loadvar VAR_BATTLETYPE, BATTLETYPE_CANLOSE
	startbattle
	reloadmapafterbattle
	opentext
	writetext PokecenterMomSparAfterText
	waitbutton
	closetext
	end

.MenuHeader:
	db MENU_BACKUP_TILES ; flags
	menu_coords 0, 0, 19, 10
	dw .MenuData
	db 1 ; default option

.MenuData:
	db STATICMENU_CURSOR ; flags
	dn 4, 2 ; rows, columns
	db 9 ; spacing
	dba .Text
	dbw BANK(@), NULL

.Text:
	db "MAX DVs@"
	db "STAT EXP@"
	db "HAPPY@"
	db "MOVES@"
	db "DAY/TIME@"
	db "TRAIN@"
	db "DECOR@"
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

PokecenterMomDecorText:
	text "I can order any"
	line "decoration for"
	cont "your room, dear!"
	done

PokecenterMomSparText:
	text "My BLISSEY will"
	line "match your"
	cont "strongest #MON."

	para "Want to train with"
	line "me, dear?"
	done

PokecenterMomSparWinText::
	text "My, you've gotten"
	line "so strong!"
	done

PokecenterMomSparLossText:
	text "Don't push your-"
	line "self too hard!"
	done

PokecenterMomSparAfterText:
	text "Come train with me"
	line "anytime, dear!"
	done

PokecenterMomByeText:
	text "Take care, dear!"
	line "Don't forget to"
	cont "call me!"
	done

; Mom's per-Pokémon services
	const_def 1
	const MOMSERVICE_MAX_DVS
	const MOMSERVICE_STAT_EXP
	const MOMSERVICE_HAPPY
	const MOMSERVICE_MOVES

MomServiceLoop:
; Some services leave a full-screen menu backup on the window stack (the
; move list's FadeToMenu is never popped). That's harmless once per
; conversation, but this loop runs many services in one, so the window
; stack is cleared before each pick; otherwise it overflows its 4 KB and
; corrupts memory. Nothing else is on the stack while Mom's text is open.
; a = MOMSERVICE_*, hl = "which Pokémon" text, de = routine (this bank)
; run on each picked Pokémon, as party mon wCurPartyMon with its nickname
; in wStringBuffer1. Asks PARTY or BOX once, then keeps offering Pokémon
; from the same place (cursor on the last one) until the player backs out.
; A boxed Pokémon is swapped into party slot 1 while the routine runs.
	push hl
	push af
	ld a, BANK(sMomService)
	call OpenSRAM
	pop af
	ld [sMomService], a
	ld a, e
	ld [sMomServiceRoutine], a
	ld a, d
	ld [sMomServiceRoutine + 1], a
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
	ret

.party
	ld a, 1
	ld [wPartyMenuCursor], a
.party_loop
	call ClearWindowData ; drop any menu backups left by the last service
	ld b, PARTYMENUACTION_MOM_SERVICE
	farcall SelectTradeOrDayCareMon
	ret c
	call .RunService
	jr .party_loop

.box
	call ClearWindowData
	ld a, [wCurBox]
	ld [wMomPickBox], a
	call MomPickBoxMon
.box_loop
	call ReturnToMapWithSpeechTextbox
	ret c
	call MomSwapInBoxMon
	call .RunService
	call MomFinishMon
	call ClearWindowData ; drop any menu backups left by the last service
	call MomPickBoxMon.Reenter
	jr .box_loop

.RunService:
	ld a, [wCurPartySpecies]
	cp EGG
	jr z, .egg
	call GetCurNickname
	xor a ; PARTYMON
	ld [wMonType], a
	ld a, BANK(sMomServiceRoutine)
	call OpenSRAM
	ld a, [sMomServiceRoutine]
	ld l, a
	ld a, [sMomServiceRoutine + 1]
	ld h, a
	call CloseSRAM
	jp hl

.egg
	ld hl, .EggText
	jp PrintText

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

MomGetService:
; a = MOMSERVICE_* being offered
	ld a, BANK(sMomService)
	call OpenSRAM
	ld a, [sMomService]
	jp CloseSRAM

MomIsServiceDone::
; de = party mon struct (WRAM) -> carry if the current service can't
; improve it any further
	call MomGetService
	ld c, a
	; fallthrough

MomIsServiceDoneC:
; de = mon struct (WRAM or open SRAM), c = MOMSERVICE_* -> carry if done
	ld a, c
	cp MOMSERVICE_STAT_EXP
	jr z, .stat_exp
	cp MOMSERVICE_HAPPY
	jr z, .happy
	cp MOMSERVICE_MAX_DVS
	jr z, .dvs
.no
	and a
	ret

.yes
	scf
	ret

.happy
	ld hl, MON_HAPPINESS
	add hl, de
	ld a, [hl]
	inc a
	jr z, .yes
	jr .no

.stat_exp
	ld hl, MON_STAT_EXP
	add hl, de
	ld b, NUM_EXP_STATS * 2
.stat_exp_loop
	ld a, [hli]
	inc a
	jr nz, .no
	dec b
	jr nz, .stat_exp_loop
	jr .yes

.dvs
; Done when every DV is where MAX DVs (ALL) would put it: 15, except that
; a shiny keeps Defense/Speed/Special at 10 and a female keeps Attack low
; enough to stay female (and a shiny's Attack keeps its shiny bit).
	ld a, [de] ; species
	cp UNOWN
	jr z, .no
	push de
	dec a
	ld hl, BaseData + BASE_GENDER
	ld bc, BASE_DATA_SIZE
	call AddNTimes
	ld a, BANK(BaseData)
	call GetFarByte
	ld [wMomTmpRatio], a
	pop de
	ld hl, MON_DVS
	add hl, de
	ld a, [hli]
	ld d, a ; Attack | Defense
	ld e, [hl] ; Speed | Special

	ld b, $ff ; target Speed | Special
	ld c, $0f ; target Defense
	xor a
	ld [wMomTmpShiny], a
	bit SHINY_ATK_BIT, d
	jr z, .got_shiny
	ld a, d
	and $0f
	cp SHINY_DEF_VAL
	jr nz, .got_shiny
	ld a, e
	cp SHINY_SPD_VAL << 4 | SHINY_SPC_VAL
	jr nz, .got_shiny
	ld b, SHINY_SPD_VAL << 4 | SHINY_SPC_VAL
	ld c, SHINY_DEF_VAL
	ld a, TRUE
	ld [wMomTmpShiny], a
.got_shiny

	xor a
	ld [wMomTmpFemale], a
	ld a, [wMomTmpRatio]
	cp GENDER_UNKNOWN
	jr z, .got_gender
	and a ; GENDER_F0
	jr z, .got_gender
	cp GENDER_F100
	jr z, .got_gender
	ld h, a
	ld a, d
	and $f0
	ld l, a
	ld a, e
	swap a
	and $0f
	or l ; gender value: female if <= ratio
	cp h
	jr z, .female
	jr nc, .got_gender
.female
	ld a, TRUE
	ld [wMomTmpFemale], a
.got_gender

	ld h, $f0 ; target Attack << 4
.atk_loop
	ld a, [wMomTmpFemale]
	and a
	jr z, .atk_gender_ok
	ld a, b
	swap a
	and $0f
	or h
	ld l, a
	ld a, [wMomTmpRatio]
	cp l
	jr c, .lower
.atk_gender_ok
	ld a, [wMomTmpShiny]
	and a
	jr z, .atk_ok
	bit SHINY_ATK_BIT, h
	jr nz, .atk_ok
.lower
	ld a, h
	and a
	jr z, .atk_ok
	sub $10
	ld h, a
	jr .atk_loop
.atk_ok
	ld a, h
	or c
	cp d
	jp nz, .no
	ld a, e
	cp b
	jp nz, .no
	scf
	ret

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
; Pick a box (cursor starts on box wMomPickBox), then a Pokémon in it.
; Returns carry if cancelled.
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
	ld a, [wMomPickBox]
	ld hl, .BoxMenuHeader
	call .RunMenu
	ret c
	dec a
	ld [wMomPickBox], a
	xor a
	ld [wMomPickSlot], a

; list the box's Pokémon
.pick_mon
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
	ld a, [wMomPickSlot]
	ld hl, .MonMenuHeader
	call .RunMenu
	jr c, .pick_box
	dec a
	ld [wMomPickSlot], a
	and a
	ret

.Reenter:
; Back to the Pokémon list of box wMomPickBox, cursor on wMomPickSlot.
	farcall BlankScreen
	jr .pick_mon

.RunMenu:
; hl = menu header, a = index (from 0) to put the cursor on;
; returns carry on cancel, else a = selection
	push af
	call CopyMenuHeader
	pop af
	ld b, 0 ; scroll
	cp 8 ; rows
	jr c, .got_scroll
	sub 8 - 1
	ld b, a
	ld a, 8 - 1
.got_scroll
	inc a
	ld [wMenuCursorPosition], a
	ld a, b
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
; "DONE" if the current service can't improve it further, else its level
	push de
	call MomGetService
	ld [wMomTmpService], a
	ld a, [wMenuSelection]
	dec a
	ld c, a
	ld a, [wMomPickBox]
	ld de, MOMBOX_SPECIES
	ld l, 1
	call MomGetBoxMonField
	ld a, b
	call OpenSRAM
	ld a, [hl]
	call CloseSRAM
	cp EGG
	jr z, .print_level
	ld a, [wMenuSelection]
	dec a
	ld c, a
	ld a, [wMomPickBox]
	ld de, MOMBOX_MONS
	ld l, BOXMON_STRUCT_LENGTH
	call MomGetBoxMonField
	ld a, b
	call OpenSRAM
	ld d, h
	ld e, l
	ld a, [wMomTmpService]
	ld c, a
	call MomIsServiceDoneC
	call CloseSRAM
	jr nc, .print_level
	pop hl
	ld de, .DoneString
	jp PlaceString

.DoneString:
	db "DONE@"

.print_level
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
	ld a, MOMSERVICE_MAX_DVS
	ld hl, .WhichMonText
	ld de, .Service
	jp MomServiceLoop

.Service:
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
	ld a, MOMSERVICE_MOVES
	ld hl, .WhichMonText
	ld de, .Service
	jp MomServiceLoop

.Service:
	farcall MomMoveReminderSelected
	ret

.WhichMonText:
	text "Which #MON"
	line "should remember"
	cont "a move?"
	done

; Max Stat Exp

MomMaxStatExp::
	ld a, MOMSERVICE_STAT_EXP
	ld hl, .WhichMonText
	ld de, .Service
	jp MomServiceLoop

.Service:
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
	ld a, MOMSERVICE_HAPPY
	ld hl, .WhichMonText
	ld de, .Service
	jp MomServiceLoop

.Service:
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

; Mom helps out in every Pokémon Center, for free:
; - MAX DVs:  raise a stat's DV (or all of them) to 15
; - STAT EXP: max out every Stat Exp value
; - HAPPY:    max out happiness
; - MOVES:    relearn level-up moves, the base form's Egg moves and tutor moves
; - SET DAY:  change the day of the week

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
	special MomChangeDay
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
	db "SET DAY@"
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

; Common start for the per-Pokémon services: print hl, pick a party mon.
; Returns carry if cancelled, or (after explaining) for an Egg.
MomSelectMon:
	call PrintText
	farcall SelectMonFromParty
	ret c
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

; Max Stat Exp

MomMaxStatExp::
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

; Set the day of the week

MomChangeDay::
; The weekday is (wStartDay + RTC day count) mod 7, so moving wStartDay
; forward by 1-6 days changes it. Days only move forward, so daily events
; see a new day.
	call UpdateTime
	call GetWeekday
	ld [wMomOldDVs], a ; current weekday
	call .LoadDayName
	ld hl, .WhichDayText
	call PrintText
	ld hl, .MenuHeader
	call LoadMenuHeader
	call _2DMenu
	push af
	call CloseWindow
	pop af
	ret c
	cp SATURDAY + 2
	ret nc
	dec a ; SUNDAY-SATURDAY
	ld b, a
	ld a, [wMomOldDVs]
	ld c, a
	ld a, b
	sub c
	jr nc, .got_days
	add 7
.got_days
	and a
	jr nz, .change
	ld a, b
	call .LoadDayName
	ld hl, .SameDayText
	jp PrintText

.change
	ld c, a
	ld a, [wStartDay]
	add c
; keep wStartDay small; 140 days is a whole number of weeks and the
; game's day counters wrap at 140
	cp 140
	jr c, .no_wrap
	sub 140
.no_wrap
	ld [wStartDay], a
	call UpdateTime
	call GetWeekday
	call .LoadDayName
	ld hl, .ChangedText
	jp PrintText

.LoadDayName:
; copy the name of weekday a into wStringBuffer3
	ld hl, .DayNames
	call GetNthString
	ld de, wStringBuffer3
	ld bc, 10
	jp CopyBytes

.DayNames:
	db "SUNDAY@"
	db "MONDAY@"
	db "TUESDAY@"
	db "WEDNESDAY@"
	db "THURSDAY@"
	db "FRIDAY@"
	db "SATURDAY@"

.MenuHeader:
	db MENU_BACKUP_TILES ; flags
	menu_coords 0, 0, 13, 10
	dw .MenuData
	db 1 ; default option

.MenuData:
	db STATICMENU_CURSOR ; flags
	dn 4, 2 ; rows, columns
	db 5 ; spacing
	dba .Text
	dbw BANK(@), NULL

.Text:
	db "SUN@"
	db "MON@"
	db "TUE@"
	db "WED@"
	db "THU@"
	db "FRI@"
	db "SAT@"
	db "CANCEL@"

.WhichDayText:
	text "Today is"
	line "@"
	text_ram wStringBuffer3
	text "."

	para "Which day would"
	line "you like it to be?"
	done

.SameDayText:
	text "It's already"
	line "@"
	text_ram wStringBuffer3
	text "!"
	prompt

.ChangedText:
	text "There! It's now"
	line "@"
	text_ram wStringBuffer3
	text "."
	prompt

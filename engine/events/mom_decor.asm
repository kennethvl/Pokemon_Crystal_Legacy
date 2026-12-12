; Mom's DECOR service: ask Mom to order any decoration you don't have yet.
; She lists them with what each order costs, takes the money and has it
; sent to your room.

; list of decorations to offer: count, DECO_* ids, -1 (as a scrolling menu)
wMomDecorList EQUS "wd002"
; the decoration being ordered (past the end of the longest list)
wMomDecorPick EQUS "(wd002 + 64)"

MomDecorOrder:
	call FadeToMenu
	farcall BlankScreen
	xor a
	ld [wMenuScrollPositionBackup], a
	ld a, 1
	ld [wMenuCursorPositionBackup], a
.loop
	call MomDecor_BuildList
	jr z, .all_owned
	call PlaceMoneyTopRight
	call UpdateSprites
	ld hl, .MenuHeader
	call CopyMenuHeader
	ld a, [wMenuCursorPositionBackup]
	ld [wMenuCursorPosition], a
	ld a, [wMenuScrollPositionBackup]
	ld [wMenuScrollPosition], a
	call ScrollingMenu
	ld a, [wMenuScrollPosition]
	ld [wMenuScrollPositionBackup], a
	ld a, [wMenuCursorY]
	ld [wMenuCursorPositionBackup], a
	call SpeechTextbox
	ld a, [wMenuJoypad]
	cp B_BUTTON
	jr z, .done
	ld a, [wMenuSelection]
	cp -1 ; CANCEL
	jr z, .done
	ld [wMomDecorPick], a
	call MomDecor_Order
	jr .loop

.all_owned
	call SpeechTextbox
	ld hl, MomDecorAllOwnedText
	call PrintText
.done
	call CloseSubmenu
	ret

.MenuHeader:
	db MENU_BACKUP_TILES ; flags
	menu_coords 1, 3, SCREEN_WIDTH - 1, TEXTBOX_Y - 1
	dw .MenuData
	db 1 ; default option

.MenuData:
	db SCROLLINGMENU_DISPLAY_ARROWS ; flags
	db 4, 8 ; rows, columns
	db SCROLLINGMENU_ITEMS_NORMAL ; item format
	dbw 0, wMomDecorList
	dba DecorationMenuFunction
	dba MomDecor_PrintPrice
	dbw 0, NULL

MomDecor_Order:
	ld a, [wMomDecorPick]
	ld hl, wStringBuffer1
	call GetDecorationName
	ld a, [wMomDecorPick]
	call MomDecor_GetPrice
	ld hl, MomDecorAskText
	call PrintText
	call YesNoBox
	ret c
	ld de, wMoney
	ld bc, hMoneyTemp
	farcall CompareMoney ; bank 5
	jr c, .no_money
	ld de, wMoney
	ld bc, hMoneyTemp
	farcall TakeMoney
	ld a, [wMomDecorPick]
	ld b, SET_FLAG
	call DecorationFlagAction
	call WaitSFX
	ld de, SFX_TRANSACTION
	call PlaySFX
	ld hl, MomDecorOrderedText
	jp PrintText

.no_money
	ld hl, MomDecorNoMoneyText
	jp PrintText

MomDecor_BuildList:
; Fill wMomDecorList with every decoration not owned yet.
; Returns z if there are none.
	ld hl, wMomDecorList
	xor a
	ld [hli], a
	ld de, MomDecorPrices
.loop
	ld a, [de]
	cp -1
	jr z, .done
	push de
	push hl
	ld b, CHECK_FLAG
	call DecorationFlagAction
	ld a, c
	and a
	pop hl
	pop de
	jr nz, .next ; already owned
	ld a, [de]
	ld [hli], a
	ld a, [wMomDecorList]
	inc a
	ld [wMomDecorList], a
.next
	inc de
	inc de
	inc de
	jr .loop

.done
	ld [hl], -1
	ld a, [wMomDecorList]
	and a
	ret

MomDecor_PrintPrice:
; Scrolling menu function: the order price under the decoration's name.
	ld a, [wMenuSelection]
	cp -1
	ret z
	push de
	call MomDecor_GetPrice
	pop hl
	ld bc, SCREEN_WIDTH + 10
	add hl, bc
	ld de, hMoneyTemp
	lb bc, PRINTNUM_MONEY | 3, 6
	jp PrintNum

MomDecor_GetPrice:
; Put the price of decoration a in hMoneyTemp (3 bytes, big-endian).
	ld hl, MomDecorPrices
	ld c, a
.loop
	ld a, [hli]
	cp -1
	jr z, .not_found
	cp c
	jr z, .found
	inc hl
	inc hl
	jr .loop

.found
	ld a, [hli]
	ld e, a
	ld d, [hl]
	jr .store

.not_found
	ld de, 0
.store
	xor a
	ldh [hMoneyTemp], a
	ld a, d
	ldh [hMoneyTemp + 1], a
	ld a, e
	ldh [hMoneyTemp + 2], a
	ret

mom_decor: MACRO
	db DECO_\1
	dw \2 ; price
ENDM

MomDecorPrices:
; in the order Mom lists them
	mom_decor FEATHERY_BED,        3000
	mom_decor PINK_BED,            3000
	mom_decor POLKADOT_BED,        3000
	mom_decor PIKACHU_BED,         5000
	mom_decor RED_CARPET,          2000
	mom_decor BLUE_CARPET,         2000
	mom_decor YELLOW_CARPET,       2000
	mom_decor GREEN_CARPET,        2000
	mom_decor MAGNAPLANT,          3000
	mom_decor TROPICPLANT,         3000
	mom_decor JUMBOPLANT,          4000
	mom_decor TOWN_MAP,            1000
	mom_decor PIKACHU_POSTER,      1500
	mom_decor CLEFAIRY_POSTER,     1500
	mom_decor JIGGLYPUFF_POSTER,   1500
	mom_decor FAMICOM,             2000
	mom_decor SNES,                3000
	mom_decor N64,                 5000
	mom_decor VIRTUAL_BOY,         4000
	mom_decor PIKACHU_DOLL,        5000
	mom_decor SURF_PIKACHU_DOLL,   8000
	mom_decor CLEFAIRY_DOLL,       3000
	mom_decor JIGGLYPUFF_DOLL,     3000
	mom_decor BULBASAUR_DOLL,      3000
	mom_decor CHARMANDER_DOLL,     3000
	mom_decor SQUIRTLE_DOLL,       3000
	mom_decor POLIWAG_DOLL,        3000
	mom_decor DIGLETT_DOLL,        3000
	mom_decor STARMIE_DOLL,        3000
	mom_decor MAGIKARP_DOLL,       3000
	mom_decor ODDISH_DOLL,         3000
	mom_decor GENGAR_DOLL,         3000
	mom_decor SHELLDER_DOLL,       3000
	mom_decor GRIMER_DOLL,         3000
	mom_decor VOLTORB_DOLL,        3000
	mom_decor WEEDLE_DOLL,         3000
	mom_decor UNOWN_DOLL,          3000
	mom_decor GEODUDE_DOLL,        3000
	mom_decor MACHOP_DOLL,         3000
	mom_decor TENTACOOL_DOLL,      3000
	mom_decor BIG_SNORLAX_DOLL,   15000
	mom_decor BIG_ONIX_DOLL,      15000
	mom_decor BIG_LAPRAS_DOLL,    15000
	mom_decor SILVER_TROPHY_DOLL, 30000
	mom_decor GOLD_TROPHY_DOLL,   50000
	db -1

MomDecorAskText:
	text_ram wStringBuffer1
	text "?"
	line "That's ¥@"
	text_decimal hMoneyTemp, 3, 6
	text ". OK?"
	done

MomDecorOrderedText:
	text "I've ordered it!"
	line "It'll be sent to"
	cont "your room, dear."
	prompt

MomDecorNoMoneyText:
	text "Oh, you can't"
	line "afford that, dear."
	prompt

MomDecorAllOwnedText:
	text "You already have"
	line "every decoration!"
	prompt

//----------------------------------------------------------
//
// Initial attempt at an 8-way scroller
//
// Code by Paul Tankard (HexTank)
//
// If any of this code is used in your own production,
// a thanks would be appreciated.
//
// Twitter : @HexTank
// Github  : https://github.com/HexTank/ScrollerC64
//
//----------------------------------------------------------
.filenamespace hextank_scroller
:BasicUpstart2(mainStartup)

//----------------------------------------------------------
//				Variables
//----------------------------------------------------------	
// copy of pointer to map which is clobered.
.var temp_map_ptr = $2
.var temp_map_ptr_h = $3

// signed values for movement along axis
.var x_dir = $10
.var y_dir = $11
.var x_map_min = $12
.var y_map_min = $13
.var x_map_max = $14
.var y_map_max = $15

// pointer to start of map
.var map_ptr = $20
.var map_ptr_h = $21

// 24bit values for map positions, 16 sub pixels.
.var camera_pos_x_s = $22
.var camera_pos_y_s = $23
.var camera_pos_x = $24
.var camera_pos_y = $25
.var camera_pos_x_h = $26
.var camera_pos_y_h = $27

.var map_x_adjust = $2c
.var map_y_table = $2d

.var cur_x_align = $28
.var cur_y_align = $29
.var last_x_align = $2a
.var last_y_align = $2b
.var last_x_char = $16
.var last_y_char = $17
.var last_x_char_h = $18
.var last_y_char_h = $19

.var map_width = $1c
.var map_height = $1d
.var map_stride_lo = $1e
.var map_stride_hi = $1f

.var ztmp1 = $1a
.var ztmp2 = $1b
.var ztmp3 = $42

.var last = $43

// map assets
.var mapfile = LoadBinary("scroller.map")
.var chrfile = LoadBinary("scroller.chr")

//----------------------------------------------------------

//----------------------------------------------------------
//				Main Startup Code
//----------------------------------------------------------

mainStartup:
		* = mainStartup "Main Startup"

		sei

		// clear vars
		lda #0
		ldx #last
		sta $0,x
		dex
		cpx #1
		bne * - 5

		lda #$ff
		sta last_x_align
		sta last_y_align
		sta last_x_char
		sta last_y_char
		sta last_x_char_h
		sta last_y_char_h

		lda mapdata+0
		sta map_width
		lda mapdata+1
		sta map_height
		lda mapdata+2
		sta map_stride_lo
		lda mapdata+3
		sta map_stride_hi

		lda #$20
		sta x_dir
		lda #1
		sta x_map_min
		lda map_width
		sec
		sbc #20
		sta x_map_max

		lda #$07
		sta y_dir
		lda #1
		sta y_map_min
		lda map_height
		sec
		sbc #11
		sta y_map_max

		lda #1
		sta camera_pos_x
		sta camera_pos_y

		lda #<(mapdata+4)
		sta map_ptr
		lda #>(mapdata+4)
		sta map_ptr_h

		lda #0
		sta ztmp1
		sta ztmp2
		ldy #0
		sta map_y_table, y
		iny
		sta map_y_table, y
		iny
		ldx map_height
		dex
		beq !moff_done+
!moff:	clc
		lda ztmp1
		adc map_stride_lo
		sta ztmp1
		sta map_y_table, y
		iny
		lda ztmp2
		adc map_stride_hi
		sta ztmp2
		sta map_y_table, y
		iny		
		dex
		bne !moff-
!moff_done:



		lda #$18
		sta $d018
		jmp	main


		* = $4000
main:
		lda #GREEN
        sta $d020
		
		// Wait for status panel start
		lda $d011
		ldx #(20*8)+44	// rows * pixels + start offset
		cpx $d012
		bcs * - 3
		cmp #$15
		beq !blank+
!nobadline:
		ora #$07
		sta $d011
		nop
		ldx #5
		dex
		bpl * - 1
!blank:		
		// reset scroll registers
		lda #$17
		sta $d011
		lda #$07
		sta $d016
		lda #$f8
		sta $d018


		// move the camera variables
		ldy #0
		jsr move_camera_axis
		ldy #1
		jsr move_camera_axis


		lda camera_pos_x_s
		and #$80
		sta cur_x_align
		lda camera_pos_y_s
		and #$80
		sta cur_y_align

		lda camera_pos_x
		cmp last_x_char
		bne !redraw+
		lda camera_pos_x_h
		cmp last_x_char_h
		bne !redraw+
		lda camera_pos_y
		cmp last_y_char
		bne !redraw+
		lda camera_pos_y_h
		cmp last_y_char_h
		bne !redraw+
		lda cur_x_align
		cmp last_x_align
		bne !redraw+
		lda cur_y_align
		cmp last_y_align
		bne !redraw+
		jmp !scroll_only+

!redraw:
		lda camera_pos_x
		sta last_x_char
		lda camera_pos_x_h
		sta last_x_char_h
		lda camera_pos_y
		sta last_y_char
		lda camera_pos_y_h
		sta last_y_char_h
		lda cur_x_align
		sta last_x_align
		lda cur_y_align
		sta last_y_align

		clc
		lda #<(mapdata+4)
		adc camera_pos_x
		sta map_ptr
		lda #>(mapdata+4)
		adc camera_pos_x_h
		sta map_ptr_h

		ldy #0		
		lda camera_pos_y
		asl 
		tay
		clc
		lda map_ptr
		adc map_y_table, y
		sta map_ptr
		iny
		lda map_ptr_h
		adc map_y_table, y
		sta map_ptr_h

		lda cur_x_align
		beq !adjust_zero+
		lda #1
!adjust_zero:
		sta map_x_adjust

        lda #WHITE
        sta $d020

        ldx #0
        bit cur_y_align
        bpl !skip+
        ldx #40	
!skip:
		lda map_ptr
		sta temp_map_ptr
		lda map_ptr_h
		sta temp_map_ptr_h
		clc		
		ldy #0
		lda (temp_map_ptr), y
		ldy map_x_adjust
		adc #2

		bit cur_x_align
		bmi !use_right+
		jsr chrCopyChain_L
		jmp !blit_done+
!use_right:
		jsr chrCopyChain_R
!blit_done:

		jsr update_scroll_regs
		jmp finish_frame

!scroll_only:
		lda #WHITE
		sta $d020
		jsr wait_status_end
		jsr update_scroll_regs
		jmp finish_frame


update_scroll_regs:
		lda camera_pos_x_s
		lsr
		lsr
		lsr
		lsr		
		and #7		
		eor #7
		sta $d016

		lda camera_pos_y_s
		lsr
		lsr
		lsr
		lsr
		and #7	
		eor #7
		ora #$10		// DEN on, RSEL/RST8 off (frame-start base $17)
		sta $d011

		lda #$18
		sta $d018
		rts


// Wait until the status panel has finished (raster line 251).
wait_status_end:
		ldx #250
!wait_status:
		cpx $d012
		bcs !wait_status-
		rts


finish_frame:
		lda #WHITE
		sta $d020

		ldx #20
!wait_top1:
		cpx $d012
		bcc !wait_top1-
!wait_top2:
		cpx $d012
		bcs !wait_top2-

		lda #YELLOW
		bit cur_x_align
		bpl !border_done+
		lda #BLACK
!border_done:
		sta $d020

		ldx #35
!wait_green1:
		cpx $d012
		bcc !wait_green1-
!wait_green2:
		cpx $d012
		bcs !wait_green2-
		jmp main

//----------------------------------------------------------
//
// Functions
//
//----------------------------------------------------------

move_camera_axis:
		clc
		ldx #0
		lda x_dir,y
		bpl * + 3
		dex
		adc camera_pos_x_s,y
		sta camera_pos_x_s,y
		txa
		adc camera_pos_x,y
		sta camera_pos_x,y
		txa
		adc camera_pos_x_h,y
		sta camera_pos_x_h,y

		lda camera_pos_x,y
		cmp x_map_max,y
		bpl !flip+
		cmp x_map_min,y
		bpl !ok+
!flip:	lda #$ff
		eor x_dir,y
		clc
		adc #1
		sta x_dir,y
!ok:	rts


//----------------------------------------------------------
//
// Code generators
//
//----------------------------------------------------------

chrCopyChain_L:	GenerateBlitCode($0400, ADC_IMM, temp_map_ptr, temp_map_ptr, 0, 0)
chrCopyChain_R:	GenerateBlitCode($0400, ADC_IMM, temp_map_ptr, temp_map_ptr, 7, 10)


//----------------------------------------------------------
//
// Macros
//
//----------------------------------------------------------

.macro GenerateBlitCode(addr, op, byte, edgebyte, lda_pos_s1, lda_pos_s2) {
	cpx #0										//	   [2](2)
	clc 										//	   [2](1)
	bne !do_y_fudge+							//	   [3](2)
	jmp !no_y_fudge+							//	   [3](3)
!do_y_fudge:
	GenerateRowBlitCode(addr, 0, op, edgebyte, 1, lda_pos_s1)
	GenerateNextMapRowCode()
	
!no_y_fudge: 
	.for(var cy=0; cy<20; cy+=2 ) {
		GenerateRowBlitCode(addr, cy, op, byte, 2, lda_pos_s2)
		.if(cy!=18) {
			GenerateNextMapRowCode()
		}
	}
	rts
}

// code bytes = 21
.macro GenerateNextMapRowCode() {
	clc										
	lda temp_map_ptr						//	   [3](2)
	adc map_stride_lo						//	   [3](2)
	sta temp_map_ptr						//	   [3](2)
	lda temp_map_ptr_h						//	   [3](2)
	adc map_stride_hi						// 	   [3](2)
	sta temp_map_ptr_h						//	   [3](2)
	ldy #0									//	   [2](2)
	lda (temp_map_ptr), y					//	   [5](2)
	adc #2									//	   [2](2)
	ldy map_x_adjust						//	   [2](2)
}

.macro GenerateRowBlitCode(addr, row, op, byte, slice, lda_pos) {
	.for(var cx=0; cx<40; cx+=2 ) {
		.if(slice==1) {
			.if(lda_pos == 0) {
				.byte LDA_IZPY, temp_map_ptr	// 0   [5](2)
			} else {
				.byte op, byte					// 0   [2](2)
			}
			.byte op, byte						// 2   [2](2)
			sta addr+cx							// 4   [5](3)
			.if(cx!=38) {
				.if(lda_pos == 7) {
					.byte LDA_IZPY, temp_map_ptr	// 7   [5](2)
				} else {
					.byte op, byte				// 7   [2](2)
				}
				.byte op, byte					// 9   [2](2)
				sta addr+cx+1					// 11  [5](3)
				iny								// 14  [2](1)				
			}
		}
		.if(slice==2) {
			.if(lda_pos == 0) {
				.byte LDA_IZPY, temp_map_ptr	// 0   [5](2)
			} else {
				.byte op, byte					// 0   [2](2)
			}
			sta addr+(row*40)+cx,x				// 2   [5](3)
			.byte op, byte						// 5   [2](2)
			sta addr+((row+1)*40)+cx,x			// 7   [5](3)
			.if(cx!=38) {
				.if(lda_pos == 10) {
					.byte LDA_IZPY, temp_map_ptr	// 10  [5](2)
				} else {
					.byte op, byte				// 10  [2](2)
				}
				sta addr+(row*40)+cx+1,x		// 12  [5](3)
				.byte op, byte					// 15  [2](2)
				sta addr+((row+1)*40)+cx+1,x	// 17  [5](3)
				iny								// 20  [2](1)
			}
		}
	}
}

//----------------------------------------------------------

// Map format: width, height, stride_lo, stride_hi, then tile bytes.
// Precondition: width >= 20, height >= 11; stride = width + 1.
			.align $100
mapdata:	* = mapdata "mapData"
			.fill mapfile.getSize(), mapfile.get(i)
			* = $2000
chrdata:	* = chrdata "chrData"
			.fill chrfile.getSize(), chrfile.get(i)
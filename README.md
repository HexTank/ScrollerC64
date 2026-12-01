# ScrollerC64
#### A first attempt at an 8-way scroller for the Commodore 64.

It is not the fastest, but [Sam's Journey](https://www.knightsofbytes.games/samsjourney) inspired it. I had planned a flip-screen game first.

I used [Kick-Assembler](http://www.theweb.dk/KickAssembler/Main.html#frontpage) and started programming the C64 for the first time.

- - - - 
#### How it works.

After seeing screenshots of Sam's Journey, I guessed, probably wrongly, that it used 2x2 character tiles with one colour per tile. After many attempts I had something that worked.

Below, tile means a 2x2 character set.

The idea is a table of instructions, one per tile, covering the 20x10 play area. That is 200 code blocks like this:
```
adc #2
sta $4000,x
adc #2
sta $4028,x
adc #2
sta $4001,x
adc #2
sta $4029,x
iny
```
The `sta $xxxx,x` instructions are in column-major order, so the map read address increments once per tile. The `,x` index shifts every tile down one character for Y scrolling.

The `adc #2` byte lets us change one instruction in the block to `lda ($2),y`, so the 16-bit map pointer can live at $2 and $3. A tile is 16 pixels wide, so the 0 or 8 pixel X bound decides whether the first or third `sta` gets patched.

So the tile data needs a different layout. Here are the source tiles:

![picture alt](https://raw.githubusercontent.com/HexTank/ScrollerC64/master/blocks.bmp "Normal tiles")

The first two tiles interleave, because the character index rises by 2 for each character in a tile.

![picture alt](https://raw.githubusercontent.com/HexTank/ScrollerC64/master/blocksswizzle.bmp "Swizzled tiles")

The first tile sits at character positions 0, 2, 4, 6; the second at 1, 3, 5, 7; the third at 8, 10, 12, 14; the fourth at 9, 11, 13, 15.

The map data uses the same interleaving. Instead of this:
```00110022...```

It looks like this:
```00110088...```

I use [Tiled Map Editor](http://www.mapeditor.org/) to build the map data.

At the end of each tile row, the map pointer advances to the next row:
```
lda $3
adc #$28	// LSB of map width
sta $3
lda $4
adc #$00	// MSB of map width
sta $4
ldy #0
lda ($3),y	// Preload a in case we're offset 8 pixels on the X axis
adc #2
ldy map_x_adjust
```
Self-modifying code sets the LSB and MSB at initialisation. The last four instructions also run before the character fill, so A is ready for the first two `adc #2` instructions.

`ldy map_x_adjust` offsets the first tile per row, for the halfway point of a 2x2 block at an 8-pixel X bound. This zero-page variable is 0 below 8 pixels and 1 below 16.

The same code handles colours: replace `adc #2` with `and #15` and point the colour map at $f and $10. Most operations are wasted, but the cycle count is about the same, and colour usually runs on the next frame, so it does not matter.

The first row at an 8-pixel Y bound is a special case. It works like the above, but we skip it at a 0 bound so the map pointers stay correct:

```
adc #2
adc #2
sta $4000
adc #2
adc #2
sta $4001
iny
```
Change the first and third `adc` instructions. The `,x` offset is not used here.

Any self-modification that turns `adc #4` or `and #15` into `lda (xx),y` must be reverted before the next frame.

The source has the full instruction sequence.

![picture alt](https://raw.githubusercontent.com/HexTank/ScrollerC64/master/scroller.gif "Weeeeeeeeeee")

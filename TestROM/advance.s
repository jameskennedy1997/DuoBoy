@ The Game Boy Advance demo cartridge (original code): ten lights, laid out like the buttons, and a beep.
@ SAVE=1 adds one to its first save byte at each boot (SRAM); SAVE=2 does it in the second bank of a flash chip.
.arm
start:
    b main
    .space 0xB2 - 4
    .byte 0x96                  @ the one header byte emulators look for
    .space 0xC0 - 0xB3
main:
    mov r0, #0x04000000
    ldr r1, =0x0403             @ mode 3: one 240x160 picture
    strh r1, [r0]
    mov r1, #0x80
    strh r1, [r0, #0x84]        @ sound on, channel 2 on both sides
    ldr r1, =0x2277
    strh r1, [r0, #0x80]
    mov r2, #0x80
    add r2, r2, #2
    mov r1, #2
    strh r1, [r0, r2]
.if SAVE == 1
    mov r1, #0x0E000000
    ldrb r2, [r1]
    add r2, r2, #1
    strb r2, [r1]
.endif
.if SAVE == 2
    mov r7, #0x0E000000
    ldr r8, =0x0E005555
    ldr r9, =0x0E002AAA
    mov r1, #0xB0               @ choose bank 1
    mov lr, pc                  @ (a call the assembler can settle without a linker)
    b command
    mov r1, #1
    strb r1, [r7]
    ldrb r4, [r7]
    add r4, r4, #1
    mov r1, #0x80               @ erase its first sector
    mov lr, pc                  @ (a call the assembler can settle without a linker)
    b command
    mov r1, #0xAA
    strb r1, [r8]
    mov r1, #0x55
    strb r1, [r9]
    mov r1, #0x30
    strb r1, [r7]
1:  ldrb r1, [r7]
    cmp r1, #0xFF
    bne 1b
    mov r1, #0xA0               @ write the byte
    mov lr, pc                  @ (a call the assembler can settle without a linker)
    b command
    strb r4, [r7]
.endif
    add r2, r0, #0x130
    ldrh r6, [r2]               @ buttons last frame, reversed so the first frame draws everything
    mov r10, #1
loop:
1:  ldrh r1, [r0, #6]           @ wait for the next frame
    cmp r1, #160
    beq 1b
1:  ldrh r1, [r0, #6]
    cmp r1, #160
    bne 1b
    add r2, r0, #0x130
    ldrh r5, [r2]
    mvn r5, r5
    ldr r1, =0x3FF
    and r5, r5, r1

    adr r7, boxes
    mov r8, #0                  @ which button
box:
    eor r1, r5, r6              @ draw only the buttons that changed
    mov r2, r1, lsr r8
    tst r2, #1
    beq next
    ldrb r1, [r7]               @ x, y, width, height, in 4-pixel steps
    ldrb r2, [r7, #1]
    ldrb r3, [r7, #2]
    ldrb r4, [r7, #3]
    mov r9, #0x06000000
    add r9, r9, r1, lsl #3
    mov r11, #1920
    mla r9, r2, r11, r9
    mov r4, r4, lsl #2
    ldr r11, =0x318C318C        @ grey
    mov r1, r5, lsr r8
    tst r1, #1
    ldrne r11, =0x03FF03FF      @ yellow
1:  mov r2, r3, lsl #1
2:  str r11, [r9], #4
    subs r2, r2, #1
    bne 2b
    add r9, r9, #480
    sub r9, r9, r3, lsl #3
    subs r4, r4, #1
    bne 1b
next:
    add r7, r7, #4
    add r8, r8, #1
    cmp r8, #10
    bne box

    cmp r10, #1
    moveq r6, #0
    mov r10, #0
    cmp r5, #0
    moveq r1, #0                @ nothing pressed: silence
    strheq r1, [r0, #0x68]
    beq done
    cmp r6, #0
    bne done
    ldr r1, =0xF080             @ first press: 440 Hz
    strh r1, [r0, #0x68]
    ldr r1, =0x86D6
    strh r1, [r0, #0x6C]
done:
    mov r6, r5
    b loop
.if SAVE == 2
command:                        @ a flash command, in r1
    mov r2, #0xAA
    strb r2, [r8]
    mov r2, #0x55
    strb r2, [r9]
    strb r1, [r8]
    bx lr
.endif
boxes:                          @ A, B, Select, Start, Right, Left, Up, Down, R, L
    .byte 50,14,7,7, 40,20,7,7, 21,33,8,4, 31,33,8,4
    .byte 15,17,6,6, 3,17,6,6, 9,11,6,6, 9,23,6,6
    .byte 42,2,15,5, 3,2,15,5
.ltorg

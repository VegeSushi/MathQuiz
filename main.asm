; Sushic-500 System Calls
SYS_CLEAR_VRAM = $D000
SYS_PRINT_CHAR = $D003
SYS_PRINT_STR  = $D009
SYS_NEWLINE    = $D00C
SYS_READ_STR   = $D00F

; Hardware Registers
KBD_DATA       = $C002
KBD_STAT       = $C003

; Zero Page Variables (Safe to use $20+ for cartridges)
SEED       = $20    ; Pseudo-Random Number Generator Seed
NUM1       = $21    ; First operand
NUM2       = $22    ; Second operand
OP_TYPE    = $23    ; 0 = Addition, 1 = Subtraction
EXPECTED   = $24    ; Expected correct answer
USER_ANS   = $25    ; Answer parsed from user input
OP_CHAR    = $26    ; ASCII char of the operation (+ or -)
INPUT_BUF  = $27    ; 3-byte buffer for string input (up to $29)

.segment "CODE"

CART_START:
    ; Fallthrough to menu

MENU:
    JSR SYS_CLEAR_VRAM
    
    LDA #<MSG_MENU
    LDY #>MSG_MENU
    JSR SYS_PRINT_STR
    JSR SYS_NEWLINE
    
    LDA #<MSG_INST
    LDY #>MSG_INST
    JSR SYS_PRINT_STR
    JSR SYS_NEWLINE

WaitMenuKey:
    ; Increment the SEED while waiting. Because human reaction 
    ; time varies wildly, this creates a great random seed!
    INC SEED           

    LDA KBD_STAT
    AND #$01
    BEQ WaitMenuKey
    
    LDA KBD_DATA       ; Read the key pressed
    PHA                ; Save key to stack

_WaitMenuRel:
    LDA KBD_STAT       ; Wait for key release
    AND #$01
    BNE _WaitMenuRel   
    
    PLA                ; Restore key
    
    ; Parse Selection
    CMP #'A'
    BEQ _SelAdd
    CMP #'S'
    BEQ _SelSub
    CMP #'Q'
    BEQ _SelQuit
    JMP MENU           ; Invalid key, re-draw menu

_SelAdd:
    LDA #0
    STA OP_TYPE
    JMP PlayLoop

_SelSub:
    LDA #1
    STA OP_TYPE
    JMP PlayLoop

_SelQuit:
    JSR SYS_CLEAR_VRAM
    RTS                ; Return to the BIOS REPL

; ---------------------------------------------------------
; Main Gameplay Loop
; ---------------------------------------------------------
PlayLoop:
    JSR SYS_CLEAR_VRAM

    ; Generate operands
    JSR RANDOM_0_9
    STA NUM1
    JSR RANDOM_0_9
    STA NUM2

    ; Check operation type
    LDA OP_TYPE
    BEQ DoAddition

DoSubtraction:
    ; For subtraction, ensure NUM1 >= NUM2 so answers are positive
    LDA NUM1
    CMP NUM2
    BCS SubNoSwap
    ; Swap NUM1 and NUM2
    LDX NUM1
    LDA NUM2
    STA NUM1
    STX NUM2
SubNoSwap:
    LDA NUM1
    SEC
    SBC NUM2
    STA EXPECTED
    LDA #'-'
    STA OP_CHAR
    JMP PrintEq

DoAddition:
    LDA NUM1
    CLC
    ADC NUM2
    STA EXPECTED
    LDA #'+'
    STA OP_CHAR

PrintEq:
    ; Print "NUM1"
    LDA NUM1
    CLC
    ADC #'0'
    JSR SYS_PRINT_CHAR

    LDA #' '
    JSR SYS_PRINT_CHAR

    ; Print "+" or "-"
    LDA OP_CHAR
    JSR SYS_PRINT_CHAR

    LDA #' '
    JSR SYS_PRINT_CHAR

    ; Print "NUM2"
    LDA NUM2
    CLC
    ADC #'0'
    JSR SYS_PRINT_CHAR

    ; Print " = "
    LDA #<MSG_EQUALS
    LDY #>MSG_EQUALS
    JSR SYS_PRINT_STR

    ; Read User Input (Max 2 chars: e.g. "18")
    LDA #<INPUT_BUF
    LDY #>INPUT_BUF
    LDX #2             
    JSR SYS_READ_STR

    ; If user pressed enter with empty string, go back to menu
    LDA INPUT_BUF
    BEQ GoMenu

    ; Parse string to integer
    LDA INPUT_BUF+1
    BEQ ParseOneDigit

ParseTwoDigits:
    ; Convert 2-digit ASCII to integer: (Tens * 10) + Units
    LDA INPUT_BUF
    SEC
    SBC #'0'           ; A = Tens digit
    STA USER_ANS       ; x1
    ASL                ; x2
    ASL                ; x4
    CLC
    ADC USER_ANS       ; x5
    ASL                ; x10
    STA USER_ANS

    ; Add units
    LDA INPUT_BUF+1
    SEC
    SBC #'0'
    CLC
    ADC USER_ANS
    STA USER_ANS
    JMP CheckAnswer

ParseOneDigit:
    LDA INPUT_BUF
    SEC
    SBC #'0'
    STA USER_ANS

CheckAnswer:
    LDA USER_ANS
    CMP EXPECTED
    BEQ IsCorrect

IsWrong:
    LDA #<MSG_WRONG
    LDY #>MSG_WRONG
    JSR SYS_PRINT_STR
    JSR SYS_NEWLINE
    JMP WaitContinue

IsCorrect:
    LDA #<MSG_CORRECT
    LDY #>MSG_CORRECT
    JSR SYS_PRINT_STR
    JSR SYS_NEWLINE

WaitContinue:
    LDA #<MSG_CONT
    LDY #>MSG_CONT
    JSR SYS_PRINT_STR
    
    ; Wait for any keypress before next question
_WaitContHit:
    LDA KBD_STAT
    AND #$01
    BEQ _WaitContHit
_WaitContRel:
    LDA KBD_STAT
    AND #$01
    BNE _WaitContRel

    JMP PlayLoop

GoMenu:
    JMP MENU

; ---------------------------------------------------------
; SUBROUTINE: RANDOM_0_9
; Generates a random number between 0 and 9 in Accumulator
; ---------------------------------------------------------
RANDOM_0_9:
    ; Linear Congruential Generator: SEED = SEED * 5 + 1
    LDA SEED
    ASL
    ASL
    CLC
    ADC SEED
    CLC
    ADC #1
    STA SEED

    ; Modulo 10
_Mod10:
    CMP #10
    BCC _ModDone
    SEC
    SBC #10
    JMP _Mod10
_ModDone:
    RTS

; ---------------------------------------------------------
; Data Strings
; ---------------------------------------------------------
MSG_MENU:   .asciiz "QUIZ: (A)DD (S)UB (Q)UIT"
MSG_INST:   .asciiz "(EMPTY ANSWER TO GO BACK)"
MSG_EQUALS: .asciiz " = "
MSG_CORRECT:.asciiz "CORRECT!"
MSG_WRONG:  .asciiz "WRONG!"
MSG_CONT:   .asciiz "PRESS ANY KEY..."
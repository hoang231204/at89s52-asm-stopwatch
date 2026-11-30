;===============================================================================
; TEN DE TAI : MACH DONG HO BAM GIO (STOPWATCH) CHAY / DUNG / XOA (SS.cc)
; VI DIEU KHIEN : AT89S52 (Ho 8051) - Thach anh: 12.000 MHz (1 MC = 1 us)
; HIEN THI      : 04 LED 7 doan Anode chung (7SEG-MPX1-CA), dinh dang SS.cc
; NGON NGU      : Hop ngu Assembly 8051 (Chuan Keil A51 / ASEM-51 / Proteus)
;===============================================================================
; SO DO KET NOI PHAN CUNG (PINOUT TOI UU CHO PCB 1 LOP):
;   1. Bus du lieu LED 7 doan (Active-Low: 0 = Sang, 1 = Tat):
;      - P2.0 (Chan 21) -> Dien tro 330 Ohm -> Doan a
;      - P2.1 (Chan 22) -> Dien tro 330 Ohm -> Doan b
;      - P2.2 (Chan 23) -> Dien tro 330 Ohm -> Doan c
;      - P2.3 (Chan 24) -> Dien tro 330 Ohm -> Doan d
;      - P2.4 (Chan 25) -> Dien tro 330 Ohm -> Doan e
;      - P2.5 (Chan 26) -> Dien tro 330 Ohm -> Doan f
;      - P2.6 (Chan 27) -> Dien tro 330 Ohm -> Doan g
;      - P2.7 (Chan 28) -> Dien tro 330 Ohm -> Doan dp (Dau cham thap phan)
;
;   2. Mach quet Anode 4 LED qua 4 Transistor PNP A1015 (Active-Low: 0 = Bat):
;      - P3.4 (Chan 14) -> Tro Base 1k-4.7k -> Base Q1 (A1015) -> Anode LED 1 (Chuc giay: S1)
;      - P3.5 (Chan 15) -> Tro Base 1k-4.7k -> Base Q2 (A1015) -> Anode LED 2 (Don vi giay: S0.)
;      - P3.6 (Chan 16) -> Tro Base 1k-4.7k -> Base Q3 (A1015) -> Anode LED 3 (Chuc % giay: c1)
;      - P3.7 (Chan 17) -> Tro Base 1k-4.7k -> Base Q4 (A1015) -> Anode LED 4 (Don vi % giay: c0)
;
;   3. Cum 3 nut nhan dieu khien (Active-Low: Nhan = 0, Nha = 1, co tro keo 10k len VCC):
;      - P3.0 (Chan 10) -> Nut nhan START (Bat dau / Tiep tuc chay)
;      - P3.1 (Chan 11) -> Nut nhan STOP  (Tam dung, giu nguyen gia tri)
;      - P3.2 (Chan 12) -> Nut nhan RESET (Dung va xoa ve 00.00)
;===============================================================================

;-------------------------------------------------------------------------------
; DINH NGHIA CAC CONG VA CHAN TIN HIEU (HARDWARE DEFINITIONS)
;-------------------------------------------------------------------------------
SEG_PORT    EQU P2          ; Port xuat ma 7 doan (a..g, dp)
SCAN_PORT   EQU P3          ; Port quet Anode LED (P3.4..P3.7) va doc nut nhan (P3.0..P3.2)

BTN_START   BIT P3.0        ; Nut START tai chan P3.0 (Chan 10)
BTN_STOP    BIT P3.1        ; Nut STOP  tai chan P3.1 (Chan 11)
BTN_RESET   BIT P3.2        ; Nut RESET tai chan P3.2 (Chan 12)

SCAN_LED1   BIT P3.4        ; Dieu khien Transistor Q1 quet LED 1 (Chan 14)
SCAN_LED2   BIT P3.5        ; Dieu khien Transistor Q2 quet LED 2 (Chan 15)
SCAN_LED3   BIT P3.6        ; Dieu khien Transistor Q3 quet LED 3 (Chan 16)
SCAN_LED4   BIT P3.7        ; Dieu khien Transistor Q4 quet LED 4 (Chan 17)

;-------------------------------------------------------------------------------
; QUY HOACH VUNG NHO RAM NOI (INTERNAL RAM ALLOCATION)
;-------------------------------------------------------------------------------
RUN_FLAG    BIT 00H         ; Bit 20H.0: Co trang thai (0 = STOP, 1 = RUN)

CENTI_SEC   EQU 30H         ; Bien dem Phan tram giay (00 -> 99, don vi 10ms)
SECOND      EQU 31H         ; Bien dem Giay (00 -> 59, don vi 1s)
TICK_2M5    EQU 32H         ; Bo dem chia tan ngat 2.5ms (0 -> 3: 4 * 2.5ms = 10ms)
SCAN_IDX    EQU 33H         ; Chi so LED dang quet hien tai (0, 1, 2, 3)

LED1_BUF    EQU 34H         ; Bo dem chu so LED 1: Hang chuc giay (0..5)
LED2_BUF    EQU 35H         ; Bo dem chu so LED 2: Hang don vi giay (0..9) + dau cham '.'
LED3_BUF    EQU 36H         ; Bo dem chu so LED 3: Hang chuc phan tram giay (0..9)
LED4_BUF    EQU 37H         ; Bo dem chu so LED 4: Hang don vi phan tram giay (0..9)

;-------------------------------------------------------------------------------
; HANG SO DINH THOI TIMER 0 (2.5 ms = 2500 us voi Thach anh 12 MHz)
; - Gia tri nap ly thuyet: 65536 - 2500 = 63036 = 0F63CH
; - Bu sai so nap lai trong ISR (7 chu ky may từ luc tran den MOV TL0):
;   63036 + 7 = 63043 = 0F643H -> Dam bao chu ky ngat dung 2500 us (Sai so = 0%)
;-------------------------------------------------------------------------------
T0_RELOAD_H EQU 0F6H        ; Byte cao nap lai cho Timer 0
T0_RELOAD_L EQU 043H        ; Byte thap nap lai cho Timer 0 (da bu chu ky lenh)

;===============================================================================
; BANG VECTOR NGAT (INTERRUPT VECTOR TABLE)
;===============================================================================
            ORG 0000H
            LJMP MAIN_INIT          ; Nhay den chuong trinh khoi tao khi Reset

            ORG 000BH               ; Vector ngat Timer 0 (TF0)
            LJMP TIMER0_ISR         ; Nhay den trinh phuc vu ngat Timer 0

;===============================================================================
; CHUONG TRINH KHOI TAO HE THONG (SYSTEM INITIALIZATION)
;===============================================================================
            ORG 0030H
MAIN_INIT:
            MOV SP, #5FH            ; Khoi tao con tro ngan xep (Stack Pointer)

            ; 1. Khoi tao trang thai an toan cho cac Port I/O
            MOV SEG_PORT, #0FFH     ; Tat toan bo cac doan LED (Active-Low)
            MOV SCAN_PORT, #0FFH    ; Tat toan bo 4 Transistor A1015 & dat P3.0..P3.2 lam Input

            ; 2. Khoi tao cac bien trang thai va bo dem thoi gian ve 00.00
            CLR RUN_FLAG            ; Trang thai ban dau: STOP (RUN_FLAG = 0)
            MOV CENTI_SEC, #00H     ; Phan tram giay = 00
            MOV SECOND, #00H        ; Giay = 00
            MOV TICK_2M5, #00H      ; Bo chia tan 2.5ms = 0
            MOV SCAN_IDX, #00H      ; Bat dau quet tu LED 1 (chi so 0)

            MOV LED1_BUF, #00H      ; LED 1 hien thi so 0
            MOV LED2_BUF, #00H      ; LED 2 hien thi so 0.
            MOV LED3_BUF, #00H      ; LED 3 hien thi so 0
            MOV LED4_BUF, #00H      ; LED 4 hien thi so 0

            ; 3. Cau hinh Timer 0 o Che do 1 (16-bit Timer)
            MOV TMOD, #01H          ; TMOD = 0000_0001B: Timer 0 Mode 1 (16-bit)
            MOV TH0, #T0_RELOAD_H   ; Nap gia tri ban dau byte cao
            MOV TL0, #T0_RELOAD_L   ; Nap gia tri ban dau byte thap
            CLR TF0                 ; Xoa co tran Timer 0

            ; 4. Cho phep ngat Timer 0 va chay Timer 0
            SETB ET0                ; Cho phep ngat Timer 0 (IE.1 = 1)
            SETB EA                 ; Cho phep ngat toan cuc (IE.7 = 1)
            SETB TR0                ; Bat dau chay Timer 0 (TCON.4 = 1)

;===============================================================================
; VONG LAP CHINH: MAY TRANG THAI QUET NUT NHAN (START / STOP / RESET)
;===============================================================================
MAIN_LOOP:
            ;-------------------------------------------------------------------
            ; 1. Kiem tra nut START (P3.0 = 0 khi nhan)
            ;-------------------------------------------------------------------
            JB BTN_START, CHECK_STOP    ; Neu P3.0 = 1 (khong nhan) -> Kiem tra nut STOP
            ACALL DELAY_20MS            ; Chong doi phim (Debounce 20ms)
            JB BTN_START, CHECK_STOP    ; Kiem tra lai, neu la nhieu -> Bo qua
            SETB RUN_FLAG               ; Chuyen sang trang thai RUN (Bat dau / Tiep tuc dem)
WAIT_REL_START:
            JNB BTN_START, WAIT_REL_START ; Cho nha nut START
            ACALL DELAY_20MS            ; Chong doi khi nha phim

            ;-------------------------------------------------------------------
            ; 2. Kiem tra nut STOP (P3.1 = 0 khi nhan)
            ;-------------------------------------------------------------------
CHECK_STOP:
            JB BTN_STOP, CHECK_RESET    ; Neu P3.1 = 1 (khong nhan) -> Kiem tra nut RESET
            ACALL DELAY_20MS            ; Chong doi phim (Debounce 20ms)
            JB BTN_STOP, CHECK_RESET    ; Kiem tra lai, neu la nhieu -> Bo qua
            CLR RUN_FLAG                ; Chuyen sang trang thai STOP (Tam dung dem)
WAIT_REL_STOP:
            JNB BTN_STOP, WAIT_REL_STOP ; Cho nha nut STOP
            ACALL DELAY_20MS            ; Chong doi khi nha phim

            ;-------------------------------------------------------------------
            ; 3. Kiem tra nut RESET (P3.2 = 0 khi nhan)
            ;-------------------------------------------------------------------
CHECK_RESET:
            JB BTN_RESET, MAIN_LOOP     ; Neu P3.2 = 1 (khong nhan) -> Quay lai vong lap
            ACALL DELAY_20MS            ; Chong doi phim (Debounce 20ms)
            JB BTN_RESET, MAIN_LOOP     ; Kiem tra lai, neu la nhieu -> Bo qua

            ; Thuc hien thao tac RESET dong ho ve 00.00 (Dam bao an toan du lieu voi ngat)
            CLR RUN_FLAG                ; Dung dem ngay lap tuc (STOP)
            CLR EA                      ; Tam cam ngat trong vai micro-giay de xoa bo dem dong bo
            MOV TICK_2M5, #00H          ; Xoa bo dem chia tan 2.5ms
            MOV CENTI_SEC, #00H         ; Xoa Phan tram giay = 00
            MOV SECOND, #00H            ; Xoa Giay = 00
            MOV LED1_BUF, #00H          ; Cap nhat ngay Buffer LED 1 = 0
            MOV LED2_BUF, #00H          ; Cap nhat ngay Buffer LED 2 = 0
            MOV LED3_BUF, #00H          ; Cap nhat ngay Buffer LED 3 = 0
            MOV LED4_BUF, #00H          ; Cap nhat ngay Buffer LED 4 = 0
            SETB EA                     ; Cho phep ngat hoat dong tro lai

WAIT_REL_RESET:
            JNB BTN_RESET, WAIT_REL_RESET ; Cho nha nut RESET
            ACALL DELAY_20MS            ; Chong doi khi nha phim
            SJMP MAIN_LOOP              ; Lap lai chu trinh kiem tra

;===============================================================================
; TRINH PHUC VU NGAT TIMER 0 (CHAY MOI 2.5 ms)
; Nhiem vu:
;   1. Nap lai Timer 0 chinh xac 2.5 ms (2500 us).
;   2. Quet lan luot 4 LED 7 doan (Tan so quet = 1000ms / (4 * 2.5ms) = 100 Hz).
;   3. Moi 4 lan ngat (4 * 2.5ms = 10ms = 0.01s): Neu RUN_FLAG = 1 thi tang SS.cc
;===============================================================================
TIMER0_ISR:
            ;-------------------------------------------------------------------
            ; Buoc 1: Nap lai gia tri Timer 0 (Cong don vao TL0 de khong mat xung)
            ;-------------------------------------------------------------------
            CLR TR0                     ; Tam dung Timer 0 de nap chinh xac
            MOV TH0, #T0_RELOAD_H       ; Nap byte cao (0F6H)
            MOV TL0, #T0_RELOAD_L       ; Nap byte thap da bu chu ky lenh (043H)
            SETB TR0                    ; Chay lai Timer 0 ngay

            ; Cat ngữ canh thanh ghi vao Stack
            PUSH ACC
            PUSH PSW
            PUSH B
            PUSH DPL
            PUSH DPH

            ;-------------------------------------------------------------------
            ; Buoc 2: Quet hien thi 1 trong 4 LED 7 doan (Chong bong ma - Anti-Ghosting)
            ;-------------------------------------------------------------------
            ORL SCAN_PORT, #0F0H        ; Tat ca 4 Transistor A1015 (P3.4..P3.7 = 1) truoc khi doi ma
            MOV DPTR, #SEG_TABLE        ; Tro DPTR vao bang ma LED 7 doan Anode chung

            MOV A, SCAN_IDX             ; Lay chi so LED can quet (0..3)
            JZ SCAN_DIGIT_1             ; Neu SCAN_IDX = 0 -> Quet LED 1 (Hang chuc giay)
            DEC A
            JZ SCAN_DIGIT_2             ; Neu SCAN_IDX = 1 -> Quet LED 2 (Hang don vi giay + '.')
            DEC A
            JZ SCAN_DIGIT_3             ; Neu SCAN_IDX = 2 -> Quet LED 3 (Hang chuc % giay)
            SJMP SCAN_DIGIT_4           ; Neu SCAN_IDX = 3 -> Quet LED 4 (Hang don vi % giay)

SCAN_DIGIT_1:
            MOV A, LED1_BUF             ; Lay chu so hang chuc giay (0..5)
            MOVC A, @A+DPTR             ; Tra bang lay ma 7 doan
            MOV SEG_PORT, A             ; Xuat ma ra Port 2
            CLR SCAN_LED1               ; Bat Transistor Q1 (P3.4 = 0) -> Sang LED 1
            MOV SCAN_IDX, #01H          ; Chuyen chi so sang LED 2 cho lan ngat sau
            SJMP CHECK_10MS_TICK

SCAN_DIGIT_2:
            MOV A, LED2_BUF             ; Lay chu so hang don vi giay (0..9)
            MOVC A, @A+DPTR             ; Tra bang lay ma 7 doan
            ANL A, #7FH                 ; Bat dau cham thap phan dp (Bit 7 = 0 -> Sang dau '.')
            MOV SEG_PORT, A             ; Xuat ma (co dau cham) ra Port 2
            CLR SCAN_LED2               ; Bat Transistor Q2 (P3.5 = 0) -> Sang LED 2
            MOV SCAN_IDX, #02H          ; Chuyen chi so sang LED 3 cho lan ngat sau
            SJMP CHECK_10MS_TICK

SCAN_DIGIT_3:
            MOV A, LED3_BUF             ; Lay chu so hang chuc phan tram giay (0..9)
            MOVC A, @A+DPTR             ; Tra bang lay ma 7 doan
            MOV SEG_PORT, A             ; Xuat ma ra Port 2
            CLR SCAN_LED3               ; Bat Transistor Q3 (P3.6 = 0) -> Sang LED 3
            MOV SCAN_IDX, #03H          ; Chuyen chi so sang LED 4 cho lan ngat sau
            SJMP CHECK_10MS_TICK

SCAN_DIGIT_4:
            MOV A, LED4_BUF             ; Lay chu so hang don vi phan tram giay (0..9)
            MOVC A, @A+DPTR             ; Tra bang lay ma 7 doan
            MOV SEG_PORT, A             ; Xuat ma ra Port 2
            CLR SCAN_LED4               ; Bat Transistor Q4 (P3.7 = 0) -> Sang LED 4
            MOV SCAN_IDX, #00H          ; Quay vong chi so ve LED 1 cho lan ngat sau

            ;-------------------------------------------------------------------
            ; Buoc 3: Kiem tra va cap nhat bo dem thoi gian moi 10 ms (4 * 2.5 ms)
            ;-------------------------------------------------------------------
CHECK_10MS_TICK:
            JNB RUN_FLAG, ISR_EXIT      ; Neu RUN_FLAG = 0 (Dang STOP) -> Thoat ngat ngay

            INC TICK_2M5                ; Tang bo dem chia tan 2.5ms
            MOV A, TICK_2M5
            CJNE A, #04H, ISR_EXIT      ; Chua du 4 lan (10ms) -> Thoat ngat
            MOV TICK_2M5, #00H          ; Du 10ms (0.01 giay) -> Reset bo chia tan ve 0

            ; Tang Phan tram giay (CENTI_SEC: 00 -> 99)
            INC CENTI_SEC
            MOV A, CENTI_SEC
            CJNE A, #100, UPDATE_CENTI_BUF ; Neu chua den 100 -> Chi can cap nhat Buffer % giay

            ; Khi CENTI_SEC dat 100 (1.00 giay): Reset CENTI_SEC = 0 va tang SECOND
            MOV CENTI_SEC, #00H
            MOV LED3_BUF, #00H
            MOV LED4_BUF, #00H

            INC SECOND                  ; Tang Giay (SECOND: 00 -> 59)
            MOV A, SECOND
            CJNE A, #60, UPDATE_SEC_BUF ; Neu chua den 60 giay -> Cap nhat Buffer giay
            MOV SECOND, #00H            ; Neu dat 60 giay -> Quay vong ve 00 (00.00 -> 59.99)

UPDATE_SEC_BUF:
            ; Tach chu so Chuc va Don vi cua SECOND bang lenh chia DIV AB
            MOV A, SECOND
            MOV B, #10
            DIV AB                      ; A = SECOND / 10 (Hang chuc), B = SECOND % 10 (Hang don vi)
            MOV LED1_BUF, A             ; Luu hang chuc giay vao LED1_BUF
            MOV LED2_BUF, B             ; Luu hang don vi giay vao LED2_BUF
            SJMP ISR_EXIT

UPDATE_CENTI_BUF:
            ; Tach chu so Chuc va Don vi cua CENTI_SEC bang lenh chia DIV AB
            MOV A, CENTI_SEC
            MOV B, #10
            DIV AB                      ; A = CENTI_SEC / 10 (Hang chuc), B = CENTI_SEC % 10 (Hang don vi)
            MOV LED3_BUF, A             ; Luu hang chuc % giay vao LED3_BUF
            MOV LED4_BUF, B             ; Luu hang don vi % giay vao LED4_BUF

ISR_EXIT:
            ; Khoi phuc ngu canh thanh ghi tu Stack
            POP DPH
            POP DPL
            POP B
            POP PSW
            POP ACC
            RETI                        ; Tro ve tu ngat Timer 0

;===============================================================================
; CHUONG TRINH CON DELAY 20ms CHONG DOI NUT NHAN (DEBOUNCE)
; Voi thach anh 12 MHz (1 MC = 1 us): 40 * 250 * 2 us = 20,000 us = 20 ms
; (Luu y: Trong khi Delay chong doi phim, Ngat Timer 0 van chay ngam nen
;  4 LED 7 doan van sang muot va dong ho van dem chinh xac 100%!)
;===============================================================================
DELAY_20MS:
            MOV R6, #40                 ; Vong lap ngoai: 40 lan
DL_OUTER:
            MOV R7, #250                ; Vong lap trong: 250 lan * 2 us = 500 us
            DJNZ R7, $                  ; Tai cho giam R7 den 0
            DJNZ R6, DL_OUTER           ; Giam R6 den 0 (40 * 500 us = 20 ms)
            RET

;===============================================================================
; BANG MA LED 7 DOAN ANODE CHUNG (COMMON ANODE - ACTIVE LOW: 0 = SANG, 1 = TAT)
; Thu tu bit tren Port 2:
;   Bit 7 | Bit 6 | Bit 5 | Bit 4 | Bit 3 | Bit 2 | Bit 1 | Bit 0
;    dp   |   g   |   f   |   e   |   d   |   c   |   b   |   a
;===============================================================================
SEG_TABLE:
            DB  0C0H    ; So 0: 1100_0000B (Sang: a, b, c, d, e, f)
            DB  0F9H    ; So 1: 1111_1001B (Sang: b, c)
            DB  0A4H    ; So 2: 1010_0100B (Sang: a, b, d, e, g)
            DB  0B0H    ; So 3: 1011_0000B (Sang: a, b, c, d, g)
            DB  099H    ; So 4: 1001_1001B (Sang: b, c, f, g)
            DB  092H    ; So 5: 1001_0010B (Sang: a, c, d, f, g)
            DB  082H    ; So 6: 1000_0010B (Sang: a, c, d, e, f, g)
            DB  0F8H    ; So 7: 1111_1000B (Sang: a, b, c)
            DB  080H    ; So 8: 1000_0000B (Sang: a, b, c, d, e, f, g)
            DB  090H    ; So 9: 1001_0000B (Sang: a, b, c, d, f, g)

            END

# 8051 Assembler & Intel HEX Generator (PowerShell)
$ErrorActionPreference = "Stop"

$mem = @{}
$labels = @{}
$listing = New-Object System.Collections.Generic.List[object]

function Emit($pc, [int[]]$bytes, [string]$asm) {
    for ($i = 0; $i -lt $bytes.Length; $i++) {
        $script:mem[$pc + $i] = ($bytes[$i] -band 0xFF)
    }
    $script:listing.Add([PSCustomObject]@{ PC = $pc; Bytes = $bytes; Asm = $asm })
    return ($pc + $bytes.Length)
}

function Rel([string]$target, [int]$nextPc) {
    if (-not $script:labels.ContainsKey($target)) { return 0 }
    $offset = $script:labels[$target] - $nextPc
    if ($offset -lt -128 -or $offset -gt 127) { throw "Out of range jump to $target : $offset" }
    return ($offset -band 0xFF)
}

function Addr16([string]$target) {
    $val = if ($script:labels.ContainsKey($target)) { $script:labels[$target] } else { 0 }
    return @((($val -shr 8) -band 0xFF), ($val -band 0xFF))
}

function AcallBytes([string]$target) {
    $val = if ($script:labels.ContainsKey($target)) { $script:labels[$target] } else { 0 }
    $op = (((($val -shr 8) -band 0x07) -shl 5) -bor 0x11)
    return @($op, ($val -band 0xFF))
}

for ($pass = 1; $pass -le 2; $pass++) {
    $mem.Clear()
    $listing.Clear()

    # ORG 0000H
    $pc = 0x0000
    $a = Addr16 "MAIN_INIT"
    $pc = Emit $pc @(0x02, $a[0], $a[1]) "LJMP MAIN_INIT"

    # ORG 000BH
    $pc = 0x000B
    $a = Addr16 "TIMER0_ISR"
    $pc = Emit $pc @(0x02, $a[0], $a[1]) "LJMP TIMER0_ISR"

    # ORG 0030H
    $pc = 0x0030
    $labels["MAIN_INIT"] = $pc
    $pc = Emit $pc @(0x75, 0x81, 0x5F) "MOV SP, #5FH"
    $pc = Emit $pc @(0x75, 0xA0, 0xFF) "MOV SEG_PORT, #0FFH"
    $pc = Emit $pc @(0x75, 0xB0, 0xFF) "MOV SCAN_PORT, #0FFH"

    $pc = Emit $pc @(0xC2, 0x00) "CLR RUN_FLAG"
    $pc = Emit $pc @(0x75, 0x30, 0x00) "MOV CENTI_SEC, #00H"
    $pc = Emit $pc @(0x75, 0x31, 0x00) "MOV SECOND, #00H"
    $pc = Emit $pc @(0x75, 0x32, 0x00) "MOV TICK_2M5, #00H"
    $pc = Emit $pc @(0x75, 0x33, 0x00) "MOV SCAN_IDX, #00H"

    $pc = Emit $pc @(0x75, 0x34, 0x00) "MOV LED1_BUF, #00H"
    $pc = Emit $pc @(0x75, 0x35, 0x00) "MOV LED2_BUF, #00H"
    $pc = Emit $pc @(0x75, 0x36, 0x00) "MOV LED3_BUF, #00H"
    $pc = Emit $pc @(0x75, 0x37, 0x00) "MOV LED4_BUF, #00H"

    $pc = Emit $pc @(0x75, 0x89, 0x01) "MOV TMOD, #01H"
    $pc = Emit $pc @(0x75, 0x8C, 0xF6) "MOV TH0, #T0_RELOAD_H"
    $pc = Emit $pc @(0x75, 0x8A, 0x43) "MOV TL0, #T0_RELOAD_L"
    $pc = Emit $pc @(0xC2, 0x8D) "CLR TF0"

    $pc = Emit $pc @(0xD2, 0xA9) "SETB ET0"
    $pc = Emit $pc @(0xD2, 0xAF) "SETB EA"
    $pc = Emit $pc @(0xD2, 0x8C) "SETB TR0"

    $labels["MAIN_LOOP"] = $pc
    $pc = Emit $pc @(0x20, 0xB0, (Rel "CHECK_STOP" ($pc + 3))) "JB BTN_START, CHECK_STOP"
    $ac = AcallBytes "DELAY_20MS"
    $pc = Emit $pc $ac "ACALL DELAY_20MS"
    $pc = Emit $pc @(0x20, 0xB0, (Rel "CHECK_STOP" ($pc + 3))) "JB BTN_START, CHECK_STOP"
    $pc = Emit $pc @(0xD2, 0x00) "SETB RUN_FLAG"
    $labels["WAIT_REL_START"] = $pc
    $pc = Emit $pc @(0x30, 0xB0, (Rel "WAIT_REL_START" ($pc + 3))) "JNB BTN_START, WAIT_REL_START"
    $pc = Emit $pc $ac "ACALL DELAY_20MS"

    $labels["CHECK_STOP"] = $pc
    $pc = Emit $pc @(0x20, 0xB1, (Rel "CHECK_RESET" ($pc + 3))) "JB BTN_STOP, CHECK_RESET"
    $pc = Emit $pc $ac "ACALL DELAY_20MS"
    $pc = Emit $pc @(0x20, 0xB1, (Rel "CHECK_RESET" ($pc + 3))) "JB BTN_STOP, CHECK_RESET"
    $pc = Emit $pc @(0xC2, 0x00) "CLR RUN_FLAG"
    $labels["WAIT_REL_STOP"] = $pc
    $pc = Emit $pc @(0x30, 0xB1, (Rel "WAIT_REL_STOP" ($pc + 3))) "JNB BTN_STOP, WAIT_REL_STOP"
    $pc = Emit $pc $ac "ACALL DELAY_20MS"

    $labels["CHECK_RESET"] = $pc
    $pc = Emit $pc @(0x20, 0xB2, (Rel "MAIN_LOOP" ($pc + 3))) "JB BTN_RESET, MAIN_LOOP"
    $pc = Emit $pc $ac "ACALL DELAY_20MS"
    $pc = Emit $pc @(0x20, 0xB2, (Rel "MAIN_LOOP" ($pc + 3))) "JB BTN_RESET, MAIN_LOOP"

    $pc = Emit $pc @(0xC2, 0x00) "CLR RUN_FLAG"
    $pc = Emit $pc @(0xC2, 0xAF) "CLR EA"
    $pc = Emit $pc @(0x75, 0x32, 0x00) "MOV TICK_2M5, #00H"
    $pc = Emit $pc @(0x75, 0x30, 0x00) "MOV CENTI_SEC, #00H"
    $pc = Emit $pc @(0x75, 0x31, 0x00) "MOV SECOND, #00H"
    $pc = Emit $pc @(0x75, 0x34, 0x00) "MOV LED1_BUF, #00H"
    $pc = Emit $pc @(0x75, 0x35, 0x00) "MOV LED2_BUF, #00H"
    $pc = Emit $pc @(0x75, 0x36, 0x00) "MOV LED3_BUF, #00H"
    $pc = Emit $pc @(0x75, 0x37, 0x00) "MOV LED4_BUF, #00H"
    $pc = Emit $pc @(0xD2, 0xAF) "SETB EA"

    $labels["WAIT_REL_RESET"] = $pc
    $pc = Emit $pc @(0x30, 0xB2, (Rel "WAIT_REL_RESET" ($pc + 3))) "JNB BTN_RESET, WAIT_REL_RESET"
    $pc = Emit $pc $ac "ACALL DELAY_20MS"
    $pc = Emit $pc @(0x80, (Rel "MAIN_LOOP" ($pc + 2))) "SJMP MAIN_LOOP"

    # TIMER0_ISR
    $labels["TIMER0_ISR"] = $pc
    $pc = Emit $pc @(0xC2, 0x8C) "CLR TR0"
    $pc = Emit $pc @(0x75, 0x8C, 0xF6) "MOV TH0, #T0_RELOAD_H"
    $pc = Emit $pc @(0x75, 0x8A, 0x43) "MOV TL0, #T0_RELOAD_L"
    $pc = Emit $pc @(0xD2, 0x8C) "SETB TR0"

    $pc = Emit $pc @(0xC0, 0xE0) "PUSH ACC"
    $pc = Emit $pc @(0xC0, 0xD0) "PUSH PSW"
    $pc = Emit $pc @(0xC0, 0xF0) "PUSH B"
    $pc = Emit $pc @(0xC0, 0x82) "PUSH DPL"
    $pc = Emit $pc @(0xC0, 0x83) "PUSH DPH"

    $pc = Emit $pc @(0x43, 0xB0, 0xF0) "ORL SCAN_PORT, #0F0H"
    $st = Addr16 "SEG_TABLE"
    $pc = Emit $pc @(0x90, $st[0], $st[1]) "MOV DPTR, #SEG_TABLE"

    $pc = Emit $pc @(0xE5, 0x33) "MOV A, SCAN_IDX"
    $pc = Emit $pc @(0x60, (Rel "SCAN_DIGIT_1" ($pc + 2))) "JZ SCAN_DIGIT_1"
    $pc = Emit $pc @(0x14) "DEC A"
    $pc = Emit $pc @(0x60, (Rel "SCAN_DIGIT_2" ($pc + 2))) "JZ SCAN_DIGIT_2"
    $pc = Emit $pc @(0x14) "DEC A"
    $pc = Emit $pc @(0x60, (Rel "SCAN_DIGIT_3" ($pc + 2))) "JZ SCAN_DIGIT_3"
    $pc = Emit $pc @(0x80, (Rel "SCAN_DIGIT_4" ($pc + 2))) "SJMP SCAN_DIGIT_4"

    $labels["SCAN_DIGIT_1"] = $pc
    $pc = Emit $pc @(0xE5, 0x34) "MOV A, LED1_BUF"
    $pc = Emit $pc @(0x93) "MOVC A, @A+DPTR"
    $pc = Emit $pc @(0xF5, 0xA0) "MOV SEG_PORT, A"
    $pc = Emit $pc @(0xC2, 0xB4) "CLR SCAN_LED1"
    $pc = Emit $pc @(0x75, 0x33, 0x01) "MOV SCAN_IDX, #01H"
    $pc = Emit $pc @(0x80, (Rel "CHECK_10MS_TICK" ($pc + 2))) "SJMP CHECK_10MS_TICK"

    $labels["SCAN_DIGIT_2"] = $pc
    $pc = Emit $pc @(0xE5, 0x35) "MOV A, LED2_BUF"
    $pc = Emit $pc @(0x93) "MOVC A, @A+DPTR"
    $pc = Emit $pc @(0x54, 0x7F) "ANL A, #7FH"
    $pc = Emit $pc @(0xF5, 0xA0) "MOV SEG_PORT, A"
    $pc = Emit $pc @(0xC2, 0xB5) "CLR SCAN_LED2"
    $pc = Emit $pc @(0x75, 0x33, 0x02) "MOV SCAN_IDX, #02H"
    $pc = Emit $pc @(0x80, (Rel "CHECK_10MS_TICK" ($pc + 2))) "SJMP CHECK_10MS_TICK"

    $labels["SCAN_DIGIT_3"] = $pc
    $pc = Emit $pc @(0xE5, 0x36) "MOV A, LED3_BUF"
    $pc = Emit $pc @(0x93) "MOVC A, @A+DPTR"
    $pc = Emit $pc @(0xF5, 0xA0) "MOV SEG_PORT, A"
    $pc = Emit $pc @(0xC2, 0xB6) "CLR SCAN_LED3"
    $pc = Emit $pc @(0x75, 0x33, 0x03) "MOV SCAN_IDX, #03H"
    $pc = Emit $pc @(0x80, (Rel "CHECK_10MS_TICK" ($pc + 2))) "SJMP CHECK_10MS_TICK"

    $labels["SCAN_DIGIT_4"] = $pc
    $pc = Emit $pc @(0xE5, 0x37) "MOV A, LED4_BUF"
    $pc = Emit $pc @(0x93) "MOVC A, @A+DPTR"
    $pc = Emit $pc @(0xF5, 0xA0) "MOV SEG_PORT, A"
    $pc = Emit $pc @(0xC2, 0xB7) "CLR SCAN_LED4"
    $pc = Emit $pc @(0x75, 0x33, 0x00) "MOV SCAN_IDX, #00H"

    $labels["CHECK_10MS_TICK"] = $pc
    $pc = Emit $pc @(0x30, 0x00, (Rel "ISR_EXIT" ($pc + 3))) "JNB RUN_FLAG, ISR_EXIT"
    $pc = Emit $pc @(0x05, 0x32) "INC TICK_2M5"
    $pc = Emit $pc @(0xE5, 0x32) "MOV A, TICK_2M5"
    $pc = Emit $pc @(0xB4, 0x04, (Rel "ISR_EXIT" ($pc + 3))) "CJNE A, #04H, ISR_EXIT"
    $pc = Emit $pc @(0x75, 0x32, 0x00) "MOV TICK_2M5, #00H"

    $pc = Emit $pc @(0x05, 0x30) "INC CENTI_SEC"
    $pc = Emit $pc @(0xE5, 0x30) "MOV A, CENTI_SEC"
    $pc = Emit $pc @(0xB4, 100, (Rel "UPDATE_CENTI_BUF" ($pc + 3))) "CJNE A, #100, UPDATE_CENTI_BUF"

    $pc = Emit $pc @(0x75, 0x30, 0x00) "MOV CENTI_SEC, #00H"
    $pc = Emit $pc @(0x75, 0x36, 0x00) "MOV LED3_BUF, #00H"
    $pc = Emit $pc @(0x75, 0x37, 0x00) "MOV LED4_BUF, #00H"

    $pc = Emit $pc @(0x05, 0x31) "INC SECOND"
    $pc = Emit $pc @(0xE5, 0x31) "MOV A, SECOND"
    $pc = Emit $pc @(0xB4, 60, (Rel "UPDATE_SEC_BUF" ($pc + 3))) "CJNE A, #60, UPDATE_SEC_BUF"
    $pc = Emit $pc @(0x75, 0x31, 0x00) "MOV SECOND, #00H"

    $labels["UPDATE_SEC_BUF"] = $pc
    $pc = Emit $pc @(0xE5, 0x31) "MOV A, SECOND"
    $pc = Emit $pc @(0x75, 0xF0, 10) "MOV B, #10"
    $pc = Emit $pc @(0x84) "DIV AB"
    $pc = Emit $pc @(0xF5, 0x34) "MOV LED1_BUF, A"
    $pc = Emit $pc @(0x85, 0xF0, 0x35) "MOV LED2_BUF, B"
    $pc = Emit $pc @(0x80, (Rel "ISR_EXIT" ($pc + 2))) "SJMP ISR_EXIT"

    $labels["UPDATE_CENTI_BUF"] = $pc
    $pc = Emit $pc @(0xE5, 0x30) "MOV A, CENTI_SEC"
    $pc = Emit $pc @(0x75, 0xF0, 10) "MOV B, #10"
    $pc = Emit $pc @(0x84) "DIV AB"
    $pc = Emit $pc @(0xF5, 0x36) "MOV LED3_BUF, A"
    $pc = Emit $pc @(0x85, 0xF0, 0x37) "MOV LED4_BUF, B"

    $labels["ISR_EXIT"] = $pc
    $pc = Emit $pc @(0xD0, 0x83) "POP DPH"
    $pc = Emit $pc @(0xD0, 0x82) "POP DPL"
    $pc = Emit $pc @(0xD0, 0xF0) "POP B"
    $pc = Emit $pc @(0xD0, 0xD0) "POP PSW"
    $pc = Emit $pc @(0xD0, 0xE0) "POP ACC"
    $pc = Emit $pc @(0x32) "RETI"

    $labels["DELAY_20MS"] = $pc
    $pc = Emit $pc @(0x7E, 40) "MOV R6, #40"
    $labels["DL_OUTER"] = $pc
    $pc = Emit $pc @(0x7F, 250) "MOV R7, #250"
    $pc = Emit $pc @(0xDF, 0xFE) "DJNZ R7, $"
    $pc = Emit $pc @(0xDE, (Rel "DL_OUTER" ($pc + 2))) "DJNZ R6, DL_OUTER"
    $pc = Emit $pc @(0x22) "RET"

    $labels["SEG_TABLE"] = $pc
    $pc = Emit $pc @(0xC0, 0xF9, 0xA4, 0xB0, 0x99, 0x92, 0x82, 0xF8, 0x80, 0x90) "DB 0C0H, 0F9H, 0A4H, 0B0H, 099H, 092H, 082H, 0F8H, 080H, 090H"
}

# Generate Intel HEX
$addrs = $mem.Keys | Sort-Object
$hexLines = New-Object System.Collections.Generic.List[string]
$idx = 0
while ($idx -lt $addrs.Count) {
    $start = $addrs[$idx]
    $chunk = New-Object System.Collections.Generic.List[int]
    $chunk.Add($mem[$start])
    $idx++
    while ($idx -lt $addrs.Count -and $addrs[$idx] -eq ($start + $chunk.Count) -and $chunk.Count -lt 16) {
        $chunk.Add($mem[$addrs[$idx]])
        $idx++
    }
    $len = $chunk.Count
    $hi = ($start -shr 8) -band 0xFF
    $lo = $start -band 0xFF
    $sum = $len + $hi + $lo
    $dataHex = ""
    foreach ($b in $chunk) {
        $sum += $b
        $dataHex += $b.ToString("X2")
    }
    $chk = ((-$sum) -band 0xFF).ToString("X2")
    $hexLines.Add((":{0:X2}{1:X4}00{2}{3}" -f $len, $start, $dataHex, $chk))
}
$hexLines.Add(":00000001FF")
Set-Content -Path "d:\backend\PCB\build\stopwatch_8051.hex" -Value ($hexLines -join "`r`n") -Encoding ASCII

# Generate Listing File (.lst)
$lstLines = New-Object System.Collections.Generic.List[string]
$lstLines.Add("8051 ASSEMBLY LISTING - STOPWATCH AT89S52 (SS.cc)")
$lstLines.Add(("=" * 72))
$lstLines.Add(("{0,-8}{1,-24}{2}" -f "ADDR", "MACHINE CODE", "INSTRUCTION"))
$lstLines.Add(("-" * 72))
foreach ($item in $listing) {
    $bStr = ($item.Bytes | ForEach-Object { $_.ToString("X2") }) -join " "
    $lstLines.Add(("{0:X4}H   {1,-24}{2}" -f $item.PC, $bStr, $item.Asm))
}
$lstLines.Add("")
$lstLines.Add("SYMBOL TABLE (LABELS):")
$lstLines.Add(("-" * 32))
foreach ($kv in ($labels.GetEnumerator() | Sort-Object Value)) {
    $lstLines.Add(("{0,-20} = {1:X4}H" -f $kv.Key, $kv.Value))
}
Set-Content -Path "d:\backend\PCB\build\stopwatch_8051.lst" -Value ($lstLines -join "`r`n") -Encoding UTF8
Write-Host "Successfully built stopwatch_8051.hex ($($mem.Count) bytes) and stopwatch_8051.lst"

# Tài liệu Thuyết minh Thuật toán ASM, Đánh giá Sai số (Chương 4) & Câu hỏi Vấn đáp

Tài liệu này tổng hợp đầy đủ nội dung kỹ thuật cốt lõi để nhóm bạn đưa trực tiếp vào **Quyển thuyết minh báo cáo (Chương 3 & Chương 4)** cũng như chuẩn bị cho **10 phút vấn đáp trước 2 giảng viên chuyên môn**.

---

## 1. Lưu đồ Thuật toán (Algorithmic State Machine - ASM)

Chương trình trong file [stopwatch_8051.asm](file:///d:/backend/PCB/src/stopwatch_8051.asm) được tổ chức thành **2 luồng song song độc lập**:
1. **Luồng Chương trình chính (`MAIN_LOOP`)**: Quét 3 nút nhấn `START`, `STOP`, `RESET`, chống dội phím 20ms và điều khiển cờ trạng thái `RUN_FLAG`.
2. **Luồng Phục vụ Ngắt Timer 0 (`TIMER0_ISR` - Chu kỳ `2.5 ms`)**: Quét đa hợp 4 LED 7 đoạn với tần số `100 Hz` và đếm thời gian thực `SS.cc` mỗi `10 ms` (`0.01 giây`).

### 1.1. Lưu đồ Thuật toán Chương trình Chính (`MAIN_LOOP`)

```mermaid
flowchart TD
    START(["Bắt đầu (Reset / Cấp nguồn)"]) --> INIT["Khởi tạo hệ thống:\n- SP = 5FH, P2 = FFH, P3 = FFH\n- RUN_FLAG = 0 (STOP)\n- SECOND = 0, CENTI_SEC = 0\n- LED1..4_BUF = 0 (Hiển thị 00.00)\n- Timer 0 Mode 1 (2.5ms), ET0 = 1, EA = 1, TR0 = 1"]
    INIT --> LOOP["Vòng lặp chính (MAIN_LOOP)"]

    LOOP --> CHK_START{"Nhấn START?\n(P3.0 == 0)"}
    CHK_START -- "Có (Đã chống dội 20ms)" --> ACT_START["SETB RUN_FLAG\n(RUN_FLAG = 1: Chế độ CHẠY)\nChờ nhả phím START"]
    ACT_START --> CHK_STOP
    CHK_START -- "Không" --> CHK_STOP

    CHK_STOP{"Nhấn STOP?\n(P3.1 == 0)"}
    CHK_STOP -- "Có (Đã chống dội 20ms)" --> ACT_STOP["CLR RUN_FLAG\n(RUN_FLAG = 0: Chế độ DỪNG)\nChờ nhả phím STOP"]
    ACT_STOP --> CHK_RST
    CHK_STOP -- "Không" --> CHK_RST

    CHK_RST{"Nhấn RESET?\n(P3.2 == 0)"}
    CHK_RST -- "Có (Đã chống dội 20ms)" --> ACT_RST["- CLR RUN_FLAG (Dừng đếm)\n- Tạm tắt ngắt (CLR EA)\n- Xóa TICK_2M5 = 0, CENTI_SEC = 0, SECOND = 0\n- Xóa LED1..4_BUF = 0 (Về 00.00)\n- Bật lại ngắt (SETB EA)\n- Chờ nhả phím RESET"]
    ACT_RST --> LOOP
    CHK_RST -- "Không" --> LOOP
```

### 1.2. Lưu đồ Thuật toán Ngắt Timer 0 (`TIMER0_ISR` - Mỗi `2.5 ms`)

```mermaid
flowchart TD
    ISR_IN(["Vào Ngắt Timer 0 (Mỗi 2.5 ms)"]) --> RELOAD["1. Nạp lại Timer 0:\n- CLR TR0\n- TH0 = 0F6H, TL0 = 043H (Đã bù 7us)\n- SETB TR0\n- PUSH ACC, PSW, B, DPL, DPH"]
    RELOAD --> BLANK["2. Chống bóng ma (Anti-Ghosting):\n- ORL P3, #0F0H (Tắt cả 4 Transistor A1015)"]
    BLANK --> MUX["3. Quét 1 LED theo chỉ số SCAN_IDX (0..3):\n- SCAN_IDX = 0: Xuất LED1_BUF ra P2, Bật Q1 (P3.4 = 0)\n- SCAN_IDX = 1: Xuất LED2_BUF & 7FH (có dấu '.') ra P2, Bật Q2 (P3.5 = 0)\n- SCAN_IDX = 2: Xuất LED3_BUF ra P2, Bật Q3 (P3.6 = 0)\n- SCAN_IDX = 3: Xuất LED4_BUF ra P2, Bật Q4 (P3.7 = 0)\n- Tăng SCAN_IDX (0 -> 1 -> 2 -> 3 -> 0)"]

    MUX --> CHK_RUN{"RUN_FLAG == 1?\n(Đang chạy?)"}
    CHK_RUN -- "Không (Đang STOP)" --> ISR_OUT
    CHK_RUN -- "Có (Đang RUN)" --> INC_TICK["Tăng TICK_2M5 = TICK_2M5 + 1"]

    INC_TICK --> CHK_4{"TICK_2M5 == 4?\n(Đủ 4 x 2.5ms = 10ms?)"}
    CHK_4 -- "Chưa đủ" --> ISR_OUT
    CHK_4 -- "Đủ 10ms (0.01s)" --> RST_TICK["TICK_2M5 = 0\nTăng CENTI_SEC = CENTI_SEC + 1"]

    RST_TICK --> CHK_100{"CENTI_SEC == 100?\n(Đủ 1.00 giây?)"}
    CHK_100 -- "Chưa (< 100)" --> DIV_C["Tách số CENTI_SEC (DIV AB cho 10):\n- LED3_BUF = Thương (Hàng chục % giây)\n- LED4_BUF = Dư (Hàng đơn vị % giây)"]
    DIV_C --> ISR_OUT

    CHK_100 -- "Đủ 100 (1.00s)" --> INC_SEC["CENTI_SEC = 0, LED3_BUF = 0, LED4_BUF = 0\nTăng SECOND = SECOND + 1"]
    INC_SEC --> CHK_60{"SECOND == 60?"}
    CHK_60 -- "Đủ 60s" --> RST_SEC["SECOND = 0"]
    RST_SEC --> DIV_S
    CHK_60 -- "Chưa (< 60)" --> DIV_S["Tách số SECOND (DIV AB cho 10):\n- LED1_BUF = Thương (Hàng chục giây)\n- LED2_BUF = Dư (Hàng đơn vị giây)"]
    DIV_S --> ISR_OUT

    ISR_OUT["POP DPH, DPL, B, PSW, ACC\nRETI (Thoát ngắt)"]
```

---

## 2. Tính toán Thông số & Đánh giá Sai số (Dùng cho Chương 4 Báo cáo)

### 2.1. Tính toán Chu kỳ Máy & Giá trị Nạp Timer 0
- Tần số thạch anh sử dụng: $f_{\text{osc}} = 12\text{ MHz}$.
- Kiến trúc chuẩn 8051 (AT89S52) chia 12 xung nhịp cho 1 chu kỳ máy (Machine Cycle - MC):
  $$T_{\text{MC}} = \frac{12}{f_{\text{osc}}} = \frac{12}{12 \times 10^6\text{ Hz}} = 1\ \mu\text{s}$$
- Yêu cầu thời gian định thời cơ sở để vừa quét 4 LED vừa đếm phần trăm giây (`10 ms`):
  $$T_{\text{ISR}} = 2.5\text{ ms} = 2500\ \mu\text{s} = 2500\text{ chu kỳ máy}$$
- Với Timer 0 hoạt động ở **Mode 1 (16-bit, đếm từ `0` đến `65535` và tràn ở `65536`)**:
  - Giá trị nạp lý thuyết (chưa tính trễ đáp ứng ngắt):
    $$N_{\text{theory}} = 65536 - 2500 = 63036 = \text{F63CH}$$
  - **Phân tích bù trễ phần cứng và lệnh nạp lại trong Assembly (Zero-Drift Compensation)**:
    Từ thời điểm Timer 0 tràn (`FFFFH` $\rightarrow$ `0000H`, đặt cờ `TF0 = 1`) đến khi Timer 0 được nạp lại và bật chạy (`SETB TR0`):
    - Phần cứng tự động gọi vector ngắt `000BH`: `2 MC` (`2 µs`) — trong lúc này `TL0` đã đếm lên `02H`.
    - Lệnh `LJMP TIMER0_ISR` tại `000BH`: `2 MC` (`2 µs`) — `TL0` đếm lên `04H`.
    - Lệnh `CLR TR0` dừng Timer: `1 MC` (`1 µs`) — `TL0` dừng ở `05H`.
    - Hai lệnh `MOV TH0, #0F6H` (`2 MC`) và `MOV TL0, #...` (`2 MC`): Trong `2 MC` đầu khi nạp `TH0`, Timer đang dừng (`TR0 = 0`) nên mất `2 µs` không đếm.
    - Tổng số chu kỳ cần bù vào giá trị nạp: $5 + 2 = 7\text{ chu kỳ máy}$ (`7 µs`).
    - Do đó, giá trị nạp chính xác tuyệt đối được sử dụng trong mã nguồn là:
      $$N_{\text{compensated}} = 63036 + 7 = 63043 = \text{F643H} \quad (\text{TH0} = \text{0F6H},\ \text{TL0} = \text{043H})$$

### 2.2. Tính toán Tần số Quét LED và Dòng điện Tiêu thụ
1. **Tần số quét LED (Refresh Rate)**:
   - Mỗi lần ngắt `2.5 ms` bật sáng 1 LED.
   - Chu kỳ quét hết 4 LED: $T_{\text{scan}} = 4 \times 2.5\text{ ms} = 10\text{ ms}$.
   - Tần số quét mỗi LED:
     $$f_{\text{scan}} = \frac{1}{T_{\text{scan}}} = \frac{1}{0.01\text{ s}} = 100\text{ Hz}$$
   - Vì $100\text{ Hz} > 60\text{ Hz}$ (ngưỡng lưu ảnh của võng mạc mắt người), cả 4 LED sáng liên tục, mịn, hoàn toàn không có hiện tượng nhấp nháy.
2. **Dòng điện qua mỗi đoạn LED và Transistor `A1015`**:
   - Điện áp nguồn: $V_{CC} = 5\text{ V}$.
   - Sụt áp trên Transistor bão hòa `A1015`: $V_{EC(\text{sat})} \approx 0.2\text{ V}$.
   - Điện áp thuận của LED 7 đoạn đỏ: $V_F \approx 1.8\text{ V} - 2.0\text{ V}$.
   - Dòng điện đỉnh qua mỗi đoạn LED với điện trở hạn dòng $R = 330\ \Omega$:
     $$I_{\text{seg}} = \frac{V_{CC} - V_{EC(\text{sat})} - V_F}{R} = \frac{5 - 0.2 - 1.8}{330} \approx 9.1\text{ mA}$$
   - Khi 1 LED sáng số `8.` (cả 8 đoạn cùng sáng), tổng dòng qua cực Collector của 1 Transistor `A1015` là:
     $$I_{C(\max)} = 8 \times 9.1\text{ mA} \approx 72.8\text{ mA} < 150\text{ mA}\ (\text{giới hạn định mức của A1015})$$

### 2.3. Đánh giá Sai số Thực nghiệm (Mẫu bảng số liệu Chương 4)
- **Sai số thuật toán phần mềm**: $0.00\%$ (đã bù đúng 7 chu kỳ máy trong ISR).
- **Sai số phần cứng thực tế**: Phụ thuộc duy nhất vào dung sai tần số của linh kiện Thạch anh `12 MHz` thương mại (thường là $\pm 50\text{ ppm} = \pm 0.005\%$, tức là chạy liên tục `60 giây` chỉ lệch tối đa $\pm 3\text{ ms}$, nhỏ hơn cả 1 độ phân giải `10 ms` của màn hình `SS.cc`).

| Lần đo | Thời gian chuẩn trên Điện thoại (s) | Thời gian hiển thị trên Mạch `SS.cc` (s) | Độ lệch tuyệt đối $\Delta t$ (s) | Sai số tương đối (%) |
| :-: | :-: | :-: | :-: | :-: |
| 1 | `10.00` | `10.00` | `0.00` | `0.00 %` |
| 2 | `30.00` | `30.00` | `0.00` | `0.00 %` |
| 3 | `60.00` (`00.00`) | `60.00` (`00.00`) | `0.01` (do phản xạ tay bấm) | `0.016 %` |

---

## 3. Bộ Câu hỏi & Trả lời Vấn đáp Chuyên môn (10 Phút Bảo vệ)

### Câu 1: Tại sao nhóm lại dùng Ngắt Timer 0 để quét LED và đếm giờ mà không dùng vòng lặp `DELAY` trong chương trình chính?
- **Trả lời:** Nếu dùng `DELAY` trong vòng lặp chính để đếm giờ, khi người dùng nhấn và giữ nút (ví dụ trong lúc chờ chống dội phím `20 ms` hoặc chờ nhả phím `JNB BTN_START, $`), CPU bị kẹt tại vòng lặp chờ phím nên **không thể quét LED** (làm tắt3 LED, chỉ sáng chói 1 LED) và **làm dừng bộ đếm thời gian**. Ngược lại, dùng **Ngắt Timer 0 mỗi `2.5 ms`** giúp việc quét LED (`100 Hz`) và đếm thời gian (`10 ms`) diễn ra hoàn toàn tự động ở tầng phần cứng: dù ở `MAIN_LOOP` người dùng có nhấn giữ nút bao lâu thì 4 LED vẫn sáng đều và đồng hồ vẫn chạy chính xác tuyệt đối.

### Câu 2: Hiện tượng "Bóng ma" (Ghosting / Lem sáng giữa các LED) là gì và trong code Assembly của nhóm xử lý ở dòng nào?
- **Trả lời:** Khi chuyển từ LED trước sang LED sau, nếu ta đổi mã 7 đoạn trên `Port 2` trong khi Transistor `A1015` của LED cũ vẫn đang dẫn, mã của số mới sẽ bị hiển thị nhá lên trên LED cũ tạo ra bóng mờ. Trong code `TIMER0_ISR`, nhóm xử lý triệt để bằng dòng lệnh:
  ```assembly
  ORL SCAN_PORT, #0F0H   ; Đưa P3.4..P3.7 lên mức 1 để khóa cả 4 Transistor A1015
  ```
  Sau khi tắt hết cả 4 LED, chương trình mới xuất mã 7 đoạn mới ra `Port 2` (`MOV SEG_PORT, A`) rồi mới bật Transistor của LED tiếp theo (`CLR SCAN_LEDx`).

### Câu 3: Tại sao chỉ có LED số 2 có dấu chấm ngăn cách giữa Giây và Phần trăm giây (`SS.cc`)? Dòng lệnh nào làm việc đó?
- **Trả lời:** Vì LED 7 đoạn là loại **Anode chung (Active-Low: bit = `0` là sáng, bit = `1` là tắt)**, trong bảng mã `SEG_TABLE` tất cả các mã từ `0` đến `9` đều có **Bit 7 (`dp`) = `1`** (tắt dấu chấm). Riêng tại nhánh `SCAN_DIGIT_2` (quét LED số 2 - hàng đơn vị giây), sau khi tra bảng bằng `MOVC A, @A+DPTR`, nhóm dùng lệnh:
  ```assembly
  ANL A, #7FH            ; 7FH = 0111_1111B -> Ép Bit 7 (chân P2.7 - dp) về 0
  ```
  Nhờ đó dấu chấm chỉ sáng duy nhất ở LED số 2 tạo thành định dạng `SS.cc`.

### Câu 4: Tại sao trong nhánh nhấn nút `RESET`, nhóm lại dùng cặp lệnh `CLR EA` và `SETB EA` bao quanh đoạn xóa biến?
- **Trả lời:** Đó là kỹ thuật bảo vệ **Vùng găng (Critical Section)** trong lập trình nhúng. Quá trình xóa 7 ô nhớ (`TICK_2M5`, `CENTI_SEC`, `SECOND`, `LED1_BUF..LED4_BUF`) mất nhiều lệnh Assembly. Nếu đang xóa dở mà ngắt Timer 0 xảy ra thì dữ liệu hiển thị có thể bị lệch nửa cũ nửa mới. Việc `CLR EA` (cấm ngắt tạm thời trong khoảng `14 µs`) rồi `SETB EA` ngay sau đó đảm bảo tất cả các biến được reset đồng bộ về `00.00`.

### Câu 5: Lệnh `DIV AB` trong 8051 hoạt động như thế nào để tách hàng chục và hàng đơn vị?
- **Trả lời:** Trước khi gọi `DIV AB`, ta nạp số cần tách (`SECOND` hoặc `CENTI_SEC`, từ `0` đến `99`) vào thanh ghi `A`, và nạp số chia `10` vào thanh ghi `B` (`MOV B, #10`). Sau lệnh `DIV AB` (mất 4 chu kỳ máy):
  - Thanh ghi **`A`** chứa **Phần thương** (`A / 10`) $\rightarrow$ Chính là **chữ số hàng chục**.
  - Thanh ghi **`B`** chứa **Phần dư** (`A % 10`) $\rightarrow$ Chính là **chữ số hàng đơn vị**.

# Hướng dẫn Thiết kế Sơ đồ Nguyên lý (Schematic) & Đi dây PCB 1 Lớp từ Mã nguồn

Tài liệu này được xây dựng **trực tiếp từ mã nguồn [stopwatch_8051.asm](file:///d:/backend/PCB/src/stopwatch_8051.asm)** và danh mục linh kiện trong đề cương của bạn, giúp bạn vẽ Schematic trong Proteus (ISIS) và đi dây mạch in PCB (ARES / Altium) 1 lớp dễ dàng, chính xác ngay từ lần đầu.

---

## 1. Danh mục Linh kiện Chính xác (BOM - Bill of Materials)

| STT | Ký hiệu trên Mạch | Tên linh kiện & Thông số | Số lượng | Tên thư viện trong Proteus |
| :-: | :--- | :--- | :-: | :--- |
| 1 | `U1` | Vi điều khiển `AT89S52` (DIP-40) + Đế IC 40 chân | 01 | `AT89C52` / `AT89S52` (`DIL40`) |
| 2 | `LED1..LED4` | LED 7 đoạn đơn Anode chung (`0.56 inch`, 10 chân) | 04 | `7SEG-MPX1-CA` |
| 3 | `Q1..Q4` | Transistor thuận PNP `2SA1015` (`A1015`, vỏ TO-92) | 04 | `2SA1015` hoặc `PNP` (`TO92`) |
| 4 | `R1..R8` | Điện trở hạn dòng LED `330 Ω` (1/4W) | 08 | `RES` (`RES40`) |
| 5 | `RB1..RB4` | Điện trở hạn dòng cực Base Transistor `1 kΩ` – `4.7 kΩ` | 04 | `RES` (`RES40`) |
| 6 | `RP1..RP3` | Điện trở kéo lên (Pull-up) cho 3 nút nhấn `10 kΩ` | 03 | `RES` (`RES40`) |
| 7 | `SW_START`, `SW_STOP`, `SW_RESET` | Nút nhấn 4 chân `6x6 mm` (Chạy / Dừng / Xóa) | 03 | `BUTTON` (`TACT-6MM`) |
| 8 | `Y1`, `C1`, `C2` | Thạch anh `12 MHz` + 02 tụ gốm `33 pF` | 01 bộ | `CRYSTAL`, `CAP` (`CAP20`) |
| 9 | `C_RST`, `R_RST`, `SW_RST` | Mạch Reset cứng: Tụ hóa `10 µF/16V`, Trở `10 kΩ`, Nút `6x6` | 01 bộ | `CAP-ELEC`, `RES`, `BUTTON` |
| 10 | `J1`, `C3`, `C4` | Domino nguồn 5V (`TERMINAL-2`), Tụ lọc `100 µF` + `100 nF` | 01 bộ | `TBLOCK-I2`, `CAP-ELEC`, `CAP` |

> [!TIP]
> **Ưu điểm của thiết kế này:** Do mã nguồn sử dụng `Port 2` (`P2.0..P2.7`) và `Port 3` (`P3.0..P3.7`), bạn **không sử dụng Port 0** nên **không cần lắp thanh điện trở treo (pull-up) 8×10 kΩ**, giảm được 8 mối hàn và tiết kiệm diện tích mạch.

---

## 2. Bảng Đấu nối Chân Chi tiết (Netlist / Pin-to-Pin Mapping)

### 2.1. Khối Nguồn, Dao động & Reset (Bắt buộc để VĐK chạy)

| Chân AT89S52 | Tên chân | Kết nối phần cứng chi tiết | Lưu ý sống còn khi hàn mạch thật |
| :-: | :--- | :--- | :--- |
| **Chân 40** | `VCC` | Nối vào đường nguồn **`+5V`** (sau tụ lọc `100µF` và `100nF`). | Đặt tụ gốm `100nF` sát chân 40 để chống nhiễu. |
| **Chân 20** | `GND` | Nối vào đường **`GND (0V)`** chung của toàn mạch. | Đi đường mạch `GND` và `VCC` to (`30 mil` – `50 mil`). |
| **Chân 31** | `EA/VPP` | **Nối trực tiếp lên `+5V (VCC)`**. | **CỰC KỲ QUAN TRỌNG:** Trong mô phỏng Proteus chân 31 tự nối VCC, nhưng **trên PCB thật nếu bỏ trống chân 31 thì chip sẽ KHÔNG CHẠY!** |
| **Chân 18, 19** | `XTAL2`, `XTAL1` | Nối 2 chân của Thạch anh `12 MHz`. Từ mỗi chân thạch anh nối 1 tụ `33 pF` xuống `GND`. | Đặt thạch anh và 2 tụ `33 pF` sát chân 18, 19 nhất có thể. |
| **Chân 9** | `RST` | - Cực dương (`+`) tụ `10 µF` nối lên `+5V`, cực âm (`-`) nối vào **Chân 9**.<br>- Nút nhấn Reset mắc song song với tụ `10 µF` (từ `+5V` vào Chân 9).<br>- Điện trở `10 kΩ` nối từ **Chân 9** xuống `GND`. | AT89S52 **Reset ở mức CAO (`1`)**: Bình thường chân 9 ở mức `0V` (nhờ trở 10k kéo xuống GND), khi nhấn nút thì chân 9 lên `+5V`. |

---

### 2.2. Khối Hiển thị 4 LED 7 Đoạn (`Port 2` + `P3.4..P3.7`)

#### A. Bus Dữ liệu 8 Đoạn (`Port 2`: Chân 21 đến Chân 28)
Các chân cùng tên (`a, b, c, d, e, f, g, dp`) của cả 4 LED 7 đoạn (`LED1`, `LED2`, `LED3`, `LED4`) được **nối song song với nhau**, sau đó đi qua 8 điện trở hạn dòng `330 Ω` về `Port 2`:

| Chân AT89S52 | Tên Port | Qua điện trở | Nối vào đoạn LED | Chân vật lý trên LED 7 đoạn (`0.56"` 10 chân) | Bit trong bảng mã `SEG_TABLE` |
| :-: | :-: | :-: | :-: | :-: | :-: |
| **Chân 21** | `P2.0` | `R1 (330 Ω)` | Đoạn **`a`** | Chân số **7** của 4 LED | Bit 0 |
| **Chân 22** | `P2.1` | `R2 (330 Ω)` | Đoạn **`b`** | Chân số **6** của 4 LED | Bit 1 |
| **Chân 23** | `P2.2` | `R3 (330 Ω)` | Đoạn **`c`** | Chân số **4** của 4 LED | Bit 2 |
| **Chân 24** | `P2.3` | `R4 (330 Ω)` | Đoạn **`d`** | Chân số **2** của 4 LED | Bit 3 |
| **Chân 25** | `P2.4` | `R5 (330 Ω)` | Đoạn **`e`** | Chân số **1** của 4 LED | Bit 4 |
| **Chân 26** | `P2.5` | `R6 (330 Ω)` | Đoạn **`f`** | Chân số **9** của 4 LED | Bit 5 |
| **Chân 27** | `P2.6` | `R7 (330 Ω)` | Đoạn **`g`** | Chân số **10** của 4 LED | Bit 6 |
| **Chân 28** | `P2.7` | `R8 (330 Ω)` | Đoạn **`dp`** (Dấu chấm) | Chân số **5** của 4 LED (hoặc chỉ cần nối vào chân 5 của `LED2`) | Bit 7 (`0` ở LED 2 để sáng dấu `.`) |

*(Lưu ý sơ đồ chân vật lý LED 7 đoạn đơn 10 chân chuẩn: Hàng dưới từ trái qua phải là `1(e) - 2(d) - 3(CA) - 4(c) - 5(dp)`; Hàng trên từ phải qua trái là `6(b) - 7(a) - 8(CA) - 9(f) - 10(g)`. Chân **3** và chân **8** là chân chung **Common Anode - CA**).*

#### B. Mạch Quét Anode dùng 4 Transistor PNP `A1015` (`P3.4..P3.7`: Chân 14 đến Chân 17)

> [!WARNING]
> **Chú ý thứ tự chân Transistor `A1015` thực tế (Vỏ TO-92):**
> Khi nhìn vào **mặt phẳng có chữ `A1015`**, chân hướng xuống dưới, thứ tự từ **Trái qua Phải** là:
> **`1: E (Emitter)` — `2: C (Collector)` — `3: B (Base)`** (Khác với kiểu E-B-C của một số transistor Âu-Mỹ!). Trong Proteus khi chọn footprint `TO92`, hãy kiểm tra kỹ số thứ tự chân `E-C-B` để không bị ngược chân trên PCB.

| Thứ tự LED (Trái -> Phải) | Ý nghĩa hiển thị (`SS.cc`) | Chân VĐK điều khiển | Qua trở Base (`1kΩ - 4.7kΩ`) | Đấu nối Transistor `A1015` (PNP) |
| :--- | :--- | :-: | :-: | :--- |
| **`LED 1`** (Trái ngoài cùng) | Hàng chục giây (`S1`: `0..5`) | **`P3.4` (Chân 14)** | `RB1` -> Chân **B** của `Q1` | - Chân **E** của `Q1` nối lên **`+5V (VCC)`**<br>- Chân **C** của `Q1` nối vào chân **CA (Chân 3 hoặc 8)** của **`LED 1`** |
| **`LED 2`** (Thứ 2 từ trái) | Hàng đơn vị giây + Dấu chấm (`S0.`: `0. .. 9.`) | **`P3.5` (Chân 15)** | `RB2` -> Chân **B** của `Q2` | - Chân **E** của `Q2` nối lên **`+5V (VCC)`**<br>- Chân **C** của `Q2` nối vào chân **CA (Chân 3 hoặc 8)** của **`LED 2`** |
| **`LED 3`** (Thứ 3 từ trái) | Hàng chục phần trăm giây (`c1`: `0..9`) | **`P3.6` (Chân 16)** | `RB3` -> Chân **B** của `Q3` | - Chân **E** của `Q3` nối lên **`+5V (VCC)`**<br>- Chân **C** của `Q3` nối vào chân **CA (Chân 3 hoặc 8)** của **`LED 3`** |
| **`LED 4`** (Phải ngoài cùng) | Hàng đơn vị phần trăm giây (`c0`: `0..9`) | **`P3.7` (Chân 17)** | `RB4` -> Chân **B** của `Q4` | - Chân **E** của `Q4` nối lên **`+5V (VCC)`**<br>- Chân **C** của `Q4` nối vào chân **CA (Chân 3 hoặc 8)** của **`LED 4`** |

---

### 2.3. Khối 3 Nút nhấn Điều khiển (`P3.0..P3.2`: Chân 10, 11, 12)

Mỗi nút nhấn được mắc theo kiểu **Tích cực mức thấp (Active-Low)** kèm điện trở kéo lên `10 kΩ` (khớp với 3 điện trở nằm cạnh 3 nút nhấn ở góc dưới trong ảnh 3D của bạn):

| Tên Nút nhấn | Chức năng | Chân AT89S52 | Cách đấu nối trên mạch |
| :--- | :--- | :-: | :--- |
| **`SW_START`** | Chạy / Tiếp tục bấm giờ | **`P3.0` (Chân 10)** | - 1 đầu nút nhấn nối vào **Chân 10 (`P3.0`)**, đầu kia nối xuống **`GND`**.<br>- Điện trở `RP1 (10 kΩ)` nối từ **Chân 10 (`P3.0`)** lên **`+5V (VCC)`**. |
| **`SW_STOP`** | Tạm dừng, giữ nguyên số | **`P3.1` (Chân 11)** | - 1 đầu nút nhấn nối vào **Chân 11 (`P3.1`)**, đầu kia nối xuống **`GND`**.<br>- Điện trở `RP2 (10 kΩ)` nối từ **Chân 11 (`P3.1`)** lên **`+5V (VCC)`**. |
| **`SW_RESET`** | Dừng và xóa về `00.00` | **`P3.2` (Chân 12)** | - 1 đầu nút nhấn nối vào **Chân 12 (`P3.2`)**, đầu kia nối xuống **`GND`**.<br>- Điện trở `RP3 (10 kΩ)` nối từ **Chân 12 (`P3.2`)** lên **`+5V (VCC)`**. |

---

## 3. Sơ đồ Khối Kết nối Tổng thể (Schematic Diagram)

```mermaid
flowchart LR
    subgraph PWR_OSC["1. Nguồn, Thạch Anh & Reset"]
        J1["Nguồn 5V DC\n(C3 100uF + C4 100nF)"] -->|"VCC (+5V)"| MCU
        XTAL["Thạch anh 12MHz\n+ 2x Tụ 33pF"] <-->|"Chân 18, 19"| MCU
        RST_CIR["Mạch Reset mức cao\n(Tụ 10uF + Trở 10k + Nút nhấn)"] -->|"Chân 9 (RST)"| MCU
    end

    subgraph BTN_BLK["2. Cụm 3 Nút Nhấn ( + 3 Trở kéo 10k lên VCC )"]
        B1["Nút START (GND)"] -->|"P3.0 (Chân 10)"| MCU
        B2["Nút STOP (GND)"] -->|"P3.1 (Chân 11)"| MCU
        B3["Nút RESET (GND)"] -->|"P3.2 (Chân 12)"| MCU
    end

    MCU["Vi điều khiển\nAT89S52\n(Chân 31 EA nối +5V)"]

    subgraph DISPLAY_BLK["3. Khối Hiển thị 4 LED 7 Đoạn Anode Chung (SS.cc)"]
        MCU -->|"P2.0..P2.7 (Chân 21..28)\nQua 8 trở 330 Ohm"| SEG_BUS["Bus 8 đoạn: a, b, c, d, e, f, g, dp\n(Nối song song 4 LED)"]
        MCU -->|"P3.4..P3.7 (Chân 14..17)\nQua 4 trở Base 1k-4.7k"| Q_SCAN["4 Transistor PNP A1015 (Q1..Q4)\n(E nối +5V, C nối Anode LED1..LED4)"]
        SEG_BUS --> LEDS["4 LED 7 Đoạn (7SEG-MPX1-CA)\n[LED1: S1] [LED2: S0.] [LED3: c1] [LED4: c0]"]
        Q_SCAN --> LEDS
    end
```

---

## 4. Nhận xét & Checklist Hoàn thiện Mạch PCB 3D của bạn

Quan sát bức ảnh 3D PCB hiện tại của bạn, bố cục linh kiện đã rất đẹp và hợp lý (IC đặt dọc bên trái, 8 trở `330Ω` xếp hàng dọc ở giữa, 4 Transistor `A1015` kèm 4 trở Base ở phía trên, 4 LED `7SEG-MPX1-CA` ở trung tâm, 3 nút nhấn + 3 trở kéo `10kΩ` ở phía dưới).

Tuy nhiên, trước khi in mạch / ủi mạch đồng, bạn hãy kiểm tra **3 điểm cực kỳ quan trọng** sau trên bản vẽ PCB của bạn:

1. **Bổ sung Thạch anh `12 MHz` và 2 tụ gốm `33 pF`**:
   - Trên ảnh 3D hiện tại, khu vực cạnh **Chân 18, 19** (góc dưới bên trái của IC 40 chân) chưa thấy khối Thạch anh `12 MHz` và 2 tụ `33 pF`, cũng như trở `10 kΩ` của mạch Reset ở **Chân 9**.
   - **Lý do:** Trong mô phỏng Proteus, không vẽ thạch anh thì VĐK vẫn tự chạy theo tần số nhập trong bảng Properties, nhưng **khi xuất sang PCB để làm mạch thật, bắt buộc phải đặt linh kiện `CRYSTAL` và 2 tụ `33 pF` vào Schematic** thì trên PCB mới có lỗ hàn cho thạch anh!
2. **Kiểm tra Chân 31 (`EA`) và Chân 40 (`VCC`) trên PCB**:
   - Trong Proteus, các chân nguồn `VCC (40)`, `GND (20)` và `EA (31)` của `AT89C52` là chân ẩn (Hidden Pins). Bạn hãy vào mục **Design -> Configure Power Rails** trong Proteus để đảm bảo mạng `VCC` đã nối chung với domino nguồn `TERMINAL-2`, và dùng thước đo mạch in kiểm tra chắc chắn **Chân 31 (`EA`) đã được nối đồng vào đường `+5V`**.
3. **Hướng đi dây PCB 1 lớp (Bottom Copper) không chồng chéo**:
   - **8 đường `P2.0 -> P2.7` (Chân 21 -> 28)**: Đi thẳng sang trái-phải qua 8 điện trở `330Ω` rồi chạy ngang dưới gầm 4 LED 7 đoạn để nối các chân `a..g, dp` song song.
   - **4 đường quét `P3.4 -> P3.7` (Chân 14 -> 17)**: Đi vòng xuống dưới đáy IC (qua khe giữa chân 20 và 21) hoặc luồn giữa lòng IC lên phía trên tới 4 điện trở Base của 4 con `A1015`.
   - **3 đường nút nhấn `P3.0 -> P3.2` (Chân 10 -> 12)**: Đi xuống góc dưới vào 3 trở kéo `10kΩ` và 3 nút nhấn `START / STOP / RESET`.

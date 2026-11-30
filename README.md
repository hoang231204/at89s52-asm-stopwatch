# Đồ án: Đồng hồ Bấm giờ (Stopwatch `SS.cc`) dùng Vi điều khiển AT89S52

Dự án xây dựng trọn bộ mã nguồn Hợp ngữ **Assembly 8051** và thiết kế phần cứng **PCB 1 lớp** cho mạch Đồng hồ bấm giờ hiển thị trên **4 LED 7 đoạn Anode chung (`SS.cc`)**, hỗ trợ 3 chức năng: **Chạy (`START`)**, **Dừng (`STOP`)**, và **Xóa về 0 (`RESET`)**.

---

## Cấu trúc Thư mục Dự án

```text
PCB/
├── README.md                    # Hướng dẫn tổng quan, nạp code, chạy thử & thiết kế mạch
├── src/
│   └── stopwatch_8051.asm       # Mã nguồn Assembly 8051 hoàn chỉnh (có chú thích chi tiết)
├── build/
│   ├── stopwatch_8051.hex       # File nạp chuẩn Intel HEX (nạp thẳng vào Proteus / chip thật)
│   ├── stopwatch_8051.lst       # Bảng đối chiếu địa chỉ bộ nhớ & mã máy (Machine Code)
│   ├── build_hex.ps1            # Script biên dịch .asm -> .hex (chạy trên Windows PowerShell)
│   └── build_hex.py             # Script biên dịch dự phòng (Python)
└── docs/
    ├── hardware_schematic.md    # Bảng nối dây chi tiết (Netlist) & Checklist vẽ PCB 1 lớp
    └── algorithm_and_qa.md      # Lưu đồ thuật toán ASM, tính toán sai số & Bộ câu hỏi vấn đáp
```

---

## Phần 1: Hướng dẫn Biên dịch, Nạp Code và Chạy Thử

### 1.1. Biên dịch lại mã nguồn (Chỉ làm khi bạn có chỉnh sửa file `.asm`)
Mặc định file nạp [stopwatch_8051.hex](build/stopwatch_8051.hex) đã được tạo sẵn. Nếu bạn thay đổi mã nguồn trong [stopwatch_8051.asm](src/stopwatch_8051.asm) (hoặc mở trên Keil uVision để biên dịch), bạn có thể:
- **Cách 1 (Dùng Keil C51 / Keil uVision)**: Tạo project chọn chip `AT89S52`, thêm `stopwatch_8051.asm` vào `Source Group`, tích chọn **Create HEX File** trong `Options for Target -> Output`, rồi nhấn `F7` (Build).
- **Cách 2 (Dùng trình biên dịch đi kèm dự án trên Windows)**: Mở PowerShell tại thư mục dự án và chạy:
  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -File .\build\build_hex.ps1
  ```

### 1.2. Cách nạp code và chạy mô phỏng trên Proteus (ISIS)
1. Vẽ sơ đồ nguyên lý theo đúng bảng chân ở **Phần 2** bên dưới.
2. Nhấp đúp chuột vào linh kiện vi điều khiển `AT89C52` / `AT89S52` trên bản vẽ Proteus để mở bảng **Edit Component**:
   - **Program File**: Trỏ đến đường dẫn `d:\backend\PCB\build\stopwatch_8051.hex`.
   - **Clock Frequency**: Nhập chính xác **`12MHz`** *(Bắt buộc đúng `12MHz` để đồng hồ đếm chuẩn `0.01s`, vì code được tính theo chu kỳ máy $1\ \mu\text{s}$)*.
3. Nhấn nút **Play (Run Simulation)** ở góc dưới bên trái Proteus để chạy mạch.

### 1.3. Cách nạp code vào chip AT89S52 thực tế (Mạch thật)
Vì `AT89S52` hỗ trợ nạp nối tiếp **ISP (In-System Programming)**, bạn dùng mạch nạp **USBASP** (hoặc USBISP) kết hợp phần mềm **ProgISP 1.72**:
1. Cắm chip `AT89S52` vào đế nạp (hoặc nối 6 dây ISP: `MOSI -> P1.5`, `MISO -> P1.6`, `SCK -> P1.7`, `RST -> Chân 9`, `VCC`, `GND`).
2. Mở phần mềm **ProgISP**:
   - Mục **Select Chip**: Chọn **`AT89S52`**.
   - Nhấn nút **RD** (Read ID) để kiểm tra máy tính đã nhận chip thành công.
   - Tích chọn các ô: `Erase`, `Program Flash`, `Verify Flash`.
   - Nhấn **Load Flash** $\rightarrow$ Chọn file `build/stopwatch_8051.hex`.
   - Nhấn **Auto** để phần mềm tự động xóa chip cũ, nạp file `.hex` mới và kiểm tra lại (Verify).

### 1.4. Hướng dẫn Vận hành Đồng hồ Bấm giờ
- **Khi mới cấp nguồn / nhấn Reset cứng**: Màn hình 4 LED hiển thị **`00.00`** và ở trạng thái chờ (`STOP`).
- **Nhấn nút `START` (`P3.0`)**: Đồng hồ bắt đầu đếm từ `00.00` lên `59.99` (độ phân giải `10 ms` / 1 phần trăm giây) rồi tự quay vòng `00.00`. Nếu đang tạm dừng thì nhấn `START` sẽ **đếm tiếp** từ giá trị đang giữ.
- **Nhấn nút `STOP` (`P3.1`)**: Đồng hồ tạm dừng ngay lập tức và **giữ nguyên** con số thời gian đang hiển thị trên 4 LED.
- **Nhấn nút `RESET` (`P3.2`)**: Dừng bộ đếm (nếu đang chạy) và xóa toàn bộ màn hình về **`00.00`**.

---

## Phần 2: Hướng dẫn Thiết kế Mạch (Schematic & PCB) Dựa theo Code

Mã nguồn [stopwatch_8051.asm](src/stopwatch_8051.asm) được quy hoạch chân theo nguyên tắc **tối ưu hóa cho mạch in PCB 1 lớp** (đi dây thẳng hàng, không cần thanh trở treo Port 0).

### 2.1. Ánh xạ từ Code sang Chân Phần cứng (Pinout Mapping)

Trong mã nguồn Assembly, các chân được định nghĩa cố định ở đầu file:
```assembly
SEG_PORT    EQU P2          ; Port 2 (Chân 21..28) -> Bus dữ liệu a..g, dp
BTN_START   BIT P3.0        ; Chân 10 -> Nút START
BTN_STOP    BIT P3.1        ; Chân 11 -> Nút STOP
BTN_RESET   BIT P3.2        ; Chân 12 -> Nút RESET
SCAN_LED1   BIT P3.4        ; Chân 14 -> Transistor Q1 (LED hàng chục giây)
SCAN_LED2   BIT P3.5        ; Chân 15 -> Transistor Q2 (LED hàng đơn vị giây + '.')
SCAN_LED3   BIT P3.6        ; Chân 16 -> Transistor Q3 (LED hàng chục % giây)
SCAN_LED4   BIT P3.7        ; Chân 17 -> Transistor Q4 (LED hàng đơn vị % giây)
```

Dựa theo các định nghĩa trên, bạn nối dây theo bảng sau:

| Khối chức năng | Chân AT89S52 | Linh kiện kết nối | Chi tiết đấu nối |
| :--- | :---: | :--- | :--- |
| **Dữ liệu 8 đoạn LED** | `P2.0` -> `P2.7`<br>*(Chân 21 -> 28)* | 8 điện trở **`330 Ω`** + 4 LED `7SEG-MPX1-CA` | Nối `P2.0..P2.7` lần lượt qua 8 trở `330 Ω` vào các chân **`a, b, c, d, e, f, g, dp`** (nối song song 4 LED). |
| **Quét 4 LED (Anode chung)** | `P3.4` -> `P3.7`<br>*(Chân 14 -> 17)* | 4 trở Base **`1 kΩ - 4.7 kΩ`** + 4 Transistor **`A1015`** | Chân VĐK $\rightarrow$ Trở Base $\rightarrow$ Cực **B** của `A1015`.<br>Cực **E** nối **`+5V`**, cực **C** nối chân chung **CA** (chân 3 hoặc 8) của `LED1..LED4`. |
| **3 Nút nhấn điều khiển** | `P3.0` (Chân 10)<br>`P3.1` (Chân 11)<br>`P3.2` (Chân 12) | 3 nút nhấn `6x6` + 3 trở kéo **`10 kΩ`** | 1 đầu nút nhấn nối chân VĐK, đầu kia nối **`GND`**. Kèm trở `10 kΩ` kéo từ chân VĐK lên **`+5V`**. |
| **Thạch anh tạo xung** | `XTAL2` (Chân 18)<br>`XTAL1` (Chân 19) | Thạch anh **`12 MHz`** + 2 tụ gốm **`33 pF`** | Nối 2 chân thạch anh vào chân 18 và 19. Mỗi chân nối thêm 1 tụ `33 pF` xuống **`GND`**. |
| **Mạch Reset cứng** | `RST` (Chân 9) | Tụ **`10 µF/16V`**, Trở **`10 kΩ`**, Nút nhấn `6x6` | Tụ `10 µF` (`+` lên `+5V`, `-` vào chân 9) mắc song song nút nhấn; trở `10 kΩ` nối từ chân 9 xuống **`GND`**. |
| **Nguồn & Chọn ROM nội** | `VCC` (Chân 40)<br>`GND` (Chân 20)<br>**`EA` (Chân 31)** | Domino `5V` + Tụ lọc `100 µF` & `100 nF` | Cấp `+5V` vào chân 40, `0V` vào chân 20.<br>**Bắt buộc nối Chân 31 (`EA/VPP`) lên `+5V`** để chip chạy code trong Flash nội. |

### 2.2. Lưu ý Quan trọng khi Chuyển từ Schematic sang PCB 1 Lớp
1. **Không dùng Port 0**: Vì `Port 2` đã gánh toàn bộ dữ liệu 7 đoạn, bạn **bỏ trống Port 0** (chân 32–39) và không cần hàn thanh trở kéo `8x10 kΩ`.
2. **Thứ tự chân Transistor `A1015` (vỏ TO-92)**: Nhìn thẳng vào mặt phẳng in chữ `A1015`, chân hướng xuống dưới, thứ tự từ trái sang phải là **`1: E` — `2: C` — `3: B`**. Hãy kiểm tra kỹ chân `E-C-B` trên Footprint PCB trước khi in mạch để tránh hàn ngược làm không sáng LED.
3. **Bố trí đường mạch (Routing)**:
   - Đặt 8 trở `330 Ω` thành hàng dọc ngay sát hàng chân `21–28` (`Port 2`) để kéo 8 đường song song thẳng sang cụm 4 LED.
   - Đặt Thạch anh `12 MHz` và 2 tụ `33 pF` càng sát chân `18, 19` càng tốt để tránh nhiễu xung nhịp.
   - Đường nguồn `VCC` và `GND` nên đi độ rộng lớn (`30–50 mil`), các đường tín hiệu đi `15–20 mil`.

> Xem thêm hướng dẫn đấu nối chi tiết từng chân tại [docs/hardware_schematic.md](docs/hardware_schematic.md) và lưu đồ thuật toán + công thức tính sai số tại [docs/algorithm_and_qa.md](docs/algorithm_and_qa.md).

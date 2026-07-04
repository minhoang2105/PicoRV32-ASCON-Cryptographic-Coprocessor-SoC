# PicoRV32 + ASCON Cryptographic Coprocessor SoC

Dự án thiết kế hệ thống trên chip (SoC) tích hợp chip xử lý RISC-V **PicoRV32** và bộ tăng tốc mã hóa phần cứng **ASCON** (hỗ trợ băm HASH/XOF và mã hóa/giải mã AEAD 128a) chạy trên kit FPGA Gowin **ACG525**.

## 📁 Cấu trúc thư mục dự án

```text
picorv32_ascon_gowin_final/
├── picorv32_ascon_gowin_final/     # Mã nguồn RTL và dự án Gowin FPGA
│   ├── firmware/                   # Mã nguồn phần mềm C chạy trên SoC (15 Test Cases)
│   ├── web_verify/                 # Trang web xác thực kết quả (Local Web Verifier)
│   ├── ascon_top.v                 # Lõi mã hóa phần cứng ASCON
│   ├── ascon_mmio.v                # Wrapper kết nối ASCON qua bus MMIO
│   ├── soc_top.v                   # Khối SoC kết nối CPU và các ngoại vi
│   ├── bus_decoder.v               # Bộ giải mã địa chỉ Bus
│   ├── picorv32.v                  # Bộ vi xử lý RISC-V PicoRV32
│   ├── acg525_board.cst            # Ràng buộc chân cho kit ACG525
│   └── picorv32_ascon_gowin_final.gprj # File dự án Gowin IDE
├── sim_soc/                        # Thư mục chạy mô phỏng ModelSim
│   ├── tb_soc_top.v                # Testbench mô phỏng toàn bộ hệ SoC
│   └── run_sim.do                  # Script cấu hình chạy tự động trên ModelSim
├── tools/                          # Các script bổ trợ
│   ├── ascon_sim.py                # Mô phỏng thuật toán ASCON bằng Python làm tham chiếu
│   └── bin2hex.py                  # Chuyển đổi file firmware.bin sang firmware.hex
└── build_firmware.ps1              # Script PowerShell biên dịch firmware nhanh
```

## 🗺️ Bản đồ bộ nhớ (MMIO Memory Map)

* **ROM**: `0x0000_0000 ~ 0x0000_FFFF` (64KB)
* **RAM**: `0x1000_0000 ~ 0x1000_FFFF` (64KB)
* **UART**: `0x2000_0000 ~ 0x2000_0FFF` (MMIO thanh ghi giao tiếp Serial)
* **GPIO**: `0x2000_2000 ~ 0x2000_2FFF` (Điều khiển chân I/O)
* **CMU**: `0x2000_3000 ~ 0x2000_3FFF` (Clock Management Unit)
* **ASCON Coprocessor**: `0x2000_4000 ~ 0x2000_4FFF` (Thanh ghi điều khiển & bộ đệm dữ liệu ASCON)

---

## 🛠️ Hướng dẫn vận hành dự án

### 1. Biên dịch phần mềm (Firmware)
Nếu muốn thay đổi chương trình kiểm thử phần mềm:
* Di chuyển vào thư mục `picorv32_ascon_gowin_final/firmware/`
* Mở Terminal (yêu cầu bộ công cụ toolchain `riscv-none-elf-gcc` hoặc `riscv64-unknown-elf-gcc` và `make` đã cài đặt).
* Gõ lệnh `make` hoặc chạy file `build_firmware.ps1` từ gốc dự án để tạo lại file `firmware.hex` cho ROM.

### 2. Chạy mô phỏng trên ModelSim
* Mở **ModelSim**.
* Chọn **File** -> **Change Directory...** và trỏ đến thư mục `sim_soc/` của dự án.
* Tại cửa sổ **Transcript**, gõ lệnh:
  ```tcl
  do run_sim.do
  ```
* Hệ thống sẽ tự động compile, nạp mô phỏng, vẽ dạng sóng Waveform và in kết quả log UART của 15 testcase ra màn hình.

### 3. Trang Web xác thực kết quả (Local Web Verifier)
Trang web được thiết kế để xác thực chéo các kết quả mã hóa/băm từ phần cứng SoC so với thuật toán phần mềm tiêu chuẩn.
* Mở trực tiếp file `picorv32_ascon_gowin_final/web_verify/index.html` trên trình duyệt web bất kỳ.
* Tab **Auto-Compute** sẽ tự động chạy lại các testcase chuẩn để so khớp.
* Tab **Manual Tool** cho phép người dùng tự nhập Key, Nonce, Associated Data, Plaintext tùy ý để tự động sinh kết quả đối chứng.

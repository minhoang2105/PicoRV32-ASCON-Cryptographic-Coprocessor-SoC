# build_firmware.ps1
# Double-click script to build PicoRV32 ASCON firmware on Windows
# Automatically adds MSYS2 mingw64 to PATH before calling make

$MSYS2_BIN = "C:\msys64\mingw64\bin"
$FIRMWARE_DIR = "$PSScriptRoot\picorv32_ascon_gowin_final\firmware"

# Add MSYS2 to PATH for this session
$env:PATH = "$MSYS2_BIN;" + $env:PATH

Write-Host "========================================" -ForegroundColor Cyan
Write-Host " PicoRV32 + ASCON Firmware Builder" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

# Check toolchain
$gcc = "$MSYS2_BIN\riscv64-unknown-elf-gcc.exe"
if (-not (Test-Path $gcc)) {
    Write-Host "[ERROR] RISC-V GCC not found at: $gcc" -ForegroundColor Red
    Write-Host "  -> Install via MSYS2: pacman -S mingw-w64-x86_64-riscv64-unknown-elf-toolchain"
    Read-Host "Press Enter to exit"
    exit 1
}

$ver = & $gcc --version 2>&1 | Select-Object -First 1
Write-Host "[OK] GCC: $ver" -ForegroundColor Green

# Build
Write-Host ""
Write-Host "Building firmware..." -ForegroundColor Yellow
Set-Location $FIRMWARE_DIR

& make 2>&1 | Tee-Object -Variable buildOutput
$buildOutput | Write-Host

if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Green
    Write-Host " BUILD SUCCESSFUL!" -ForegroundColor Green
    Write-Host "========================================" -ForegroundColor Green
    $hex = Get-Item "firmware.hex"
    Write-Host "  firmware.hex : $($hex.Length) bytes" -ForegroundColor Green
    Write-Host "  Location     : $($hex.FullName)" -ForegroundColor Green
    Write-Host ""
    Write-Host "Next step: Load firmware.hex into Gowin IDE" -ForegroundColor Cyan
    Write-Host "  Set MEMFILE parameter in soc_top_acg525.v to:"
    Write-Host "  $($hex.FullName.Replace('\', '/'))" -ForegroundColor Yellow
} else {
    Write-Host ""
    Write-Host "[BUILD FAILED] Check errors above." -ForegroundColor Red
}

Write-Host ""
Read-Host "Press Enter to exit"

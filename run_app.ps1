param (
    [string]$d = ""
)

$flutterDir = "smart_garbage_flutter"
$backendPort = 5000

# Function to get the first active IPv4 address
function Get-LocalIP {
    $ip = (Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway -ne $null -and $_.NetAdapter.Status -eq "Up" } | Select-Object -First 1).IPv4Address.IPAddress
    if ([string]::IsNullOrEmpty($ip)) {
        # Fallback to general IPv4 if no default gateway (e.g. some hotspot configurations)
        $ip = (Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias "Wi-Fi*" -ErrorAction SilentlyContinue | Select-Object -First 1).IPAddress
    }
    if ([string]::IsNullOrEmpty($ip)) {
        $ip = "127.0.0.1" # Safe fallback
    }
    return $ip
}

# Find connected devices using flutter
Write-Host "Detecting connected Flutter devices..." -ForegroundColor Cyan
$devicesOutput = flutter devices | Out-String

# Default device to use
$targetDevice = $d

# Resolve ADB path
$adbPath = "adb"
if (-Not (Get-Command "adb" -ErrorAction SilentlyContinue)) {
    if (Test-Path "U:\android mobile emulator\platform-tools\adb.exe") {
        $adbPath = "U:\android mobile emulator\platform-tools\adb.exe"
    } elseif (Test-Path "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe") {
        $adbPath = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
    }
}

if ([string]::IsNullOrEmpty($targetDevice)) {
    # If no device passed, extract device IDs from flutter devices
    if ($devicesOutput -match "(emulator-\d+|[A-Za-z0-9]+)\s+•\s+android") {
        $adbDevices = & $adbPath devices
        $deviceLines = $adbDevices -split "`r?`n" | Where-Object { $_ -match "\bdevice\b" }
        if ($deviceLines.Count -gt 0) {
            $targetDevice = ($deviceLines[0] -split "`t")[0]
        }
    }
}

if ([string]::IsNullOrEmpty($targetDevice)) {
    Write-Host "No device specified and no Android device automatically detected." -ForegroundColor Red
    Write-Host "Please run with: .\run_app.ps1 -d <device_id>" -ForegroundColor Yellow
    exit 1
}

Write-Host "Target Device: $targetDevice" -ForegroundColor Cyan

$devHost = ""
$isEmulator = $targetDevice -match "^emulator-"

if ($isEmulator) {
    Write-Host "Detected Android Emulator." -ForegroundColor Green
    Write-Host "Emulator automatically uses 10.0.2.2. No extra flags needed." -ForegroundColor Green
    $devHost = ""
} else {
    Write-Host "Detected Physical Android Device." -ForegroundColor Green
    Write-Host "Attempting USB ADB Reverse binding on port $backendPort..." -ForegroundColor Cyan
    
    $reverseResult = & $adbPath -s $targetDevice reverse tcp:$backendPort tcp:$backendPort 2>&1
    
    if ($LASTEXITCODE -eq 0 -and $reverseResult -notmatch "error|failed|unauthorized") {
        Write-Host "ADB Reverse Successful! App will securely use localhost (127.0.0.1)." -ForegroundColor Green
        $devHost = "127.0.0.1"
    } else {
        Write-Host "ADB Reverse failed or device connected over Wi-Fi/Hotspot." -ForegroundColor Yellow
        if ($reverseResult -match "unauthorized") {
            Write-Host "WARNING: Device is UNAUTHORIZED. Please accept the USB debugging prompt on your phone screen." -ForegroundColor Red
        }
        
        $lanIp = Get-LocalIP
        Write-Host "Automatically discovered Laptop LAN IP: $lanIp" -ForegroundColor Green
        Write-Host "App will use the LAN IP to connect to the backend." -ForegroundColor Green
        $devHost = $lanIp
    }
}

Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "Starting JanSwachh Flutter App..." -ForegroundColor Cyan
Write-Host "==================================================" -ForegroundColor Cyan

Set-Location -Path $flutterDir

if ([string]::IsNullOrEmpty($devHost)) {
    # Run normally for emulator (constants.dart defaults to 10.0.2.2 automatically)
    flutter run -d $targetDevice
} else {
    # Run with injected dynamic IP for physical device
    flutter run -d $targetDevice --dart-define=DEV_HOST=$devHost
}

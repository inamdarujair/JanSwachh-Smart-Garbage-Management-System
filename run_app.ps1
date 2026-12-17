param (
    [string]$d = "",
    [string]$LanIp = "",
    [switch]$UseAdbReverse
)

$rootDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$flutterDir = Join-Path $rootDir "smart_garbage_flutter"
$backendDir = Join-Path $rootDir "backend"
$aiDir = Join-Path $rootDir "ai_service"
$backendPort = 5000
$aiPort = 8000

function Test-HealthEndpoint {
    param([string]$Url)
    try {
        $res = Invoke-RestMethod -Uri $Url -TimeoutSec 2
        return ($res.success -eq $true)
    } catch {
        return $false
    }
}

# 1. Ensure FastAPI AI Service (port 8000, bound to 0.0.0.0) is running
if (-not (Test-HealthEndpoint "http://127.0.0.1:$aiPort/health")) {
    $aiPython = Join-Path $aiDir "venv\Scripts\python.exe"
    if (Test-Path $aiPython) {
        Write-Host "Starting Python FastAPI AI Service on 0.0.0.0:$aiPort..." -ForegroundColor Cyan
        Start-Process -FilePath $aiPython -ArgumentList "-m", "uvicorn", "main:app", "--host", "0.0.0.0", "--port", "$aiPort" -WorkingDirectory $aiDir
        for ($i = 0; $i -lt 25; $i++) {
            Start-Sleep -Milliseconds 500
            if (Test-HealthEndpoint "http://127.0.0.1:$aiPort/health") {
                Write-Host "FastAPI AI Service is online at http://127.0.0.1:$aiPort" -ForegroundColor Green
                break
            }
        }
        if (-not (Test-HealthEndpoint "http://127.0.0.1:$aiPort/health")) {
            Write-Host "WARNING: FastAPI AI Service did not respond on port $aiPort. AI verification/chat/quiz may fail." -ForegroundColor Yellow
        }
    } else {
        Write-Host "WARNING: ai_service\venv not found. Skipping automatic AI service startup." -ForegroundColor Yellow
    }
} else {
    Write-Host "FastAPI AI Service already running on port $aiPort." -ForegroundColor Green
}

# 2. Ensure Node.js Backend (port 5000) is running
if (-not (Test-HealthEndpoint "http://127.0.0.1:$backendPort/health")) {
    Write-Host "Starting Node.js Backend on port $backendPort..." -ForegroundColor Cyan
    Start-Process -FilePath "node" -ArgumentList "src/server.js" -WorkingDirectory $backendDir
    for ($i = 0; $i -lt 25; $i++) {
        Start-Sleep -Milliseconds 500
        if (Test-HealthEndpoint "http://127.0.0.1:$backendPort/health") {
            Write-Host "Node.js Backend is online at http://127.0.0.1:$backendPort" -ForegroundColor Green
            break
        }
    }
    if (-not (Test-HealthEndpoint "http://127.0.0.1:$backendPort/health")) {
        Write-Host "WARNING: Node.js Backend did not respond on port $backendPort." -ForegroundColor Yellow
    }
} else {
    Write-Host "Node.js Backend already running on port $backendPort." -ForegroundColor Green
}

# Function to reliably detect active laptop LAN IPv4 address (supports IPv6-gateway Wi-Fi networks)
function Get-LocalIP {
    $adapters = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq "Up" -and $_.InterfaceDescription -notmatch "Loopback|Virtual|Hyper-V|WSL|Bluetooth" }
    $preferred = $adapters | Sort-Object { if ($_.Name -match "Wi-Fi|Wireless") { 0 } elseif ($_.Name -match "Ethernet") { 1 } else { 2 } }

    foreach ($adapter in $preferred) {
        $addr = Get-NetIPAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
            Where-Object { $_.IPAddress -ne "127.0.0.1" -and $_.IPAddress -notlike "169.254.*" } |
            Select-Object -First 1 -ExpandProperty IPAddress
        if (-not [string]::IsNullOrEmpty($addr)) {
            return $addr
        }
    }
    return ""
}

# Find connected devices using flutter
Write-Host "Detecting connected Flutter devices..." -ForegroundColor Cyan
$devicesOutput = flutter devices | Out-String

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
    Write-Host "Emulator will use local backend at http://10.0.2.2:$backendPort." -ForegroundColor Green
    $devHost = "10.0.2.2"
} else {
    Write-Host "Detected Physical Android Device." -ForegroundColor Green

    # Configure ADB reverse for both 5000 (backend) and 8000 (AI service) when USB is attached
    $rev5000 = & $adbPath -s $targetDevice reverse tcp:$backendPort tcp:$backendPort 2>&1
    $rev8000 = & $adbPath -s $targetDevice reverse tcp:$aiPort tcp:$aiPort 2>&1
    $adbReverseOk = ($LASTEXITCODE -eq 0 -and $rev5000 -notmatch "error|failed|unauthorized")
    if ($adbReverseOk) {
        Write-Host "ADB Reverse configured for ports $backendPort and $aiPort." -ForegroundColor Green
    } elseif ($rev5000 -match "unauthorized") {
        Write-Host "WARNING: Device is UNAUTHORIZED. Accept the USB debugging prompt on your phone." -ForegroundColor Red
    }

    $resolvedLanIp = if (-not [string]::IsNullOrEmpty($LanIp)) { $LanIp } else { Get-LocalIP }

    if (-not $UseAdbReverse -and -not [string]::IsNullOrEmpty($resolvedLanIp)) {
        Write-Host "Using Laptop LAN IP: $resolvedLanIp (http://${resolvedLanIp}:$backendPort)" -ForegroundColor Green
        $devHost = $resolvedLanIp
    } elseif ($adbReverseOk) {
        Write-Host "Using USB ADB Reverse: http://127.0.0.1:$backendPort" -ForegroundColor Green
        $devHost = "127.0.0.1"
    } else {
        Write-Host "WARNING: Neither LAN IP nor USB ADB reverse could be resolved; defaulting to 127.0.0.1." -ForegroundColor Yellow
        $devHost = "127.0.0.1"
    }
}

Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "Starting JanSwachh Flutter App..." -ForegroundColor Cyan
Write-Host "==================================================" -ForegroundColor Cyan

Set-Location -Path $flutterDir

if ([string]::IsNullOrEmpty($devHost)) {
    flutter run -d $targetDevice
} else {
    flutter run -d $targetDevice --dart-define=DEV_HOST=$devHost
}

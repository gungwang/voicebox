$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$python = Join-Path $root 'backend\venv\Scripts\python.exe'
$desktop = Join-Path $root 'tauri\src-tauri\target\release\voicebox.exe'

foreach ($file in @($python, $desktop)) {
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
        throw "Missing $file. Follow the Windows Intel Arc setup in README.md."
    }
}
if (Get-NetTCPConnection -LocalPort 17493 -State Listen -ErrorAction SilentlyContinue) {
    throw 'Port 17493 is already in use. Close the other Voicebox instance before starting the XPU build.'
}

$previousDevice = $env:VOICEBOX_DEVICE
$backend = $null
try {
    $env:VOICEBOX_DEVICE = 'xpu'
    $backend = Start-Process -FilePath $python -ArgumentList '-m', 'backend.main', '--port', '17493' `
        -WorkingDirectory $root -NoNewWindow -PassThru
    $deadline = (Get-Date).AddSeconds(90)
    do {
        if ($backend.HasExited) { throw "Voicebox backend exited with code $($backend.ExitCode)." }
        try {
            $gpu = Invoke-RestMethod 'http://127.0.0.1:17493/system/accelerator' -TimeoutSec 2
        } catch [System.Net.WebException], [System.Net.Http.HttpRequestException], [System.TimeoutException] {
            $gpu = $null
        }
        if ($gpu -and $gpu.status -notin @('not_run', 'pending')) { break }
        Start-Sleep -Seconds 1
    } while ((Get-Date) -lt $deadline)

    if ($gpu.status -ne 'passed' -or $gpu.selected -ne 'xpu') {
        throw "Voicebox did not pass the Intel XPU self-test. $($gpu.reason) $($gpu.suggested_fix)"
    }
    Write-Host "Voicebox is using $($gpu.selected_name) via PyTorch XPU."
    $app = Start-Process -FilePath $desktop -WorkingDirectory (Split-Path -Parent $desktop) -PassThru
    $app.WaitForExit()
} finally {
    $env:VOICEBOX_DEVICE = $previousDevice
    if ($backend -and -not $backend.HasExited) {
        # The Windows Python venv launcher runs the interpreter as a child.
        Get-CimInstance Win32_Process -Filter "ParentProcessId = $($backend.Id) AND Name = 'python.exe'" |
            ForEach-Object { Stop-Process -Id $_.ProcessId }
        $backend.Refresh()
        if (-not $backend.HasExited) {
            Stop-Process -Id $backend.Id
        }
    }
}

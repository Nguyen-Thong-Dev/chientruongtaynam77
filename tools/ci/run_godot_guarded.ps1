param(
    [Parameter(Mandatory=$true)][string]$ProjectPath,
    [Parameter(Mandatory=$true)][string[]]$GodotArgs,
    [int]$TimeoutSec = 45
)

$godot = "C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe"
$argList = @("--path", $ProjectPath) + $GodotArgs
$tmpOut = [System.IO.Path]::GetTempFileName()
$tmpErr = [System.IO.Path]::GetTempFileName()

try {
    $proc = Start-Process -FilePath $godot -ArgumentList $argList -NoNewWindow -PassThru -RedirectStandardOutput $tmpOut -RedirectStandardError $tmpErr
    $exited = $proc.WaitForExit($TimeoutSec * 1000)
    if (-not $exited) {
        try { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue } catch {}
        if (Test-Path $tmpOut) { Get-Content $tmpOut -Raw | Write-Host }
        if (Test-Path $tmpErr) { Get-Content $tmpErr -Raw | Write-Host }
        Write-Host "[GUARD TIMEOUT] Godot exceeded ${TimeoutSec}s and was forcefully terminated!"
        exit 124
    }
    $proc.WaitForExit()
    $code = $proc.ExitCode
    $o = ""
    $e = ""
    if (Test-Path $tmpOut) {
        $o = Get-Content $tmpOut -Raw
        if ($o) { Write-Host $o.TrimEnd() }
    }
    if (Test-Path $tmpErr) {
        $e = Get-Content $tmpErr -Raw
        if ($e) { Write-Host $e.TrimEnd() }
    }
    if ($code -eq 0 -and ($e -match "SCRIPT ERROR:" -or $e -match "Parse Error:" -or $e -match "Failed to load script" -or $e -match "CrashHandlerException" -or $e -match "Vulkan device was lost" -or $o -match "CrashHandlerException")) {
        $code = 1
    }
    exit $code
} finally {
    Remove-Item $tmpOut, $tmpErr -Force -ErrorAction SilentlyContinue
}

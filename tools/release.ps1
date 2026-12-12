param([string]$Godot = "$env:USERPROFILE\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe")
$ErrorActionPreference = "Stop"
Push-Location "$PSScriptRoot\.."
try {
    New-Item -ItemType Directory -Force build/windows, tests/out | Out-Null
    if (!(Test-Path build/.gdignore)) { New-Item build/.gdignore -ItemType File | Out-Null }
    function Run([string]$name, [string[]]$options) {
        $log = "tests/out/release-$name.log"
        $ErrorActionPreference = "Continue"
        & $Godot --headless --path . @options *> $log
        $exit = $LASTEXITCODE
        $ErrorActionPreference = "Stop"
        if ($exit -ne 0 -or (Select-String -Path $log -Pattern 'ERROR:|WARNING:|FAIL |FAIL:')) {
            Get-Content $log | Select-Object -Last 25
            throw "Failed $name (see $log)"
        }
        if ($name -in 'smoke','integration') {
            $pass = Select-String -Path $log -Pattern '^PASS'
            if (!$pass) { throw "Missing test result in $log" }
            Write-Host $name $pass.Line
        } else { Write-Host "$name OK" }
    }
    Run import @('--import')
    Run smoke @('--script','tests/smoke.gd')
    Run integration @('--','--integration')
    Run notices @('--script','tools/notices.gd')
    Run art @('--script','tools/store_art.gd')
    Run export @('--export-release','Windows Desktop','build/windows/SHUCK.exe')
    if (Select-String -Path tests/out/release-export.log -Pattern 'res://(tests|tools|docs|build|steam)/') {
        throw 'Development files in export'
    }
    $files = Get-ChildItem -Force build/windows
    if ($files.Count -ne 3 -or ($files | Where-Object { $_.Name -notin 'SHUCK.exe','SHUCK.pck','ThirdPartyNotices.txt' -or !$_.Length })) {
        throw "Check build/windows for missing or extra files"
    }
    $zip = 'build/SHUCK-1.0.0-win64.zip'
    Compress-Archive -Path build/windows/* -DestinationPath $zip -Force
    $hash = (Get-FileHash $zip -Algorithm SHA256).Hash
    "$hash  $(Split-Path $zip -Leaf)" | Set-Content "$zip.sha256" -Encoding ascii
    Write-Host "$zip SHA256 $hash"
} finally { Pop-Location }

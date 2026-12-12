param([string]$Godot = "$env:USERPROFILE\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe")
Push-Location "$PSScriptRoot\.."
try {
    New-Item -ItemType Directory -Force build/store, tests/out | Out-Null
    if (!(Test-Path build/.gdignore)) { New-Item build/.gdignore -ItemType File | Out-Null }
    function Capture([string]$name, [string[]]$options, [string]$delay = '2') {
        $log = "tests/out/capture-$name.log"
        $dest = "$pwd/build/store/$name.png"
        & $Godot --path . -- --fresh --store @options "--shot-delay=$delay" "--shot=$dest" *> $log
        if ($LASTEXITCODE -ne 0 -or !(Test-Path $dest) -or !(Select-String -Path $log -SimpleMatch 'Frame (1920, 1080)') -or (Select-String -Path $log -Pattern 'ERROR:|WARNING:')) {
            throw "Check $log"
        }
    }
    Capture shore @('--look=10,1,-4,-11')
    Capture bench @('--demo','--at-bench','--perfect')
    Capture coast @('--demo','--look=144,1,12,-7')
    Capture crew @('--demo','--look=158,-9,-126,-6') '6'
    Capture harbor @('--demo','--look=21,7,180,1')
    Capture planning @('--demo','--dawn','--menu=crew')
    Capture table @('--demo','--gamble=war') '4.5'
} finally { Pop-Location }

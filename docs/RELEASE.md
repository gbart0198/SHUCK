# SHUCK · Windows release candidate 1.0.0

Extract `build/SHUCK-1.0.0-win64.zip` and launch `SHUCK.exe`. Keep `SHUCK.pck` and `ThirdPartyNotices.txt` beside it. The Windows x64 build is unsigned. Saves and settings are under `%APPDATA%\Godot\app_userdata\SHUCK Simulator`. No Steam login is required for local play.

## Rebuild from the repository root

Install the official Godot 4.7.2 standard Windows editor and matching export templates. Run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/release.ps1
```

Pass `-Godot "C:\path\to\Godot_console.exe"` after the script path to override the default. The script imports, runs smoke and integration checks, generates engine license notices and store art, exports, checks the depot contents, then creates the ZIP and SHA256 file. Logs are in `tests/out/release-*.log`. The two original WAVs are included; `node tools/score.mjs` regenerates them if the score changes.

## Steam handoff

- Launch `SHUCK.exe` from the install root, Windows x64, no launch arguments. Depot contents: `build/windows` only. Do not upload the ZIP, saves or store artwork into the depot.
- Copy `steam/app_build.vdf.example` to `steam/app_build.vdf` and substitute the assigned AppID and Windows depot ID. Run a SteamPipe preview with a build account, review the manifest, then set Preview to 0 for a private upload. Test a clean Steam install and update on a private branch before release. No live branch is set by the template.
- `build/store` contains the capsules, library art, icon, and seven 1920×1080 game captures. Regenerate the captures separately with `tools/captures.ps1` using a graphical desktop. Review the current Steamworks asset checklist, content survey (including simulated gambling with earned game currency), supported languages, pricing and store approval in the partner account.
- No Steamworks SDK features are implemented. Do not advertise achievements, Steam Cloud, controller support or Deck verification. No account credentials belong in the repo.

## Candidate evidence and remaining checks

All six simulated saves (seeds 1000–1005) missed the day 15 payment on their first run, banking 151–157 scrip each. Using only earned upgrades, all reached Golden Atoll and cleared the $1T loan. Seed 1001 won on attempt three; the other five won on attempt four. In seed order, the winning runs lasted 10, 46, 12, 10, 24 and 15 days. These are bot results, not estimates of human play time.

Before public release: have a new player complete day one without coaching, time their first hire, check the ledger and controls on a small display, and listen for seams at the music loop. Exercise menu Quit and window close, Continue mid-day, losing and winning, fullscreen focus changes and a Steam update over an existing save. Measure performance on proposed minimum hardware before listing requirements. The development GPU was an RTX 5080.

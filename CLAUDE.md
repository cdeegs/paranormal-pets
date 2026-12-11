# Paranormal Pets: agent notes
- Read STATUS.md first. Build ONE batch per session from BUILD_PROMPT.md, then update STATUS.md and CHANGELOG.md, write the Batch Report, and stop.
- Game code: `games/paranormal-pets/src` (overlays `kit/src`). Every number goes in `ReplicatedStorage/Shared/Config`. The server decides; the client asks.
- Check: `LUAU_BIN=<dir> python -I -X utf8 kit/tools/check.py --game games/paranormal-pets`. Kit API: `kit/API.md`.
- The kit came from Julian's roblox-studio-vault. Don't add game work there.
- Tooling (2026-12-11): `.claude/settings.json` has a Stop hook that runs `check.py --quick` when Luau changed (skips if `LUAU_BIN` has no luau-analyze). Run `/security-review` at the end of any batch that adds a Remote, a purchase or saved data. Skills in `.claude/skills`: game-feel, audio-design, roblox-security, roblox-analytics, roblox-publish-checklist, roblox-studio-mcp-safety. Lint (report only, not a gate): `selene games/paranormal-pets/src`, `stylua --check <file>`; don't reformat files you didn't change.

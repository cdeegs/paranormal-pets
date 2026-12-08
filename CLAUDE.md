# Paranormal Pets: agent notes
- Read STATUS.md first. Build ONE batch per session from BUILD_PROMPT.md, then update STATUS.md and CHANGELOG.md, write the Batch Report, and stop.
- Game code: `games/paranormal-pets/src` (overlays `kit/src`). Every number goes in `ReplicatedStorage/Shared/Config`. The server decides; the client asks.
- Check: `LUAU_BIN=<dir> python -I -X utf8 kit/tools/check.py --game games/paranormal-pets`. Kit API: `kit/API.md`.
- The kit came from Julian's roblox-studio-vault. Don't add game work there.

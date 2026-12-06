# Claude Code

@AGENTS.md

## Environment

- Windows with PowerShell 7 and Git Bash. Run the repository's `.ps1` scripts
  from the repository root with the PowerShell tool.
- Use `gh` for issues and pull requests on `Seeow/smart-friendly-nameplates`.

## Checks

- `./scripts/test.ps1` (see AGENTS.md) runs the CI checks. Without a native
  `lua5.1`, its first run creates the ignored `.tools/lua51-venv` and installs
  the pinned `lupa` package, which embeds the reference Lua 5.1.
- The suite simulates the client: it cannot prove secure-client behaviour,
  taint or rendering. Report the in-game checks that remain, using the README's
  "In-game verification" list.

## Codebase essentials

- Target: WoW Forever 1.60.1, interface 16001, Lua 5.1, Blizzard's default
  nameplates and no dependencies. Check Blizzard behaviour against the
  `forever` branch of `Gethe/wow-ui-source` (README "References").
- Never modify or read forbidden nameplate frames. On nameplates, call only
  C-backed widget methods, never Blizzard's Lua layout, name-only or health
  helpers. Treat secret values as opaque and read game APIs through the
  `Read`/`Flag` helpers.
- CVar writes are protected in combat. Go through `ApplyCVars`, which defers
  them, and keep the per-character `originalCVars` restoration intact.
- New user-facing strings need every supported locale; the suite checks keys
  and format placeholders.
- Files that must not ship go in the `.pkgmeta` `ignore` list. CI rejects any
  unexpected package file (`scripts/check-curseforge-package.ps1`).

<p align="center">
  <img src="curseforge/logo.png" alt="Litany Streak icon" width="128" height="128">
</p>

<h1 align="center">Litany Streak</h1>

A comic-book combo counter for Holy Priests in World of Warcraft Forever, built around the Litany of Light talent.

- Each heal that differs from your last one adds 1 to the streak. The same heal twice breaks it. Ranks of one spell count as the same heal.
- It is off, and shows nothing, unless you are a Priest and Litany of Light is taken in your active talents.
- It only works in combat. Each fight starts a new streak.
- When a streak breaks, or combat ends, it is checked against your highest one. A new record is announced in your chat window, visible only to you. Records are kept per character.
- The counter fades after 5 seconds without a heal and returns on the next one.

## Minimap icon

Hover over it to see what it can do.

- Left-click opens or closes your highest streak.
- Right-click unlocks the counter to move and resize it. Right-click again to lock it. It also locks itself when a fight starts.
- Drag the icon to move it around the minimap. Its place is kept per character.

## Moving and resizing it

Right-click the minimap icon, or open the game's Edit Mode. Drag the counter to move it, or click it for a size slider from 50% to 150%. Otherwise it is locked. Place and size are kept per character.

## Commands

| Command | What it does |
|---|---|
| `/litany` | Shows your highest streak (also in the addon menu by the minimap) |
| `/litany test` | Plays a sample run out of combat; type it again to stop |
| `/litany reset` | Puts the counter back to its first place and size |

The heals that count are listed in `LitanyStreak/Spells.lua`.

## Installing

Copy the inner `LitanyStreak` folder into `World of Warcraft/_forever_/Interface/AddOns`.

## Development

Link the inner folder into the game instead of copying it, then `/reload` after each change:

```sh
ln -s "$PWD/LitanyStreak" "/Applications/World of Warcraft/_forever_/Interface/AddOns/LitanyStreak"
```

- `/litany debug` lists every spell you cast and whether it counts, and counts heals out of combat. Those streaks are never saved. Type it again to turn it off. Only development copies have this command: CurseForge allows no debug commands, so the packager leaves the code between `--@do-not-package@` and `--@end-do-not-package@` out of the release.
- `luacheck .` lints the code (`brew install luacheck`). Game functions the addon uses are listed in `.luacheckrc`; add new ones there.
- `luajit tests/run.lua` runs the tests against a stand-in for the game client.
- `luajit tests/acceptance/minimap.lua` runs the acceptance tests for the minimap icon the same way, `luajit tests/acceptance/icon.lua` those for the addon's own icon, `luajit tests/acceptance/release.lua` those for the files a release is made from, and `luajit tests/acceptance/debug.lua` those for leaving `/litany debug` out of it.
- `tools/export-art.mjs` rebuilds the textures, `Art.lua` and the CurseForge logo (`curseforge/logo.png`) from `tools/design.html`. It needs Playwright and ImageMagick.
- The addon's icon is named only in `LitanyStreak/LitanyStreak.toc`, on the `IconTexture` line. The minimap icon reads it from there.

`tools/verify/verify.sh` runs the lint, the tests, the license check and a trial package, and records that this exact code passed. It needs Node 24 and, for the packager, a newer bash than macOS has (`brew install luajit luacheck bash`).

No CI runs on pull requests. Claude runs the checks itself, and a hook (`.claude/hooks/pull-request-gate.sh`, with its rules in `tools/verify/gate.mjs`) keeps it from opening or merging a pull request, or pushing to `main`, until they have passed on that exact code. The hook covers Claude only: before merging by hand, run `tools/verify/verify.sh` yourself.

## Releasing

The version comes from the Git tag, so a linked copy shows `@project-version@` in the game. To release:

1. Add the new version and what changed for players at the top of `CHANGELOG.md`. The release stops if the top entry is not for the tag's version; an alpha or beta may use the entry of its final version.
2. Once that is on `main`, push a tag such as `v1.0.0`. This runs the tests, builds the zip, attaches it to a GitHub release and uploads it to CurseForge. A tag with `alpha` or `beta` in its name is uploaded as that type.

The upload uses the project ID in `LitanyStreak/LitanyStreak.toc` and the repository secret `CF_API_TOKEN`, a token from the [CurseForge authors site](https://authors.curseforge.com/#/settings/api-tokens). If the token is missing, the release fails after publishing on GitHub. If only the CurseForge part fails, the GitHub release is still there; re-run the failed job to try again. Nothing is sent to Wago.

The Bangers font is included under the SIL Open Font License; see `LitanyStreak/Fonts/OFL.txt`.

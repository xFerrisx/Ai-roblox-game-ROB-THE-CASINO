# Bank-o-Robux

Working title: **Bank-o-Robux**. Repo name: ROB THE CASINO.

**Current status:** Milestone 1 (lobby foundation) code is written. Headless server tests pass (49/49). The done-when still needs a two-account test in Roblox Studio with a real DataStore before the milestone box is ticked. No run gameplay exists yet. The only physical area is the crew hideout.

## What it is

Bank-o-Robux is a co-op casino heist game for 1 to 5 players on Roblox.

- Form a crew in a lobby and pick a difficulty.
- Sneak into the casino. The exterior is fixed. The interior is rebuilt every run from room variants.
- Grab loot and carry it to the van.
- Escape if the alarm trips.

## Core rules

- **Stealth first.** Getting caught is costly, but not fatal. Teamwork can rescue a run.
- **Payout comes from the van.** The total value of loot inside the van is split evenly among the crew.
- Players at the van when the run finishes get **1.5x** their share.
- Players who did not reach the van, but someone did, get **1x** their share.
- If nobody reached the van, everyone gets **zero**.
- Money buys classes and gear.
- Robux buys cosmetics and convenience only. Robux never changes the payout.

## Main systems

- **Lobbies.** Lobbies show a capacity badge such as `0/5` or `2/4`. The host sets the max crew size (1 to 5), the visibility (public or private), and the difficulty. Difficulty is locked by the host.
- **Daily rewards.** A login reward with a streak. Each day in a row pays more. A missed day resets the streak.
- **Classes.** Every player starts with the free Robber class. Robber has no buffs. Other classes are unlocked with money or Robux.
- **Detection.** Guards use vision cones and a noise radius. Loud actions raise a heat meter. Rising heat escalates guards and can lock routes. Heat resets each run.
- **Vault.** The vault opens with a quick-time event. Harder difficulties change the sequence length and the timing windows.
- **Revives.** Teammates can revive for free. The revive takes time and guards can interrupt it. A Robux revive is instant.
- **Finish run.** Any player can press Finish run at the van. This starts a hold of about 3 seconds with a visible countdown. Any player can cancel it. Only loot inside the van counts at finish.

## Visual direction

- Gritty and dim casino. Low-key lighting and harsh shadows.
- Dark base colors: charcoal, deep blue, and black marble.
- Red alarm lights as the main accent.
- Warm gold for loot and the vault.
- Readable at a glance on mid-range phones. Guards, loot, and the van stand out from the dark surroundings.

## Tech notes

- The server owns run state, loot, payout, heat, vault, and layout.
- Clients only send inputs and display state.
- The project uses Rojo. See `default.project.json`.
- `src/shared` holds shared modules, including `Config.luau` (all tuning values) and `Types.luau`.
- `src/server` holds server module scripts (folded into `ServerScriptService.Server`).
- `src/client` holds client module scripts (folded into `StarterPlayerScripts.Client`).
- `src/Main.server.luau` is the server entry (`ServerScriptService.Main`, a Script) and `src/Main.client.luau` is the client entry (`StarterPlayerScripts.Main`, a LocalScript).
- To play in Studio: see [docs/ROJO_SETUP.md](docs/ROJO_SETUP.md).
- Full design document: [docs/DESIGN.md](docs/DESIGN.md)
- Milestone plan and open questions: [docs/ROADMAP.md](docs/ROADMAP.md)

### Hideout

- `src/server/World.luau` builds the crew hideout in Workspace at server start from the layout data in `src/shared/Hideout.luau`. It is a dim basement under the casino: floor, four walls, ceiling, a parked van, crates, three lamps (warm gold and red alarm), and a spawn pad on the floor. All parts are anchored.
- Five stations have a ProximityPrompt: Job Board (lobby browser, or the lobby room when in a lobby), Class Terminal (Classes), Daily Safe (Daily Reward, and the prompt shows if today is claimed), Cosmetics Rack (Cosmetics), and the garage door (shows a short message: start run comes in Milestone 2).
- `src/client/HideoutStations.luau` wires the prompts to `LobbyUI`. Screens open over the hideout, the money bar stays visible, and Close or walking away hides the screen.
- Fall safety: the spawn pad sits on the floor, other spawns are off, `FallenPartsDestroyHeight` is set low, and the server puts a character back on the spawn pad if it falls below the map.
- There is no casino heist map yet. Milestone 2 adds the run and layout.

### Milestone 1 wiring

- `src/server/ProfileService.luau` loads and saves profiles with DataStore `UpdateAsync`, retry and backoff, a session lock (separate lock DataStore with a TTL), and schema versioning. A save from a newer schema version is never overwritten.
- `src/server/ProfileSchema.luau`, `DailyRewards.luau`, `ClassShop.luau`, and `CosmeticShop.luau` hold the pure rules. `LobbyService.luau` holds the in-memory lobbies.
- `src/Main.server.luau` creates two remotes in `ReplicatedStorage.BankORobuxNet` (`BankORobuxRequest`, `BankORobuxStateChanged`), handles every request on the server, and pushes state to clients.
- `src/Main.client.luau` builds the UI in code: `LobbyUI.luau` (menu, lobby browser, lobby room, classes, daily reward, cosmetics), `UIKit.luau`, and `Theme.luau`.
- Robux prices are placeholders. All Robux product IDs are 0, so no Robux purchase is possible yet. The server refuses each Robux request with a reason and changes nothing.

### Tests

The server modules run headlessly with the official Luau CLI. The runner bundles the real module sources with a small Roblox shim (mock `script` tree, fake DataStore, fake clock, fake wait).

```sh
# Needs `luau` in PATH, or set LUAU_BIN to the full path of the Luau CLI
node tests/run.mjs
```

The suite covers profiles, DataStore retries and backoff, the session lock, schema migration, newer-save protection, failed-save rollback, daily rewards (same day, streak, cap, missed day, UTC midnight), class purchases and selection rules, cosmetics refusals, and all lobby rules.

What the headless tests do not cover: the Roblox UI in Studio, real Roblox DataStore behavior, and a real two-account session.

## Roadmap

| Milestone | Done when | Done |
|---|---|---|
| Milestone 1: Lobby foundation | Two test accounts can create, browse, join, and leave a lobby, and currency and daily rewards persist across sessions. | Code done, Studio two-account check pending |
| Milestone 2: Run template and layout | Each new run produces a different valid layout, and the vault is always deep and the van always reachable. | [ ] |
| Milestone 3: Infiltration | A player can enter, reach the vault wing, and see detection and heat update, and a spotted player triggers the chase phase. | [ ] |
| Milestone 4: Extraction and payout | A full run ends with correct payouts and a test suite confirms each payout tier. | [ ] |
| Milestone 5: Chase and fallout phases | Alarm and caught events trigger the correct phases, and the vault can be opened and revived players can rejoin the run. | [ ] |
| Milestone 6: Classes | Each class has its buff and ability working in a run, and class purchases unlock them in the lobby. | [ ] |
| Milestone 7: Balance and polish | No done-when line in the design yet. | [ ] |

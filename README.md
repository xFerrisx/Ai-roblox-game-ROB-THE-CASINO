# Bank-o-Robux

Working title: **Bank-o-Robux**. Repo name: ROB THE CASINO.

**Current status:** Project setup in progress. Nothing is playable yet. Milestone 1 has not started.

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
- `src/server` holds server scripts.
- `src/client` holds client scripts.
- Full design document: [docs/DESIGN.md](docs/DESIGN.md)
- Milestone plan and open questions: [docs/ROADMAP.md](docs/ROADMAP.md)

## Roadmap

| Milestone | Done when | Done |
|---|---|---|
| Milestone 1: Lobby foundation | Two test accounts can create, browse, join, and leave a lobby, and currency and daily rewards persist across sessions. | [ ] |
| Milestone 2: Run template and layout | Each new run produces a different valid layout, and the vault is always deep and the van always reachable. | [ ] |
| Milestone 3: Infiltration | A player can enter, reach the vault wing, and see detection and heat update, and a spotted player triggers the chase phase. | [ ] |
| Milestone 4: Extraction and payout | A full run ends with correct payouts and a test suite confirms each payout tier. | [ ] |
| Milestone 5: Chase and fallout phases | Alarm and caught events trigger the correct phases, and the vault can be opened and revived players can rejoin the run. | [ ] |
| Milestone 6: Classes | Each class has its buff and ability working in a run, and class purchases unlock them in the lobby. | [ ] |
| Milestone 7: Balance and polish | No done-when line in the design yet. | [ ] |

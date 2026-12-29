# Roadmap

Source: `docs/DESIGN.md` sections 9 and 12.

All milestones are open. No gameplay code has started yet. Only project setup is done.

## Milestones

Each milestone ends in a playable or testable state.

- [ ] **Milestone 1: Lobby foundation**
  - Lobby browser with capacity badges.
  - Lobby creation with max player count and public/private visibility.
  - Host-locked difficulty selection.
  - Money and Robux balance display, with DataStore persistence.
  - Robber as the default class. Class purchase flow with placeholder prices.
  - Daily rewards with streak (placeholder amounts).
  - Cosmetics shop with placeholder items (Robux-priced).
  - **Done when:** Two test accounts can create, browse, join, and leave a lobby, and currency and daily rewards persist across sessions.

- [ ] **Milestone 2: Run template and layout**
  - Fixed casino exterior and zone template.
  - Two room variants per zone.
  - Server-side layout generation per run.
  - Replication of visible area only.
  - **Done when:** Each new run produces a different valid layout, and the vault is always deep and the van always reachable.

- [ ] **Milestone 3: Infiltration**
  - Player movement, sprint (noisy), and crouch (quiet).
  - Guard vision cones and noise radius.
  - Heat meter per run.
  - Silent alarm triggers chase phase.
  - **Done when:** A player can enter, reach the vault wing, and see detection and heat update, and a spotted player triggers the chase phase.

- [ ] **Milestone 4: Extraction and payout**
  - Loot items with value and weight.
  - Carry limits and pickup/drop.
  - Dropped loot as a server-side object with recovery.
  - Van delivery and payout (1× and 1.5× tiers, zero on total failure).
  - Finish-run hold with cancel.
  - Disconnect handling, rejoin window, and share redistribution.
  - **Done when:** A full run ends with correct payouts and a test suite confirms each payout tier.

- [ ] **Milestone 5: Chase and fallout phases**
  - Chase escape state and guard pursuit.
  - Fallout escape conditions (shut doors, reinforced guards, limited routes).
  - Vault quick-time-event mini-game.
  - Teammate revive (with interruption) and Robux revive.
  - **Done when:** Alarm and caught events trigger the correct phases, and the vault can be opened and revived players can rejoin the run.

- [ ] **Milestone 6: Classes**
  - Class selection and buff implementation.
  - Class roster: Hacker, Lock Picker, Climber, Dress Artist, Brute, Runner, plus any approved additions.
  - Class-specific abilities and carry limits.
  - **Done when:** Each class has its buff and ability working in a run, and class purchases unlock them in the lobby.

- [ ] **Milestone 7: Balance and polish**
  - Difficulty tuning (guard counts, heat rates, loot pools).
  - Economy tuning (payouts, daily rewards, class prices, Robux prices).
  - Money supply check given the 1.5× inflation.
  - UI and audio polish, mobile controls.
  - Playtesting with friends.
  - **Done when:** Not defined in the design document yet.

## Open questions for the user

These are still open. The placeholder values in `src/shared/Config.luau` wait for your answers.

1. **Class prices:** Money and Robux placeholder values per class.
2. **Carry limits:** Bag size or weight per class.
3. **Difficulty numbers:** Exact guard counts, heat rates, and loot pools per tier.
4. **Daily reward amounts:** Starting reward, growth per day, and streak cap.
5. **Suggested classes:** Keep, change, or cut Spotter, Medic, and Demolition.
6. **Cosmetics categories:** Confirm outfits, skins, and van decals as the first set.

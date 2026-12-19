# puppetmaster

- Bots control panel for [AzerothCore](https://github.com/azerothcore/azerothcore-wotlk) [mod-playerbots](https://github.com/mod-playerbots/mod-playerbots), 3.3.5a.
- Command set checked against module commit `43b4ac6` (15 December 2026).

---

<div align="center">
  
<img width="799" height="877" alt="panel" src="https://github.com/user-attachments/assets/b3e81993-279b-4f07-b7d6-5f91da2d5d0b" />

</div>

---

## Install
1. Copy the `Puppetmaster` folder into `Interface\AddOns\`.
2. Start the client.

Open it with `/puppet` (or `/puppetmaster`) or the minimap button. Resize it with the width and height
sliders or by dragging the bottom right corner (default 640 x 700).
`/puppet mini` shows the small combat pad, `/puppet reset` restores size and position and
`/puppet stop` cancels queued messages. Key bindings are under Game Menu > Key Bindings > Puppetmaster.

---

<div align="center">
  
<img width="307" height="117" alt="icon puppetmaster" src="https://github.com/user-attachments/assets/83b333e9-7fb6-4248-a3a5-cda81ac0ae2d" />
<img width="355" height="152" alt="minipanel" src="https://github.com/user-attachments/assets/5073c68d-d939-45ab-896a-698154dd5444" />

</div>

---

## Pages
| Page | What it does |
|---|---|
| Roster | Your bots, group, guild and friends. Log in, invite, fill a party or raid. |
| Bot | One bot: strategies and saved setups, commands, gear sets, bags, spells, talents. |
| Orders | Group orders with a target selector (tanks, healers, DPS, melee, ranged, one bot, raid groups). |
| PvP | Attack-players, duel and PvP-flag rules, combat style, focus-fire orders, honor and arena stats. |
| Recruit | New class bots, re-gear, level up, add an account's characters, selfbot. |
| Raid | Build 8x5 layouts, balance, save 10 of them, invite and sort. |
| Quests | Share, abandon for all, accept, talk. |
| Settings | Chat hiding, auto release, stat polling, reward picker, linked accounts. |
| GM tools | Items, icons, graveyards and teleport helpers. GM accounts only. |

---

## PvP notes
Bots in your group join a battleground when you queue as a group, accept arena team invites by
themselves and switch to battleground tactics once inside. The `bg` strategy of the module is meant for
bots without a real player as master, so it is not offered here.
"Attack players" and "Duels" are on by default in the module.

---

## Uninviting and logging out
The addon never logs a bot out on its own. A bot that leaves your group stays logged in and, by
default, stays where it is until you invite it again. It is only disconnected if you press a
**Log out** button (which asks first) or type `.playerbots bot remove <name>`.
The server itself may log your bots out when you leave the game.

---

## Server notes
- `autogear`, `maintenance`, `addclass`, selfbot and account linking depend on your `playerbots.conf`.
- Re-gear, level up and randomize work only on `addclass` bots, out of combat.
- The module wiki lists quality re-gear (`init=green` and so on) as unreliable. The Autogear buttons on the Bot page work on any bot.
- Interface language: English. Class detection works on every client language.

---

## License
Copyright (C) 2026 weebz-slayer. GNU General Public License v2 (see `LICENSE`).
Item and graveyard data are generated from the [AzerothCore](https://github.com/azerothcore/azerothcore-wotlk)
world database, which is licensed under the GPL.

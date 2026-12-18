# Wolf Island release notes

## 0.5.7 — Split-screen frame timing

- The optional high-refresh launcher selects Vulkan with a 150 FPS cap. The normal executable keeps the Compatibility renderer. Cache the static radar map and stagger HUD refreshes across seats.
- Schedule split-screen route searches between physics ticks when possible. Reuse connected terrain samples and clearance scores for herd movement.
- Suspend idle animal reaction updates until local damage, network updates or a fall wakes them. Keep hopping animals animated.
- Added optional per-frame CPU timing and extended runs for the split-screen benchmark. Render scale, shadows, mesh detail and physics tick rate are unchanged.

## 0.5.6 — Field armory

- Revised the firearm silhouettes, stock contours, metal finishes, grips and checkering. Kept existing sight lines and action pivots.
- Reduced split-screen snapshot copying, combined limb hitbox updates, cached cabin exclusion checks and staggered pack perception. Native render scale and shadow settings are unchanged.

## 0.5.5 — Northern armory

- Reworked all 29 firearm models in Blender with carved stocks, inlaid metalwork and new store portraits.
- Added action-specific loading, shell and cartridge props, recoil springs and shared muzzle flashes. Gun stats and firing intervals stay the same.
- Fixed a hit reaction when a wolf takes a shot before its first physics tick.

## 0.5.4 — Northern light

- Reworked sky, sea, ground, tree colors, timber and shelter lighting. Dawn and dusk follow the shared clock. Night visibility for enemies is unchanged.
- Softened the surface detail on cloth and fur while retaining the Blender models and animations.
- Added dawn and dusk views to the atmosphere review. Use `--predators` to stage the wolf and bear near the cabin.

## 0.5.3 — Split-screen performance

- Kept native resolution and shadows. Reduced navigation, limb collision and distant animation work. Split sessions disable V-Sync and restore the previous setting on exit.
- Added an optional experimental Windows high-refresh launcher and a repeatable level 30 benchmark in the packaged game.

## 0.5.2 — Predator close-ups

- Added articulated jaws, teeth, tongues and blinking to bears, plus engraved bronze cheek guards and overlapping shoulder plates on the armoured polar bear. The face remains vulnerable.
- Reworked wolves’ stride, panting, bite, eyes and coat. Close-range fur and teeth drop out at distance to save rendering work.
- Added three close-up scenes to the preview tool. [Watch the five-shot reel](docs/media/Predators-0.5.2.mp4).

## 0.5.1 — Wolves and bears

- Reworked wolf markings, paws, neck ruff, running stride and jaw motion.
- Rebuilt brown and polar bear wrists, toes, claws, ears and muzzle. The swipe now follows the attack windup and recovers between blows.
- Animated remote bears between network updates.

## 0.5.0 — Island bestiary

- Rebuilt animal skins, fur, feathers, armor and costume details in Blender. Updated gait, attack and recovery motion across the cast.
- Animated remote wolves and wildlife between network snapshots. Reduced pose updates for distant animals independently in each split-screen view.
- Added a [36-second showcase](docs/media/Wolf-Island-0.5.0-bestiary.mp4) captured with the game’s controllers in staged scenes.

## 0.4.1 — Equine update

- Rebuilt both mounts in Blender, including new heads, shoulders, legs, feet, manes, tails and surface markings. Added a fitted bridle, girth and stirrups for the Horseman.
- Changed the animation to place hooves by speed and stance phase. The rider now follows the motion of the saddle.

## 0.4.0 — Rainbow patrol

- Added a host-controlled rainbow unicorn with 680 HP, a 0.95-second warning and a charge at 12.5 m/s. It hits once for 34 damage and respects shelter.
- Rebuilt the Horseman's mount and armor, polar bear plates, seasonal and military costumes, snow surfaces, mushrooms, field equipment, travel towers, piers and trim in Blender. Added photographic terrain, sky, foliage and building materials.
- Spread distant AI work across ticks, reused shared movement samples and shortened split-screen shadow passes. A verified navigation layout loads with separate search data for each player.
- Updated Windows builds and local development to Godot 4.8 stable. See [release checks](qa/realism/README.md) and [animation reel](docs/media/Wolf-Island-0.4.0-mobs.mp4).

## 0.3.0 — Winter field update

- Added Blender hunters, movement cycles, detailed wildlife, equipment, fitted holiday costumes, layered foliage, furniture, cabin and lighthouse detail.
- Added articulated falls, a damped first-person kick and movement sounds for different surfaces. Restored the standing rig on revival.
- Compressed remote snapshots, bounded the queue for slower players and kept split-screen updates local. Everyone in a session needs the same build.
- Separated tree collisions from building and terrain collisions for flight. Improved ground movement across steep transitions and obstacles.
- Reduced the flamethrower to 8 loaded and 25 reserve. Death removes half the weapon copies, including stored copies. Losses round up with one starter guaranteed. A revival preserves what remains.

## 0.2.9 — Snowman army

- Added an optional encounter on levels 2–29. A six-second warning precedes a group of five to ten snowmen, scaled to the level and party size.
- Snowmen raise a mitten for 0.8 seconds, then lob snowballs at a fixed spot. A direct hit deals 8 damage before resistance and causes no bleeding. Snow Guard cuts that damage by 35% on the first stack.
- Added six outfits, a radar icon, snow impact effects and a snowman silhouette in shot review. The host decides hits for local and online hunters.

## 0.2.8 — Christmas at the lighthouse

- Added trees and presents to the terrace and living room, stockings by the stove, wreaths by the bed and doors, and strings of lights along the rooflines.
- Decorated the lighthouse windows, balcony, armory and lantern room with evergreen garlands, bows, ornaments and folded stars.
- The decorations share 20 rendering batches and two short-range lights. They have no collision or gameplay effects.

## 0.2.7 — Internet invites for split-screen hosts

- Cloudflare address publication can take up to 30 minutes. Hosts can resume local play while the elapsed time updates in Pause.
- After eight seconds, the game tries LocalTunnel automatically. **USE BACKUP RELAY** starts it immediately, even on a PC without the Cloudflare helper. A public check verifies the encrypted connection before the game copies the backup invite.
- The backup uses a fresh host certificate and checks its SHA-256 fingerprint against the private invite. Player data and the invite code travel inside the encrypted game connection.
- **HOST LAN / VPN** opens a direct connection from a two- or three-player split-screen game and displays the host’s private addresses. Closing or losing a relay leaves the local run intact.
- The Gringe discovery cue now uses [measures 2–9 from the 1888 Grieg score](assets/audio/GRINGE_SCORE.md), played once per army.

## 0.2.6 — Christmas co-op and armoured polar bears

- Two or three local split-screen hunters can host online friends, with a shared four-player limit. Main-menu shortcuts and P1 pause controls open/copy/close internet access while preserving the local expedition.
- Internet hosting waits for a fresh relay address to resolve before copying the invite, avoiding failures during DNS propagation. Startup remains cancellable and leaves local play intact.
- Unified local/network event delivery preserves per-player rewards, powers, friendly fire, death/revival and all-player run resets. Disconnecting online guests leaves local play intact.
- Reserved body-clear cabin spawns keep all four hunters at least 1.2 metres apart, fixing overlapping players and hats blocking a teammate's camera.
- Hunters wear Christmas hats in stable player-slot colors: red, blue, green and purple. Hats remain visible in werewolf form and after revival; each uses two batched meshes.
- Added optional armoured polar bear patrols from level 18: 1–3 white bears with 520 HP, real steel armor and exposed head, legs and rear. Armor reduces ordinary damage by 65%, or 35% for high-penetration ammunition; each awards 60 credits.

## 0.2.5 — Run resets and new enemies

- Every new expedition resets **every hunter to 0 credits and no powers**, including wipe retries and starts after victory. Explicit unlocked Starting Credits apply to that new run only. Continue resumes the active expedition; ordinary cabin recovery preserves resources.
- Every death immediately removes **half the total power stacks, rounding loss up**, once per life. Paid and end-of-wave resurrection retain only the remainder.
- Stacks diminish more gently: **100%, 75%, 56.25%, 42.19%…**. Reduction perks compound remaining costs, keeping resistance, reloads and stamina use above zero.
- From wave 5, optional **Gringe armies of 6–12** arrive with a warning and a discovery cue. Sacrifice a wounded Gringe for **Stolen Momentum**, adding 10% sprint speed at the first stack.
- Wave 30 adds a required **Headless Horseman with 2,400 HP** alongside its wolves, werewolves and trolls. The mounted boss warns for 1.4 seconds, then commits to a straight 10-metre gallop at 8 m/s. Sidestep and attack during recovery.
- Angel/Santa batching cuts draw calls by **72%** in the fixed 48-flyer benchmark; collision-query allocations and repeated landing searches are reduced. See [performance checks](docs/flyer_performance.md).


## 0.2.4 — Navigation and enemy behavior

- Reviewed navigation and behavior across wolves/werewolves, wildlife, guardians, ground combatants and flying enemies.
- Corrected asymmetric slope links, sparse edges that crossed blocked ground, bridge recovery between graph nodes, disconnected searches and reused search state.
- Improved pursuit replanning, blocked-waypoint recovery, target selection and warning/idle animation, including wolf behavior while all hunters are sheltered.
- Added explicit warned attacks, timed retreat and re-engagement for Santa and angels; improved crow retreat and bounded obstacle avoidance with swept flight volumes.
- Added one-time spatial discovery music: Santa's hohoho followed by Jingle Bells, and Zie ginds komt de stoomboot for Sinterklaas. Reliable co-op events prevent duplicate or stale playback.

# Wolf Island 0.2.3 — 5 December 2026

- Added northern lights as a possible night condition, with animated green/violet curtains, winter-weighted chance and synchronized sky animation in co-op.
- Added optional pairs of pumpkin men from wave 3. Each has 240 HP, a glowing carved pumpkin head and a telegraphed, committed rush.
- Added the pumpkin man's Harvest Mending ritual perk, reducing bandage application time by 25% with diminishing later stacks.
- Added optional pairs of blocky creepers from wave 4, with proximity-triggered hissing/flashing fuses, retreat cancellation and one authoritative explosion with distance falloff and solid-cover protection.
- Added the creeper's Blast Ward ritual perk, reducing explosion damage by 25% with diminishing later stacks, including hunter explosives.

# Wolf Island 0.2.2 — 5 December 2026

- Made the home's exterior tower ladder climbable with keyboard and controller controls, including safe entry and exit at both ends.
- Added separate upper-floor movement for the tower interior and full outside balcony, preserving access to the armory beneath it. The upper glass room has an open doorway and the balcony has enough width to walk around it.
- Opened an internal connection between the retained main house and the new west wing, with routes through all main-house rooms.
- Repainted the retained red exterior white to match the rest of the house.
- Synchronized ladder movement and upper-floor positions in co-op; ground-floor shop and coffee access remain on their own floor.

# Wolf Island 0.2.1 — 5 December 2026

- Ground enemies route around the house and terrace footprint with 1.5 m clearance. Coastal links, bridge decks and pursuit goals respect the same exclusion; stranded actors recover to a connected outdoor position. Grounded devils now navigate around obstacles. Fixed wolves repeatedly discarding unfinished routes while waiting or separating from packmates.
- Removed house fences, glass railings, door leaves and unnecessary furnishings. Widened entrances and opened a direct passage between the wing and tower. The recovery bed remains.
- Moved the armory and coffee into the tower as a shallow wall display. Removed the outdoor kiosk and its navigation obstacle. Players may re-enter the house during a mission; shopping is available in the tower and outlying supply rooms.
- Added optional flocks of red-eyed crows from the early game. Birds have 45 HP, circle overhead, caw and raise their wings for 1.1 seconds, then dive toward a fixed aim point at 7.2 m/s. A hit deals 8 damage; each bird recovers before attacking again. At most one bird attacks each hunter, with two across the flock. Walls and roofs block flight and attacks.
- Crow combat, flight poses, warnings, injuries and ritual rewards are synchronized in co-op. Incapacitated birds descend for sacrifice. **Crow’s Focus** reduces weapon spread by 15% at the first stack, then adds half the previous stack’s contribution, and combines with Dead Eye.

# Wolf Island 0.2.0 — 5 December 2026

## Encounters and rewards

- Sinterklaas arrives with a gang of Piet helpers as an optional early encounter.
- Santa flies a sleigh pulled by four reindeer, calls “ho ho ho,” and throws visible presents at 8 m/s. Presents aim at the hunter's position when fired and do not home in.
- Zombie waves are possible from the opening hunt. All three new events have an advance warning and do not change the main mission quota.
- The final mission replaces the vampire with exactly 10 trolls, each with 1,000 HP, alongside 15 wolves and 5 werewolves. Troll club attacks have a visible windup, including on co-op clients.
- Each new enemy grants its own boon through the existing incapacitation/sacrifice system. Incapacitated Santa descends so the ritual is reachable.

| Enemy | New boon | First stack |
|---|---|---|
| Sinterklaas | Generous Patron |20% more earned credits|
| Piet | Chimney Agility |25% faster crouched movement|
| Santa | Sleighrunner |20% less sprint stamina consumption|
| Zombie | Unyielding |20% more maximum health|
| Troll | Stoneblood |10% less incoming damage|

Repeated stacks contribute 100%, 50%, 25%… of the initial benefit. Personal perks persist between saved sessions.

## Expedition economy

- Finishing wave 30 resets every participant's money to zero and clears the completed checkpoint. Records remain. Ordinary round transitions, saving, reconnecting and defeat retain the wallet.
- Late network rewards cannot refill a completed wallet. New players cannot join a completed expedition and accidentally lose their savings.
- All 38 weapon purchase prices increase by 50%, rounded up to the next whole credit. The initial musket is still granted free. Ammunition, medical and revival prices are unchanged.

## Island

- Replaced the cabin exterior with the selected narrow-wing, glazed-tower timber lighthouse remodel used in the planning drawings. Only runtime geometry is included in the game repository.
- Added clear, overcast, rain, light snow and fog conditions, with different day/night visibility. Conditions match across co-op players, and precipitation follows each local view and stops under shelter.
- Tijgertje and Sirius are domestic-sized guardians. Saddles, riding and mount controls are removed.
- Boats, boarding controls and boat map markers are removed. Existing bridges and fast travel remain.

## Build

Windows x64 package, Godot 4.6.2 Standard. See `releases/windows/build.json` for source commit and SHA-256 checksums. Extract the ZIP and launch `WolfIsland.exe`.

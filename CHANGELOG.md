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

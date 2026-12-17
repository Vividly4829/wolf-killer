# Wolf Island 0.2.6 validation

## Playing together

1. Everyone extracts the same Windows release. Connect a controller to the split-screen PC.
2. Choose **2 LOCAL + ONLINE FRIENDS**. Player 1 uses keyboard/mouse in the top view; Player 2 uses the controller in the bottom view.
3. When the invite is ready, use **COPY INTERNET INVITE** in Player 1's pause menu and share it with your friend. The friend pastes the complete invite into **JOIN** on their PC.
4. Resume play and keep the host game open. The session supports four hunters total, including the local seats.

Three local hunters can invite one online hunter. Existing two- or three-player local sessions can select **HOST INTERNET / INVITE FRIEND** from P1's pause menu without restarting. **CLOSE ONLINE ACCESS** disconnects online guests and keeps local play running. Four local hunters fill the session. A split-screen PC hosts; remote joining remains single-local-player.

The first internet host downloads the existing verified Cloudflare helper. Internet invites use the existing experimental free relay. P1 can cancel startup from Pause; a relay failure leaves the local expedition available.

## Gameplay checks

- `test_christmas_hats.gd`: 33 checks passed. Four distinct slot colors (red/blue/green/purple), independent of network IDs; two meshes per hat; no repeated snapshot rebuild; death, revival and werewolf transformation preserve the hat; ordinary enemy rigs do not receive player hats.
- `test_armoured_polar_bear.gd`: 18 checks passed. Real plate hitboxes, 65% ordinary or 35% high-penetration damage reduction, exposed head/rear/legs, incapacitation and armor pose, one 60-credit bounty, cleared corpse collision, level-18 gating and three-bear encounter cap.
- `run_gringe_horseman_network.py`: expanded real ENet host/client checks passed for polar spawn, quota preservation, health/scale, movement, armor and limbs, actual remote weapon damage, armor report/bear X-ray and death replication. Existing Gringe/Horseman coverage remains included.
- `test_run_resources.gd`: the four-local-seat resource regression passed after changing the shared transport routing. New runs, wipe retries and victory clear every hunter's money/powers; once-per-life power loss, resurrection, Continue, starting-credit override, primary and backup saves remain covered. The expanded test also checks four sheltered, body-clear spawns and all six pairwise separations (at least 1.2 metres).
- `test_invite_readiness.gd`: 15 checks passed for unpublished pending/failed/empty DNS results, cache refresh and retry spacing, successful publication exactly once, cancellation, timeout and a temporarily full resolver queue.
- `test_split_session.gd`: final native run passed all 78 checks with exit 0 and no engine errors, warnings or leaks. It exercises separate WASD/mouse and controller ownership, movement/jump, pickup/shop, firing, travel, opening/closing a real listener without replacing either local player or profile, P2 join rejection, simultaneous independent input while hosting, death/restart and replication. An initial shop assertion hit a nearby random pickup instead; the fixture now clears that pickup before testing the store interaction.
- `test_hybrid_host_ui.gd`: menu/pause entry points, P1-only hosting, failed listener bind, preserved run/profile data, local rewards with a listener, closing online access and simulated relay failure passed. The deliberately occupied-port check emits one expected ENet creation error and then verifies the local game remains intact.

Visual inspection caught a pre-existing spawn overlap: navigation snapping placed P1/P2 only 25 cm apart. Deterministic, body-clear seat reservations now separate them by 1.75 m on the current map. The final split view was inspected with the hat obstruction removed. Main-menu and P1 pause-menu controls were also rendered and inspected.

Native rendered previews were visually inspected for four player hats and the white polar bear with steel plates. Generated captures are in `qa/holiday-coop/` and `qa/run-update/armoured-polar-bear.png` (ignored local artifacts).

## Mixed network scenario

`tools/run_mixed_websocket.py` starts an actual two-seat split host and separate guest processes. It exercises two accepted online guests, a rejected fifth hunter, disconnect and replacement join. Checks cover stable player slots/hats, money and powers, broadcasts, real authoritative online-to-local and local-to-online weapon hits, revivals, wave recovery and all-player new-run resets.

Authenticated localhost WebSocket validation passed all 68 checks across five processes, with zero engine errors or leaked resources. The final ENet run passed all 62 checks across five processes, with zero engine errors, warnings or leaked resources. It covers the same mixed-player routing, combat, revival, reset and reconnect scenario.

Reproduce with `python tools/run_mixed_websocket.py --transport websocket` or `--transport enet`. The `public` transport uses the production helper, authenticated TLS invite and temporary test clients; it cleans up its helper and temporary invite. No invite is sent to another person.

Public internet validation remains **unverified because the relay issued unresolvable hostnames**. Initial quick-tunnel registration succeeded, but the separate guest saw zero DNS addresses. One earlier hostname later returned actual A/AAAA records; subsequent fresh hostnames returned system SERVFAIL and public-resolver NXDOMAIN, including a check 4 minutes 47 seconds after registration. Both final production attempts withheld the unusable invite and timed out at the three-minute bound. No online guest could be launched in those gated attempts.

The production readiness fix uses queued, nonblocking DNS, retries every two seconds while clearing only that hostname's cached failure, and publishes/copies only after a positive result. Cancellation or timeout preserves the local expedition. Local WebSocket/LAN results establish the mixed-session behavior, but do not establish public relay availability. No further public attempts were made after the final bounded retry. Cleanup verified zero relay helpers, mixed-test processes or temporary invite/marker files.

Tests use isolated/transient profiles. Network processes run on this PC; this is not a physical controller or remote household bandwidth playtest. The visual previews use the native renderer.

## Windows package

Built from source commit `8528c08` using Godot 4.6.2. Resource import, navigation-cache verification, Windows export and every ZIP member CRC passed. The executable reports file/product version `0.2.6.0`; its headless startup smoke exited 0 with no script/runtime errors. As in 0.2.5, forced smoke-test shutdown emits Godot's ObjectDB cleanup warning (`qa/release/export-smoke.log`). `releases/windows/build.json` records the exact source commit, sizes and SHA-256 checksums. The ZIP is 68,932,203 bytes.

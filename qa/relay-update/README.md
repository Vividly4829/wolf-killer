# Wolf Island 0.2.7 multiplayer checks

Install the same build on both PCs. From the main menu, choose **2 LOCAL + ONLINE FRIENDS**. The top player uses keyboard/mouse and the lower player uses a controller. Press **RESUME** and keep playing. When the invite is ready, Player 1 can use **COPY INTERNET INVITE** in Pause. Send the entire link privately. The friend pastes it into **JOIN** inside the game.

For a session that never starts Cloudflare, select local **2 PLAYERS** first. From Player 1’s pause menu use **USE BACKUP RELAY**. For direct play on a shared LAN or VPN, choose **HOST LAN / VPN** and enter the corresponding host IP in **JOIN**. The direct option uses UDP 27896. A private LAN address only works for someone who can reach that network.

## Hosting behavior

- Cloudflare has a 30-minute DNS budget from tunnel registration. Its optional first-time helper download and initial connection have separate deadlines.
- The game starts the backup after eight seconds of waiting, or immediately on primary failure. A failed backup leaves the same pending Cloudflare address in place. Cancellation removes pending work. The winning route stays selected and the other route is closed.
- The backup uses the [LocalTunnel protocol](https://github.com/localtunnel/localtunnel). An inner TLS session protects the game across both network legs. Each host generates a temporary key and certificate, and the private invite contains a SHA-256 fingerprint and a separate 192-bit authentication token. The public relay request receives neither value. The temporary private key stays in memory.
- The host verifies a fresh public connection before offering a backup invite. The probe never signs in as a hunter. Closing online access disconnects online guests without resetting local profiles or the current expedition.
- The independent service allocated two public connections during testing. A two-player split host can therefore fill all four seats. The displayed lobby limit reflects the provider allocation, so a solo host may have room for only two guests through this route.

## Checks

Tests use isolated profiles and separate processes on the same Windows PC. Live tests go through the external relay and back, which exercises real public routing and TLS. They do not simulate two different household networks. Public relay availability can change.

| Check | Result |
| --- | --- |
| Cloudflare only, two local hunters and one public guest | The external TLS invite resolved, both local seats remained active, the guest reached the split host and both processes exited 0. |
| Automatic fallback | The normal host path selected LocalTunnel, released the pending Cloudflare helper and DNS request, then accepted a separate guest. All 15 checks passed, including shared earnings, powers and roster colors. |
| Backup-only public run | 74 checks passed across five processes. Two online guests joined a two-seat host without Cloudflare. The full relay refused an extra connection. The guests received rewards, damage, revivals and new-run resets. A replacement joined the freed seat without changing the remaining hunters’ identities. |
| Backup connection | A public encrypted preflight completed in 1.6 seconds in the focused test. A fresh client verified the session certificate and exchanged 32 KiB. Deliberately substituted certificates, untrusted hostnames and invalid relay allocations were rejected. |
| Direct LAN / VPN transport | 67 checks across five ENet processes passed, including independent local/guest state, capacity, combat, revival, reset, disconnect and rejoin. Tested over loopback. |
| DNS and cancellation | 32 deterministic checks, including simulated 15-minute publication, 30-minute expiry, early backup, helper exit and failure recovery. |
| Menu and pause | 31 native-renderer checks passed. Screenshots were inspected for visible controls and status wrapping. A deliberately occupied port is used to exercise hosting failure. |
| Stream bridge | 14 checks passed for simultaneous 512 KiB streams, short writes, stalled receivers, bounded buffering and cleanup. |
| Gringe audio | The [1888 score excerpt](../../assets/audio/GRINGE_SCORE.md) passed the three transcription/rendering tests, 17 actor checks and the two-process co-op regression. |

Run the real routes with `python tools/run_mixed_websocket.py --transport backup`, `--transport auto --smoke`, `--transport public --smoke` or `--transport enet`. The public tests start temporary sessions and use a host and guest on this PC. Test connections, temporary invite files and markers are released on exit. Local test images and logs are ignored by Git.

The public test host logged an mbedTLS `-0x6c00` diagnostic when remote guests deliberately closed their connections. The host removed those players, accepted a replacement and completed the remaining checks. All five processes exited 0. Public servers can also refuse an allocation temporarily. The game retries transient failures up to three times and keeps the pending Cloudflare route alive when available.

## Windows release

Godot 4.6.2 exported the Windows x64 build from source commit `ca94afa`. Import, deterministic navigation validation, release export, archive CRCs, SHA-256 checks against the ZIP and embedded executable, and the packaged relay-script inventory all passed. The packaged executable reports `0.2.7.0`. Its 120-frame headless QA startup exited 0 without script errors, with the existing ObjectDB cleanup warning on forced exit. The [build manifest](../../releases/windows/build.json) contains the full source commit and checksums.

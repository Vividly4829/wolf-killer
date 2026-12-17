# Snowman army in Wolf Island 0.2.9

Godot 4.6.2 on Windows passed 707 checks across the following suites.

| Suite | Checks |
| --- | ---: |
| Solo snowman encounter | 19 |
| Snowball flight, hits, cover and cleanup | 29 |
| ENet host and guest in separate processes | 43 |
| Native model preview and animation | 9 |
| Two-player split-screen seasonal integration | 50 |
| Campaign progression and optional encounters | 392 |
| Ritual powers | 115 |
| Armoured polar bears and creepers | 50 |

The guest saw the raised mitten and the snowball. One direct hit reduced the guest from 100 to 92 HP without bleeding or damaging the host. In split screen, the second hunter with Snow Guard and Stoneblood lost 4.68 HP and the first hunter lost none. The network run used local loopback. Public relays were outside this test.

The Windows package passed archive integrity checks. Its extracted executable reported version 0.2.9.0 and completed the automated play session on a separate QA profile.

## Repeat the network test

Start the host from the project root. Once the console prints `SNOWMAN_NETWORK_HOST_LISTENING`, run the second command in a separate terminal.

```sh
godot --headless --path . --script res://tests/test_snowman_network.gd -- --host --port=32172
godot --headless --path . --script res://tests/test_snowman_network.gd -- --port=32172
```

# WBC ADV Web entry point

Use the Godot 4.8 Web release template without threads and set **Html > Custom HTML Shell** to `res://web/shell.html`, **Canvas Resize Policy** to None (0). Serve the exported folder over HTTPS (or localhost for development); don't open the HTML as a file. The shell holds one exclusive browser Web Lock per origin while loaded, and uses the physical page visibility event to pause simulation before the browser throttles it. A second tab never starts the engine or writes the wallet.

The canvas has a 360×640 drawing buffer and fits within the browser safe-area insets. All explicit UI taps are at least 44 logical pixels in height or width where appropriate. The legacy web shell should not be substituted: the game fails closed if the session bridge is absent.

The browser stores wallet, receipts, roster, rank, tier and preferences together as one synchronous storage update. Native uses alternating atomic journal slots. Active combat state does not advance while the game is hidden and is not restored after closing the app; reopening starts a fresh run only after Start. Offline accrual uses at most four hours per absence and carries the sub-ten-minute remainder. If storage becomes unavailable the run freezes, avoiding an unjournaled payout.

## Native checks

Run in a fresh data directory so the test does not touch somebody's profile:

```sh
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s res://game/profile/tests/profile_test.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s res://game/profile/tests/entrypoint_test.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s res://game/profile/tests/entrypoint_test.gd -- --full
```

The scenario harness launches the configured main scene and exercises its actual UI callbacks with the real Combat model. The full-run timeout explicitly waits real monotonic time (including a hidden interval). These checks are independent of Web export, graphical assessment and physical mobile device testing.

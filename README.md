# LaunchdMonitor

A small macOS menu bar app for `launchd` jobs.

- Lists the jobs in `~/Library/LaunchAgents`, `/Library/LaunchAgents` and `/Library/LaunchDaemons`
- Shows schedule, state, PID and last exit code
- Run now, load, unload, open log, show the plist (your own jobs only)
- Warning icon when one of your loaded jobs has a non-zero exit code

## Build

Needs macOS 13 or later and the Xcode Command Line Tools.

```sh
./build.sh
open ~/Applications/LaunchdMonitor.app
```

`LaunchdMonitor.app/Contents/MacOS/LaunchdMonitor --list` prints the jobs in the terminal.

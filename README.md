# LaunchdMonitor

A small macOS menu bar app for `launchd` jobs.

Your coding agents often offer to build small local routines with `launchd`. Soon you have several, and it is hard to keep track of them. This small utility shows them in one place.

<img src="docs/screenshot.png" width="496" alt="The menu bar icon and the job list window">

- Lists the jobs in `~/Library/LaunchAgents`, `/Library/LaunchAgents` and `/Library/LaunchDaemons`
- Shows schedule, state, PID and last exit code
- Run now, load, unload, open log, show the plist (your own jobs only)
- Warning icon when one of your loaded jobs has a non-zero exit code

## Install

Needs macOS 13 or later.

```sh
xcode-select --install   # only if you have no Swift compiler
git clone https://github.com/xlts/launchd-monitor.git
cd launchd-monitor
./build.sh
open ~/Applications/LaunchdMonitor.app
```

The app is built and signed on your Mac. To update, run `git pull && ./build.sh`, then restart the app.

To remove it, turn off "Open at login", quit the app and delete `~/Applications/LaunchdMonitor.app`.

`~/Applications/LaunchdMonitor.app/Contents/MacOS/LaunchdMonitor --list` prints the jobs in the terminal.

## License

MIT. See [LICENSE](LICENSE).

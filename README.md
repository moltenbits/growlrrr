![growlrrr](social-preview.png)

Inspired by [terminal-notifier](https://github.com/julienXX/terminal-notifier) and [alerter](https://github.com/vjeantet/alerter), which solved this problem for years until breaking changes in macOS prevented them from 
displaying custom app icons. The name is a nod to [Growl](https://growl.github.io/growl/), the original macOS notification framework, now enhanced with 3 r's. It also just happened to be a domain name I had laying around.

## Installation

### Quick Install

```bash
curl -fsSL https://raw.githubusercontent.com/moltenbits/growlrrr/main/install.sh | bash
```

### Homebrew

```bash
brew tap moltenbits/tap
brew install growlrrr
```

### Manual Install

Download the latest release and install manually:

```bash
# Download and extract
curl -L https://github.com/moltenbits/growlrrr/releases/latest/download/growlrrr-VERSION-macos.tar.gz | tar xz

# Install (requires admin privileges)
sudo mv growlrrr.app /Applications/
sudo ln -sf /Applications/growlrrr.app/Contents/MacOS/growlrrr /usr/local/bin/growlrrr
sudo ln -sf /Applications/growlrrr.app/Contents/MacOS/growlrrr /usr/local/bin/grrr
```

### From Source

```bash
git clone https://github.com/moltenbits/growlrrr.git
cd growlrrr
make install
```

> **Tip:** `grrr` is installed as a shortcut for `growlrrr` for easier autocomplete.

### Uninstall

```bash
curl -fsSL https://raw.githubusercontent.com/moltenbits/growlrrr/main/uninstall.sh | bash
```

Or with Homebrew: `brew uninstall growlrrr`

## Usage

### Send a notification

```bash
# Simple notification
grrr "Build complete"

# With title
grrr --title "CI Pipeline" "All tests passed"

# With title and subtitle
grrr --title "Deployment" --subtitle "Production" "Successfully deployed v2.1.0"

# With custom sound
grrr --sound Ping "Task finished"

# Silent notification
grrr --sound none "Background task complete"

# With click action (opens URL when clicked)
grrr --title "PR Ready" --open "https://github.com/..." "Review requested"

# Execute a command when clicked
grrr --execute "open ~/Downloads" "Download complete - click to view"

# Open a specific app when clicked
grrr --execute "open -a Safari" "Click to open browser"

# Run a script when clicked
grrr --execute "./scripts/deploy.sh" "Ready to deploy - click to start"

# Return to where the notification was sent from when clicked
# (see "Reactivation" below)
grrr --reactivate "Task complete - click to return"

# Chain commands
grrr --execute "cd ~/project && make test" "Click to run tests"

# Combine --open and --execute (both run when clicked)
grrr --open "https://github.com/..." --execute "afplay /System/Library/Sounds/Glass.aiff" "PR merged!"

# With image attachment (appears on right side)
grrr --image ./screenshot.png "Build artifact ready"

# Wait for user interaction
grrr --wait "Click me to continue"

# Group related notifications
grrr --threadId "build-123" "Step 1 complete"
grrr --threadId "build-123" "Step 2 complete"
```

### Custom Notification Icons

macOS displays the sending application's icon on every notification—there's no way to override this per-notification. To show a custom icon, you need a separate app bundle with that icon.

The `grrr apps add` command creates lightweight app bundles in `~/.growlrrr/apps/`, each with its own icon and bundle identifier. When you send a notification with `--appId`, growlrrr runs from that app's bundle, so macOS displays its icon.

This is useful for:
- **CI/CD pipelines**: Different icons for build success vs failure
- **Multiple services**: Distinguish notifications from different tools or projects
- **Visual priority**: Use distinct icons for alerts vs informational messages

```bash
# Create a custom app with an icon
grrr apps add --appId MyCIBot --appIcon ./ci-icon.png

# Or create one from an installed macOS app's icon and name.
# The app name is derived from the bundle (e.g., "Xcode", "Code"),
# and can be referenced with --appId afterward.
grrr apps add --bundleID com.apple.dt.Xcode    # creates "Xcode", use --appId Xcode
grrr apps add --bundleID com.microsoft.VSCode   # creates "Code", use --appId Code

# Override the derived name while using the app's icon
grrr apps add --bundleID com.apple.dt.Xcode --appId MyXcode

# Send notifications using the custom app
grrr --appId MyCIBot --title "Build" "Passed!"
grrr --appId Xcode --title "Build" "Failed!"

# Create another custom app with a different icon
grrr apps add --appId DeployBot --appIcon ./deploy-icon.png
grrr --appId DeployBot "Deployed to prod"

# Update an existing app's icon
grrr apps add --appId MyCIBot --appIcon ./new-icon.png

# List custom apps
grrr apps list
grrr apps list --json

# Remove a custom app
grrr apps remove MyCIBot
grrr apps remove MyCIBot --force  # skip confirmation
```

Custom app bundles are stored in `~/.growlrrr/apps/` and persist across runs.

### List notifications

```bash
# List delivered notifications (visible in Notification Center)
grrr list
grrr list --json

# List pending (scheduled) notifications
grrr list --pending
```

### Clear notifications

```bash
# Clear all notifications (both pending and delivered)
grrr clear

# Clear specific notification by ID
grrr clear abc-123

# Clear only delivered notifications
grrr clear --delivered

# Clear only pending (scheduled) notifications
grrr clear --pending
```

### Manage permissions

```bash
# Request notification permission
grrr authorize

# Check authorization status
grrr authorize --status

# Open System Settings to notification preferences
grrr authorize --open-settings
```

### Automatic notifications for long-running commands

Add to your `~/.zshrc` (or `~/.bashrc`):

```bash
eval "$(grrr init)"
```

Any command that runs longer than 10 seconds will automatically send a notification when it finishes. Clicking the notification reactivates your terminal window/tab.

#### Configuration

| Variable | Description | Default |
|---|---|---|
| `GROWLRRR_THRESHOLD` | Minimum seconds before notifying | `10` |
| `GROWLRRR_IGNORE` | Colon-separated commands to skip | `vim:nvim:vi:less:more:man:ssh:top:htop:tail:watch:tmux:screen` |
| `GROWLRRR_ENABLED` | Set to `0` to disable | `1` |
| `GROWLRRR_TITLE` | Fixed title; the default `✅ cmd` / `❌ cmd` moves to subtitle | _(none)_ |
| `GROWLRRR_APPID` | Custom app to send from (see `grrr apps add`) | _(none)_ |

```bash
# Notify after 30 seconds instead of 10
export GROWLRRR_THRESHOLD=30

# Also ignore docker and kubectl
export GROWLRRR_IGNORE="vim:nvim:vi:less:more:man:ssh:top:htop:tail:watch:tmux:screen:docker:kubectl"

# Use a fixed title — command status moves to subtitle
export GROWLRRR_TITLE="My Project"

# Send from a custom app (for a distinct icon in Notification Center)
export GROWLRRR_APPID=MyCIBot

# Temporarily disable
export GROWLRRR_ENABLED=0
```

To specify the shell explicitly: `eval "$(grrr init --shell zsh)"`.

### Claude Code integration

growlrrr integrates with [Claude Code](https://docs.anthropic.com/en/docs/claude-code) hooks to replace its built-in notifications with native macOS notifications. The advantage over Claude Code's own notification system is that each terminal session can have its own notification identity via `--appId` — when you have multiple Claude Code sessions running, you can tell which one needs your attention. Clicking a notification reactivates the specific terminal window and tab it came from.

**Important:** Disable Claude Code's built-in notifications to avoid redundant alerts. In Claude Code, run `/config` and set `"notifications"` to `"disabled"`, or pass `--notifications disabled` on the command line.

Generate the hooks configuration:

```bash
grrr init --format claude
```

The legacy format name `claude-code` remains available as an alias for `claude`.

To route the hooks through an existing custom growlrrr app, include its app ID:

```bash
grrr init --format claude --appId MyAppName
```

The generated notify and dismiss commands will both include `--appId MyAppName`. Create the custom app first with `grrr apps add`.

Copy the output into your project's `.claude/settings.json` (or merge into an existing one). This configures three hooks:

- **Stop** — runs `grrr hook notify` when Claude finishes responding. The notification shows "Claude is waiting for your input" and the start of Claude's last message
- **Notification** — runs `grrr hook notify` when Claude needs attention (permission prompts, idle checks, etc.)
- **UserPromptSubmit** — runs `grrr hook dismiss`, which clears any outstanding notification for the current session

The notification identifiers are derived from `--appId` (or `GROWLRRR_SESSION_ID`), so each terminal session's notifications are managed independently. The shell hooks from `grrr init` will also dismiss Claude Code notifications when you return to a regular shell prompt.

#### Gating notifications

Not every turn end deserves a notification. If Claude Code is driven by another tool (a peer agent pushing messages into the session, for instance), `--gate` lets an external command decide whether a hook should act. growlrrr runs the gate through `/bin/sh -c` before doing anything, with the hook JSON it received on stdin piped to the gate's stdin, and reads the exit code:

- **0** — proceed: send the notification, or clear it for `dismiss`
- **1** — do nothing, exit 0 quietly
- **anything else**, or a gate that cannot be started — proceed and print a one-line warning to stderr, so a broken gate never silences you

The gate's stdout is diverted to stderr, since Claude Code parses a hook's stdout. With `--appId`, the gate runs once in the outer process before growlrrr re-executes itself from the custom app bundle.

Pass `--gate` to `grrr init` to put it on every generated hook line. [Sideband](https://github.com/moltenbits/sideband), which lets Claude Code and Codex delegate to each other, ships a gate that answers from its journal whether a turn end is the operator's business:

```bash
grrr init --format claude --appId Sideband --gate "sideband hook notify"
```

### Codex integration

growlrrr can also generate Codex configuration for native macOS notifications:

```bash
grrr init --format codex
```

To route the hooks through an existing custom growlrrr app, include its app ID:

```bash
grrr init --format codex --appId MyAppName
```

The generated notify and dismiss commands will both include `--appId MyAppName`. Create the custom app first with `grrr apps add`.

Copy the output into `~/.codex/config.toml` (or merge the generated hook tables into an existing config). The generated config disables Codex's built-in TUI notifications and uses Codex lifecycle hooks instead, so `grrr hook notify --codex` receives Codex's hook JSON and can include details such as the final assistant message, requested tool, command, or permission reason.

This configures three hooks:

- **Stop** — runs `grrr hook notify --codex` when Codex finishes a turn. The notification shows "Codex is waiting for your input" and the start of Codex's last message
- **PermissionRequest** — runs `grrr hook notify --codex` when Codex needs approval, using `tool_name`, `tool_input.description`, and `tool_input.command` when available
- **UserPromptSubmit** — runs `grrr hook dismiss`, which clears any outstanding notification for the current session

User-level `~/.codex/config.toml` hooks work across projects. Project `.codex/config.toml` hooks can also work, but only after the project is trusted and the hook has been reviewed in Codex.

`--gate` works the same way as for Claude Code (see [Gating notifications](#gating-notifications)): the gate command gets Codex's hook JSON on stdin, exit 0 proceeds, exit 1 skips quietly, and any other outcome proceeds with a warning. To put a gate on every generated line:

```bash
grrr init --format codex --appId Sideband --gate "sideband hook notify"
```

### Antigravity integration

growlrrr can also generate Antigravity `hooks.json` configuration for native macOS notifications:

```bash
grrr init --format antigravity
```

`agy` is available as an alias for `antigravity`. To route the hooks through an existing custom growlrrr app, include its app ID:

```bash
grrr init --format antigravity --appId MyAppName
```

Copy the output into your project's `.agents/hooks.json` or global `~/.gemini/config/hooks.json` (or merge the `"growlrrr"` key into an existing `hooks.json`). This configures two hooks:

- **Stop** — runs `grrr hook notify --antigravity` when execution stops. It reads the latest assistant response from the hook's `transcriptPath`, skips stops cancelled by the user (`USER_CANCELED`) or waiting on background tasks (`fullyIdle: false`), and writes the JSON response Antigravity expects on stdout
- **PreInvocation** — runs `grrr hook dismiss --antigravity` before the model runs, dismissing outstanding notifications and notifying application adapters on the first invocation of each turn (`invocationNum: 0`)

`--gate` works the same way as for Claude Code and Codex (see [Gating notifications](#gating-notifications)):

```bash
grrr init --format antigravity --appId Sideband --gate "sideband hook notify"
```

#### Hook Options

`grrr hook notify` accepts options to customize behavior:

| Option | Description | Default |
|--------|-------------|---------|
| `--title`, `-t` | Notification title | `Growlrrr` |
| `--message`, `-m` | Notification message; when set, stdin JSON is optional | _(from hook JSON)_ |
| `--codex` | The hook is run by Codex: the notification text names Codex instead of Claude | `false` |
| `--antigravity` | The hook is run by Antigravity: parses its camelCase hook JSON, reads `transcriptPath`, and writes a JSON response to stdout (also accepted by `grrr hook dismiss`) | `false` |
| `--sound` | Sound: `default`, `none`, or system sound name | `default` |
| `--appId` | Use a custom app (create with `grrr apps add`) | _(none)_ |
| `--reactivate` / `--no-reactivate` | Reactivate terminal on click | `--reactivate` |
| `--replace` | Replace any existing hook notification instead of stacking | `false` |
| `--gate` | Command run first with the hook JSON on stdin; exit 0 proceeds, 1 skips quietly, other codes proceed with a warning. Also accepted by `grrr hook dismiss` | _(none)_ |

### Reactivation

With `--reactivate`, clicking a notification returns you to where it was sent from. `grrr hook notify` and the shell hooks generated by `grrr init` turn it on by default.

How precisely growlrrr can return depends on the application the notification was sent from. Each supported application has its own page describing what a click does there, what it needs, and its limits:

- [iTerm2](docs/applications/iterm2.md)
- [Terminal.app](docs/applications/terminal-app.md)
- [Ghostty](docs/applications/ghostty.md)
- [Warp, Alacritty, and kitty](docs/applications/named-terminals.md)
- [T3 Code](docs/applications/t3-code.md)

From any other application, the click brings forward the app the command was running in: the nearest app among the command's parent processes, such as an editor whose integrated terminal ran it.

To add support for another application, see [Adding Support for an Application](#adding-support-for-an-application).

### Activate notifications via keyboard shortcut

`grrr activate` replays the action of the oldest delivered notification and clears it from Notification Center. For Claude Code notifications, this reactivates the terminal that needs attention. Run it repeatedly to work through queued notifications in FIFO order.

```bash
# Activate the oldest delivered notification
grrr activate
```

Bind to a keyboard shortcut for mouse-free workflow:

**Hammerspoon** (`~/.hammerspoon/init.lua`):
```lua
hs.hotkey.bind({"cmd", "shift"}, "n", function()
  hs.execute("/usr/local/bin/grrr activate")
end)
```

**skhd** (`~/.skhdrc`):
```
cmd + shift - n : /usr/local/bin/grrr activate
```

**BetterTouchTool**:
1. Open BetterTouchTool and select **Keyboard Shortcuts** in the trigger type dropdown
2. Click **+ Add New Shortcut** and record your shortcut (e.g. <kbd>⌘</kbd><kbd>⇧</kbd><kbd>N</kbd>)
3. Set the action to **Execute Shell Script / Task**
4. Set the launch path to `/usr/local/bin/grrr` and add `activate` as the parameter

**Karabiner-Elements** (complex modification — shell_command):
```json
{ "shell_command": "/usr/local/bin/grrr activate" }
```

> **Tip:** Set growlrrr notifications to **Persistent** in System Settings > Notifications so they queue up instead of auto-dismissing, then use the keyboard shortcut to work through them.

## Options

### Send Options

| Option | Description |
|--------|-------------|
| `--title`, `-t` | Notification title |
| `--subtitle`, `-s` | Notification subtitle |
| `--sound` | Sound: `default`, `none`, or system sound name |
| `--image` | Path to image attachment (shows on right side) |
| `--appId` | Use a custom app (create with `grrr apps add`) |
| `--open` | URL to open when notification is clicked |
| `--execute` | Shell command to run when notification is clicked |
| `--identifier` | Custom identifier for updates/removal |
| `--threadId` | Group notifications by thread |
| `--category` | Category identifier for actionable notifications |
| `--wait` | Wait for user interaction before exiting |
| `--printId` | Output notification identifier to stdout |
| `--reactivate` | Return to where the notification was sent from when it is clicked. See [Reactivation](#reactivation). |

### Apps Subcommands

| Command | Description |
|---------|-------------|
| `grrr apps add --appId NAME --appIcon PATH` | Create or update a custom app |
| `grrr apps add --bundleID BUNDLE_ID` | Create a custom app from an installed macOS app |
| `grrr apps list [--json]` | List custom apps |
| `grrr apps remove NAME [--force]` | Remove a custom app |
| `grrr apps update` | Update all custom apps after upgrading growlrrr |

## Shell Completion

Completion scripts are included in the app bundle at `/Applications/growlrrr.app/Contents/Resources/completions/`.

**Zsh** (add to `~/.zshrc`):
```bash
fpath=(/Applications/growlrrr.app/Contents/Resources/completions $fpath)
autoload -Uz compinit && compinit
```

**Bash** (add to `~/.bashrc`):
```bash
source /Applications/growlrrr.app/Contents/Resources/completions/growlrrr.bash
```

**Fish**:
```bash
ln -s /Applications/growlrrr.app/Contents/Resources/completions/growlrrr.fish ~/.config/fish/completions/
```

## Requirements

- macOS 13.0 (Ventura) or later

## Permissions

growlrrr requires certain macOS permissions depending on which features you use. Each is prompted automatically on first use.

### Notifications

**Required for:** All notification functionality (core feature)

The first time growlrrr sends a notification, macOS will prompt you to allow notifications. You can also request permission explicitly with `grrr authorize`.

**Manage in:** System Settings > Notifications > growlrrr (and any custom apps created with `grrr apps add`)

Each custom app appears as a separate entry, so you can configure notification style (banners vs alerts), sounds, and grouping independently.

### Automation (Apple Events)

**Required for:** `--reactivate` in applications that growlrrr controls through AppleScript. Each application's page under [Reactivation](#reactivation) says whether it needs this.

When a notification with `--reactivate` is clicked, growlrrr may use AppleScript to focus the specific window or tab. macOS requires explicit permission for one app to send Apple Events to another. You'll see a prompt like:

> "growlrrr.app" wants access to control "<Application>.app". Allowing control will provide access to documents and data in "<Application>.app", and to perform actions within that app.

This is a one-time prompt per application per growlrrr app identity. If you use custom apps (`--appId`), each one will prompt separately since they are distinct app bundles. Click **OK** to allow.

**Manage in:** System Settings > Privacy & Security > Automation > growlrrr

Without this permission, `--reactivate` can only bring the application to the foreground (activating whichever window was most recently focused). With it, growlrrr can target the exact window and tab that triggered the notification. If you deny the prompt, you can grant it later in the settings above.

## How It Works

growlrrr is distributed as an app bundle (`.app`) which is required for macOS's `UserNotifications` framework. When installed, a symlink is created at `/usr/local/bin/growlrrr` (and `/usr/local/bin/grrr`) pointing to the executable inside the bundle.

Each custom app created with `grrr apps add` has its own bundle identifier, which means it appears as a separate app in System Settings > Notifications. Users can configure notification preferences (banners, sounds, badges) independently for each custom app.

## Adding Support for an Application

growlrrr knows each application through an adapter: one class per application that notifications are sent from, which says how a click returns to it. Adapters live in `Sources/GrowlrrrCore/Adapters/`. To support another application, add one file there with a `final class` that conforms to `ApplicationAdapter`:

```swift
public final class MyTerminalAdapter: ApplicationAdapter {
    public init() {}

    // Is the notification being sent from my terminal?
    public func applies(in context: AdapterContext) -> Bool {
        context.environment["TERM_PROGRAM"] == "MyTerminal"
    }

    // The shell command a click should run, built while the notification is sent.
    public func clickCommand(in context: AdapterContext) -> String? {
        "osascript -e 'tell application \"MyTerminal\" to activate'"
    }
}
```

growlrrr finds every class that conforms to `ApplicationAdapter` when it starts, which is why an adapter is a class and not a struct.

`AdapterContext` supplies what adapters commonly need:

| Member | What it gives you |
|--------|-------------------|
| `environment` | Environment variables of the process sending the notification |
| `tty` | The terminal device on standard input, if any |
| `frontmostApp` | The app that was frontmost when growlrrr started |
| `run(_:_:timeout:)` | Runs a command and returns its output; pass a timeout for anything that could hang |
| `appleScript(_:)` | Runs an AppleScript and returns its trimmed output |
| `store(for:)` | A small per-adapter store that persists between runs, under `~/.growlrrr/adapters/` |
| `shellQuoted(_:)` | Quotes a value for the click command, which runs through `sh -c` |

The optional parts of the protocol:

- **`conversationName(in:)`** returns what the application calls the conversation a hook notification is about, such as a thread's title. `grrr hook notify` shows it as the subtitle in place of the line that says the agent is waiting. The default leaves the notification as it is.
- **`shouldNotify(in:)`** returns false for a hook that should not notify at all, such as one run by an internal job of the application. The default is true.
- **`promptSubmitted(in:)`** is called when a prompt is submitted (`grrr hook dismiss`). Implement it if the adapter has to remember something from that moment, such as which app the prompt was typed into.
- **`static let layer`** says how deeply the adapter's application is nested, and only matters when several adapters apply at once. The default, `.terminal`, is right for a terminal. An app that runs agents and can itself be started from a terminal declares `.agentApp`, so it wins over the terminal whose variables it inherited. Two adapters in the same layer should never apply to the same notification; if they do, growlrrr picks one by name and prints a warning.

When no adapter applies, growlrrr activates the nearest app among the sender's parent processes.

Add tests next to the others in `Sources/GrowlrrrTests/`: an `AdapterContext` can be built from explicit parts, with a fake command runner, so an adapter's commands can be checked without the application being installed (see `TerminalAdapterTests`).

Document the application in its own page, `docs/applications/<application>.md`, following the existing pages, and link the page from the list under [Reactivation](#reactivation). Details about one application belong in its page, not in this README.

### Doing it with an AI coding agent

Replace `<APPLICATION>` and give this prompt to an agent working in a clone of this repository, on a Mac with the application installed:

```text
Add support to growlrrr for returning to <APPLICATION> when a notification is clicked.

Read AGENTS.md and the "Adding Support for an Application" section of README.md, then
the existing adapters in Sources/GrowlrrrCore/Adapters/ and their tests in
Sources/GrowlrrrTests/.

1. Investigate before writing code, on this machine, with <APPLICATION> running:
   - What identifies a process running inside it? Compare the environment variables of
     a shell inside it with one outside it, and check whether it is a parent process.
   - What does it offer for returning to one specific window, tab, pane, or session?
     Look for a URL scheme (CFBundleURLTypes in its Info.plist), an AppleScript
     dictionary (sdef), and a command-line tool.
   - Can whatever identifies that window be captured while the notification is being
     sent, and is it still right if I switch windows before the notification fires?
   Tell me what you found and which approach you propose, and wait for my answer.
   growlrrr already brings forward any app that has no adapter of its own, so if
   <APPLICATION> offers nothing more specific than that, say so instead of writing
   an adapter.

2. Write the tests first, in a new file in Sources/GrowlrrrTests/. Build an
   AdapterContext with the environment you found and a fake command runner, and
   assert on the exact click command. Cover the case where the window cannot be
   identified. Run them and confirm they fail because the adapter does not exist yet.

3. Add the adapter: one final class conforming to ApplicationAdapter, in its own file
   in Sources/GrowlrrrCore/Adapters/. Change no other source file.
   - applies(in:) must be a cheap check that is true only inside <APPLICATION>.
   - clickCommand(in:) returns the shell command the click runs. Pass every
     interpolated value through AdapterContext.shellQuoted, or validate it
     against a fixed set of characters.
   - Give context.run a timeout for any command that could hang.
   - Leave the layer at its default unless <APPLICATION> runs agents in its own
     windows and can itself be started from a terminal; then declare .agentApp.

4. Check it for real. Run `make bundle`, then from inside <APPLICATION> run
   `.build/debug/growlrrr.app/Contents/MacOS/growlrrr send --reactivate "test"` and
   show me the stored click command from
   `.build/debug/growlrrr.app/Contents/MacOS/growlrrr list --json --details`.
   Ask me to switch to another window and click the notification, and to tell you
   where it took me.

5. Document it: add docs/applications/<application>.md following the existing pages
   (what a click does, how it works, limits, permissions, implementation), and link
   it from the list under "Reactivation" in README.md. Put nothing else about
   <APPLICATION> in README.md.

6. Run `make test` and show me the result.
```

## License

MIT

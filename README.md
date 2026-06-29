# Screenshot to Codex

Native macOS menu-bar app for sending screenshots and prompts to Codex or Claude Code chats.

## Install

```bash
cd /Users/chrisdimarco/jarvis/projects/screenshot-to-codex
scripts/package-app.sh --install
open "/Applications/Screenshot to Codex.app"
```

The installed app lives at:

```text
/Applications/Screenshot to Codex.app
```

## Run From Project

```bash
open "/Users/chrisdimarco/jarvis/projects/screenshot-to-codex/build/Screenshot to Codex.app"
```

The app watches the macOS screenshot folder, usually `~/Desktop`. The first launch asks for Desktop access so it can see new screenshots from the normal screenshot hotkeys.

## Permissions

macOS will ask for permissions the first time each feature needs them:

- Desktop folder access: approve this so the app can see screenshots saved by the normal screenshot hotkeys.
- Accessibility: approve this so the app can focus Codex or Claude, paste the screenshot and prompt, and press Return for you. If macOS keeps acting like it is not approved, remove old "Screenshot to Codex" entries from Accessibility, add `/Applications/Screenshot to Codex.app`, then quit and reopen the app.
- Screen Recording / Screen & System Audio Recording: the current capture path uses Apple's `screencapture` tool and does not proactively request this permission. If macOS asks anyway, approve it once and quit/reopen the app.
- Microphone and Speech Recognition: required only if you use dictation.

## Shift+Command+4 Codex Mode

Open the menu-bar item, then turn on:

```text
Use Shift+Command+4 for Codex Mode
```

When enabled, Apple still handles the native `Shift+Command+4` selection, but Screenshot to Codex turns off Apple's floating thumbnail and opens the Codex overlay as soon as the screenshot file lands.

When Codex Mode is turned off or the app quits, Apple's floating thumbnail is restored.

## Sending

The popup has two menus:

- The first menu chooses `Codex` or `Claude Code`.
- The second menu chooses the destination chat.

`Current visible chat` keeps the original behavior: the app activates the selected app, pastes the screenshot image and prompt, then presses Return.

Recent Codex chats are loaded from Codex's local thread index and sent with `codex exec resume`, including the screenshot image. Recent Claude Code chats are loaded from Claude Code's local session files and sent with `claude --resume`; the prompt includes the screenshot file path because Claude Code's CLI does not currently expose a local screenshot attachment flag.

## Award Mode Features

- Capture + Dictate: menu-bar command that opens screenshot selection, then starts speech-to-text in the popup.
- Smart Chat Picker: if Codex or Claude Code is frontmost when the overlay opens, that app is selected automatically.
- Bug Report Mode: preset that packages the screenshot with active app, window title, branch, and attachment paths.
- Before / After Compare: click `Before`, take another screenshot, then send both with the Compare preset.
- Redaction Brush: click `Redact`, drag over private areas in the preview, and the app sends a redacted copy.
- Prompt Presets: chips for Fix UI, Find Bug, Ticket, Refactor, Test, Design Critic, Bug Report, Compare, and Command Center.
- Mini Screen Recording: menu-bar command records a 5 second selected-region clip and sends the file path or file.
- Response HUD: the popup keeps a compact local send timeline under the prompt.
- Project Command Center: context strip plus preset for turning the screenshot into a project status/action prompt.
- Design Critic Mode: preset for hierarchy, spacing, accessibility, visual polish, and next changes.

## Build

```bash
cd /Users/chrisdimarco/jarvis/projects/screenshot-to-codex
swift test
scripts/package-app.sh
```

## V1 Scope

- Watches normal macOS screenshot hotkey output.
- Menu-bar command for selection capture.
- Menu-bar command for capture plus dictation.
- Menu-bar command for 5 second selected-region screen recording.
- Optional `Shift+Command+4` Codex Mode toggle.
- Floating overlay with screenshot preview, app picker, chat picker, prompt presets, before/after compare, redaction brush, context strip, prompt input, dictation button, response HUD, and send.
- Sends to the visible chat by paste/Return, or to selected recent sessions through Codex/Claude Code CLIs.
- Custom generated app icon.

# Screenshot to Codex PRD

Date: 2026-06-29

## Capability

Build a native macOS app that lets Chris capture or reuse a screenshot, choose a recent Codex thread, add typed or dictated context, and send the screenshot plus prompt to that Codex thread.

## Shippable V1

- Menu-bar SwiftUI app.
- Global hotkey owned by the app, likely `Shift+Command+5` alternative or configurable, because replacing Apple's exact screenshot UI is brittle.
- Screenshot capture via macOS `screencapture` or ScreenCaptureKit.
- Floating overlay after capture with:
  - screenshot preview
  - recent Codex thread dropdown
  - rounded prompt input
  - microphone dictation button using Apple's Speech framework
  - send/cancel buttons
- Recent-thread list read from Codex local state, starting with `~/.codex/state_5.sqlite` `threads`.
- Message send through a local bridge that calls supported Codex tooling where possible:
  - preferred: Codex app/thread bridge API
  - fallback: `codex resume <thread-id> --image <path> "<prompt>"`
- Status feedback: sending, sent, failed.

## Constraints

- Do not write directly into Codex databases to send messages.
- Do not depend on screen scraping Codex UI for the core path.
- Do not modify Apple's built-in screenshot app.
- Request macOS permissions explicitly: screen recording, accessibility only if needed, microphone, speech recognition.
- Keep screenshot files temporary unless the user chooses to save them.

## Non-Goals

- No full Codex clone.
- No cloud backend.
- No team sharing, screenshot library, annotations, OCR, or project management in V1.
- No custom voice model. Use native macOS dictation/speech first.

## Open Questions

- Should V1 use a new custom hotkey, or watch the Desktop for screenshots created by Apple's existing hotkeys?
- Should sending target existing Codex desktop threads only, CLI sessions only, or both if available?
- Should screenshots be deleted after successful send?

## Build Plan

1. Probe Codex bridge from a small command-line script: list threads, send prompt plus image to one safe test thread.
2. Build a minimal SwiftUI menu-bar app with capture, overlay, dropdown, input, and send action.
3. Add Speech dictation.
4. Package as a signed local `.app` for Chris's Mac.
5. Verify with a real screenshot and one test Codex thread.

## Sign-Off Gate

Build starts only after Chris confirms the V1 behavior above.

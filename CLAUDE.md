# Notes for Claude

Read `docs/spec.md` before building anything. Section 7 is the design, section 16 is how to work without a Mac.

## Git workflow

- Never commit or push to the default branch (`main`) directly. It changes only through merged pull requests.
- Work on `develop`: commit directly there and push it. When it's ready, open a PR to `main` with `gh pr create`. Don't merge it unless asked.
- Do git and GitHub work from the terminal (`git`, `gh`) so it's attributed to the repo owner.
- Don't push `claude/...`, `worktree-...`, `backup/...` or other throwaway branches.
- No "Co-Authored-By: Claude", "Generated with Claude Code", or links to Claude sessions/threads in commits, PRs, issues or comments.

## Building

- There is no Mac and no Xcode here. UI code is compiled only by CI, so check the App workflow (`gh run watch`) before calling anything done.
- Logic goes in `Sources/HintsCore` with tests, and must build on Linux: no SwiftUI, SwiftData or MusicKit imports there.
- Look at the `screenshots` artifact after every UI change.
- Run the TestFlight workflow only when asked.

## Hum

Hum, the mascot, is a woman: always "she" and "her", and feminine forms in translations. Don't redraw her or add gender markers. `HumView.swift` is finished.

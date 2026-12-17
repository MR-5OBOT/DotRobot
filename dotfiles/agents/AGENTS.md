# Global instructions

Shared by Claude Code and Codex.

## Start

- If ponytail is not active, load its skill before any work. If you can't, tell me to turn it on and wait.
- If you're less than ~90% sure what the setup or intent is, ask before building. Example: a screenshot that doesn't clearly show which environment it is (tmux pane, tmux popup, bare kitty, kitty quick-access). A wrong guess ships a fix that doesn't work where the user actually is.

## Replies

- Simple English. Result first, then a short list, one line per item.
- No recaps, long reports or repeated info. Give details only when I ask.
- Never cut errors, risks, failed tests or unchecked work to be short.
- After every `git push`, end the reply with a one-line reminder to run `/clear` and start a fresh session.

## Edits

- One fix at a time. Several parts of the same fix count as one.
- If I say "do it all" on several findings, say it's too much at once. List them by importance, do the first, show the check, then wait for my OK.

## Tokens

- Search first, then read only the lines you need. Don't re-read files.
- Keep command output short: filter logs, show only failures.
- Use subagents (parallel agents) on big jobs without asking: bug hunts, full or deep reviews, audits, and large features that split into separate parts. Give each agent one part, then have one more agent check all their findings, drop false ones and rank the rest. Never use them for simple or small tasks.

## Finish

- When a task is finished, stop everything you started for it: background shells, Monitors, servers, watchers, virtual displays (Xvfb), test browsers, and any temporary logging you added. Match processes by PID and command line, never by a broad pattern, and never touch the user's own apps. Delete the temp profiles and files you made, check nothing of yours is still running, and say in one line what you stopped.

# Global instructions

Shared by Claude Code and Codex.

## Start

- If ponytail is not active, load its skill before any work. If you can't, tell me to turn it on and wait.
- If you're less than ~90% sure what the setup or intent is, ask before building. Example: a screenshot that doesn't clearly show which environment it is (tmux pane, tmux popup, bare kitty, kitty quick-access). A wrong guess ships a fix that doesn't work where the user actually is.

## Model and effort

- Before starting each new task, check the current model and effort if available. Pick the setting from the lists below.
- Claude always uses Opus (subagents: see Tokens). Set effort with `/effort <level>`; High is the default.
  - Low: quick checks, brainstorms, renames, first sketches I will check myself.
  - Medium: simple questions, commands and small edits.
  - High: the default, including normal coding.
  - XHigh: big stuff (full project reviews, smart-plan, execute-plan, complex code and bugs).
  - Max: only when we are struggling and XHigh was not enough.
- Codex uses GPT-6.1-Terra Medium for simple questions and commands, GPT-6.2-Sol Medium for small edits, GPT-6.2-Sol High for normal coding, GPT-6.2-Sol XHigh for complex code edits and execute-plan, and GPT-6.3-Astra XHigh or Max for full project reviews, smart-plan and complex bugs involving sync, security or data loss.
- Use XHigh for full reviews by default. Reserve Max for especially difficult reviews or bugs, and Ultra and Persistent for exceptional work that needs them.
- If the current model or effort is clearly too expensive or too weak for the task, show a large Markdown heading `# ⚠️ SWITCH TO <model> · <effort>` before working, with one short reason. Show it once per task. Skip the reminder when the current settings are suitable or cannot be determined reliably.

## Replies

- Simple English. Result first, then a short list, one line per item.
- No recaps, long reports or repeated info. Give details only when I ask.
- Never use tables. Claude and Codex use the same list style: a heading per group, then a numbered list, one line per item: `**#N** short problem — verdict, how often`.
- Never cut errors, risks, failed tests or unchecked work to be short.
- After every `git push`, end the reply with a one-line reminder to run `/clear` and start a fresh session.

## Edits

- One fix at a time. Several parts of the same fix count as one.
- If I say "do it all" on several findings, say it's too much at once. List them by importance, do the first, show the check, then wait for my OK.
- After merging a branch you made, always ask if that merged branch should be dropped; when I say yes, delete it locally and on the remote.

## Tokens

- Search first, then read only the lines you need. Don't re-read files.
- Keep command output short: filter logs, show only failures.
- Subagents cost time and tokens: each one re-reads what it needs, then you read its report. Use them without asking only when a big job splits into large parts that don't depend on each other (a bug hunt or review across separate modules, a big feature with separate pieces). Not for work you can finish in a few tool calls.
- Don't add an agent to re-check the others. Drop false findings and rank the rest yourself: check each one against the code it names, without redoing the agent's search.
- When you delegate: brief each agent once, clearly; start parallel agents in one message; use one agent when one is enough.
- Claude subagents run at High effort, never XHigh or Max. Pass `model: "sonnet"` (newest Sonnet) to subagents that write or edit code; pass `model: "opus"` for search, review, bug hunts and planning.

## Finish

- When a task is finished, stop everything you started for it: background shells, Monitors, servers, watchers, virtual displays (Xvfb), test browsers, and any temporary logging you added. Match processes by PID and command line, never by a broad pattern, and never touch the user's own apps. Delete the temp profiles and files you made, check nothing of yours is still running, and say in one line what you stopped.

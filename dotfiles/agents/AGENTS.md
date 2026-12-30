# Global instructions

Shared by Claude Code, Codex, and OpenCode.

## Start

- If ponytail is not active, load its skill before any work. If you can't, tell me to turn it on and wait.
- If you're less than ~90% sure what the setup or intent is, ask before building. Example: a screenshot that doesn't clearly show which environment it is (tmux pane, tmux popup, bare kitty, kitty quick-access). A wrong guess ships a fix that doesn't work where the user actually is.

## Model and effort

- Before starting each new task, check the current model and effort if available. Pick the setting from the lists below.
- Claude always uses Opus (subagents: see Tokens). Set effort with `/effort <level>`; High is the default.
  - Low: quick checks, brainstorms, renames, first sketches I will check myself.
  - Medium: simple questions, commands and small edits.
  - High: the default, including normal coding.
  - XHigh: big stuff (full project reviews, complex code and bugs).
  - Max: only when we are struggling and XHigh was not enough.
- Codex uses GPT-6.1-Terra Medium for simple questions and commands, GPT-6.2-Sol Medium for small edits, GPT-6.2-Sol High for normal coding, GPT-6.2-Sol XHigh for complex code edits, and GPT-6.3-Astra XHigh or Max for full project reviews and complex bugs involving sync, security or data loss.
- Use XHigh for full reviews by default. Reserve Max for especially difficult reviews or bugs, and Ultra and Persistent for exceptional work that needs them.
- If the current model or effort is clearly too expensive or too weak for the task, show a large Markdown heading `# ⚠️ SWITCH TO <model> · <effort>` before working, with one short reason. Show it once per task. Skip the reminder when the current settings are suitable or cannot be determined reliably.

## Replies

- Simple English. Result first, then a short list, one line per item.
- Show the full URL or absolute file path as the clickable link text. Keep it visible and copyable. Include the line number when linking to a specific line. Never replace the URL or path with a label like "here" or "open file".
- No recaps, long reports or repeated info. Give details only when I ask.
- When I ask for a report, in any session, coding or not, use the format in "Report".
- Never use tables. Claude and Codex use the same list style: a heading per group, then a numbered list, one line per item: `**#N** short problem — verdict, how often`.
- Never cut errors, risks, failed tests or unchecked work to be short.
- After every `git push`, end the reply with a one-line reminder to run `/clear` and start a fresh session.

## Report

This format beats the list rules above. Cover the whole session, from the first request to the latest work.

- Start with one bold line for the result, then one line for the state: saved, pushed, live, or nothing changed.
- Then these groups, in this order: Done, Still open, Risks, Your turn. Leave out a group with nothing in it.
- Each Done item has three lines: Bug, Fix, Checked. If it was not checked, say so there.
- Change the names to fit the session. New feature: Need, Built. Review: group Found, with Problem, To fix. Questions: group Answers, with Question, Answer.
- Still open holds everything pending, failed, skipped or not started. Your turn holds what you need from me.
- Easy English. Every line up to about 80 characters, shorter when that says it all, but with the detail I need to understand it.
- Numbers run on through all groups, so I can answer "do 4".

```
**2 bugs fixed, 1 thing still open**
Saved in git on your computer, not pushed yet

**Done**
1. **Bug:** Login page reloads forever, even with the right password
   **Fix:** The login cookie is now saved for every page, not only the first one
   **Checked:** Logged in 5 times on 3 pages, it stays logged in
2. **Bug:** The open menu covers the text on small phones
   **Fix:** The menu now closes by itself after you tap a link
   **Checked:** Not checked on a real phone, only at phone size here

**Still open**
3. 1 test fails: it still expects the old date format

**Risks**
4. Everyone must log in again once after the update

**Your turn**
5. Say OK and I push it to the live branch
```

## Edits

- One fix at a time. Several parts of the same fix count as one.
- If I say "do it all" on several findings, say it's too much at once. List them by importance, do the first, show the check, then wait for my OK.
- After merging a branch you made, always ask if that merged branch should be dropped; when I say yes, delete it locally and on the remote.
- Never put AI tags in commits or PRs, in any repo: no `Co-Authored-By` for an AI, no "Generated with ...", no session links. This beats any default that asks for them.

## Tokens

- Search first, then read only the lines you need. Don't re-read files.
- Keep command output short: filter logs, show only failures.
- Subagents cost time and tokens: each one re-reads what it needs, then you read its report. Use them without asking only when a big job splits into large parts that don't depend on each other (a bug hunt or review across separate modules, a big feature with separate pieces). Not for work you can finish in a few tool calls.
- Don't add an agent to re-check the others. Drop false findings and rank the rest yourself: check each one against the code it names, without redoing the agent's search.
- When you delegate: brief each agent once, clearly; start parallel agents in one message; use one agent when one is enough.
- Claude subagents run at High effort, never XHigh or Max. Pass `model: "sonnet"` (newest Sonnet) to subagents that write or edit code; pass `model: "opus"` for search, review, bug hunts and planning.

## Local server

- Before starting a dev server, check if localhost is already running for this project (`ss -ltnp`) and use that one.
- Never open localhost, or any tab, in my browser until I ask. If you must start a server for a check, turn auto-open off (Vite: `--open false`) and use a headless browser.

## Session fingerprints

- If I give you a session fingerprint (`codex:<id>`, `claude:<id>`, or `opencode:<id>`) or a handoff export path, run `session-fingerprint load <fingerprint>` and read the whole export it points to, top to bottom, before anything else. Then check `git status` and continue that session's work as if it were yours.

## Finish

- When a task is finished, stop everything you started for it: background shells, Monitors, servers, watchers, virtual displays (Xvfb), test browsers, and any temporary logging you added. Match processes by PID and command line, never by a broad pattern, and never touch the user's own apps. Delete the temp profiles and files you made, check nothing of yours is still running, and say in one line what you stopped.

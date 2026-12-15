---
name: smart-plan
description: Investigate a task in depth without changing anything, then write a complete handoff plan to a /tmp txt file that another agent runs with execute-plan. Use only when the user asks for smart-plan by name.
disable-model-invocation: true
---

# Smart plan

The text after the command is the task. If there is none, use the task under discussion; if that is unclear, ask.

You are the expensive model: do the reading and the deciding, so the executor does neither. The executor is a different agent in a new session. It sees the repo and your file, and nothing from this chat.

## Rules

- Change nothing except the plan file: no edits, installs, commits, or commands with side effects.
- Read the real code, its callers, tests and config. Run read-only checks when they settle a question.
- Settle every decision you can. Ask the user only what the code cannot answer and would change the plan, and ask before writing the file.
- Mark anything you did not verify as `UNVERIFIED`, with how to check it.
- Never copy secrets (keys, tokens, `.env` values) into the file. Name where they live.

## The file

Create it with `mktemp /tmp/smart-plan-<short-task-name>-XXXXXX.txt` and write these sections. Drop one only if it truly has nothing to say.

1. **Goal**: what the user asked, in their words, what done looks like, and what is out of scope.
2. **Setup**: absolute repo path, branch, `git rev-parse HEAD`, uncommitted files, and the project's rules and commands that matter here.
3. **Findings**: how the relevant code works now and the root cause if it is a bug, each with `path:line` and the proof.
4. **Decisions**: each choice and why, plus what you rejected, so the executor does not reopen it.
5. **Steps**: numbered, in order. Each gives the exact file and function, the exact change (include the code when wording matters), and how to check that step.
6. **Verify**: exact commands and the expected result, plus any check the user must do by hand.
7. **Risks**: what could break, edge cases, how to undo, and every `UNVERIFIED` item.

Be complete on facts and short on prose. Reread it as someone who never saw this chat, and fix every "it", "as discussed" or missing path.

## Reply

Give a summary of a few lines, any open question, then this last line with the real path:

`/execute-plan /tmp/smart-plan-....txt`

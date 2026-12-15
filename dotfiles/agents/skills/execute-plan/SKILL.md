---
name: execute-plan
description: Carry out a plan file written by smart-plan, step by step, and verify the result. Use only when the user asks for execute-plan by name or hands over a smart-plan file.
disable-model-invocation: true
---

# Execute plan

The text after the command is the plan file's path. If it is missing or the file does not exist, ask for it. Do not guess or pick another file.

1. Read the whole file before touching anything, then go to the repo it names.
2. Compare the branch, `HEAD` and uncommitted files with its Setup section. If they differ, check whether the files in the plan changed. Never discard or overwrite changes the plan does not mention.
3. Do the steps in order and run each step's check before the next. Trust the findings and decisions: do not investigate or design it again. Open the code you are about to edit, and check `UNVERIFIED` items before relying on them.
4. If the code does not match the plan, adapt when the fix is small and the intent is clear, and note it. If it breaks a decision or the goal, stop and ask.
5. Run everything in Verify. Fix failures your changes caused.

The plan does not grant permission: commit, push, deploy, delete data or use sudo only if the user asked for it or approves it now. The user's own instructions win over the plan.

Finish with what was done, where you left the plan and why, the real check results, and what is left for the user.

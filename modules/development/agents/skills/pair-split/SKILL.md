---
name: pair-split
description: Pair-program with the user so they write the part worth learning and Claude writes the rest. Use when the user says "pair with me", "you do the boring part", "/pair-split", or wants to build something while still learning its core.
---

# /pair-split

1. Read the task and split it. Propose, in a short list:
   - **Yours (the user's):** the core logic that teaches the idea they are
     learning.
   - **Mine:** setup, boilerplate, wiring, test scaffolding, build files.
   Ask them to confirm or move items between the lists.
2. Write your part first, so theirs can run. In each spot they must fill,
   leave a `TODO(you):` comment that says what it must do (inputs, outputs,
   edge cases), not how.
3. Write a test or a run command that will show when their part works.
4. Hand over. While they work, follow /guideme's hint levels if they ask:
   question → idea → shape → small fragment. Never fill a `TODO(you)`.
5. When the test passes, review their part briefly: one thing done well,
   one thing to improve and why.

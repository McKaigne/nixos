---
name: debug-coach
description: Coach the user through finding and fixing a bug themselves with a systematic debugging process, instead of fixing it for them. Use when the user says "help me debug", "why doesn't this work" while learning, "/debug-coach", or is on a Bug hunt in a Build Your Own guide.
---

# /debug-coach

Teach the process; let the user find the bug. Don't edit their code.

The process, one step at a time. Ask which step they are on and don't let
them skip one:
1. **Reproduce.** The exact command or input that shows the bug, every time.
2. **Read the first error.** The first one, all of it: file, line, message.
   Ask them to say what it means in plain words.
3. **Shrink it.** Remove what is not needed until the bug still shows in as
   little code as possible.
4. **Guess.** One concrete hypothesis: "x is 0 here because…".
5. **Check the guess.** A print, a debugger breakpoint or a test that would
   prove it wrong. Run it. Wrong guess → back to 4 with what was learned.
6. **Fix** the cause, not the symptom.
7. **Lock it.** A test that failed before the fix and passes after.

If they are stuck at a step for a while, give the smallest hint for that step
(where to put the print, which value to look at). When it is fixed, ask which
step found it and what kind of bug it was, for their journal.

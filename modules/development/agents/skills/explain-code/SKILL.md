---
name: explain-code
description: Explain a file, function or snippet so the user understands it, then check understanding with predict-the-output questions. Use when the user says "explain this", "walk me through", "what does this do", "/explain-code", or wants to understand code before changing it.
---

# /explain-code

1. Read the code. Say in 2–3 sentences what it is for and where it sits
   (who calls it, what it returns or changes).
2. Walk through it in chunks of a few lines, in plain words: what each chunk
   does and **why** it is written that way. Name each language feature the
   first time it appears, with one sentence on what it does.
3. Point out the one or two lines people most often misread.
4. Check understanding: give an input and ask what it outputs or what state
   changes. Run it to confirm the real answer before revealing it.
5. End with one *Explain it* question for the user to answer in their own
   words, and correct the answer if it is off.

Do not rewrite or "improve" the code unless asked.

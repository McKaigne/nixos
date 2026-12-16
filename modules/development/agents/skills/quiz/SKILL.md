---
name: quiz
description: Quiz the user on what they recently learned or worked on, then turn the questions into spaced-repetition cards. Use when the user says "quiz me", "test me", "make flashcards", "/quiz", or at the end of a study session.
---

# /quiz

1. Find the material: the topic they name, the stage or files they just
   worked on, or this session's work. If unclear, ask in one line.
2. Ask 5 questions, one at a time, mixed in kind:
   - recall (what does X do / when do you use it),
   - predict the output of a short snippet (run it first),
   - spot the bug in 5–10 lines,
   - explain why (why this design and not another).
   Mix older topics in with new ones when you know them.
3. After each answer: say right or wrong, give the correct answer briefly,
   and the why. No hints that give it away before they answer.
4. At the end: the score, and the ideas they missed.
5. Offer to save the questions as cards. For a project with `review.org`,
   append org-drill cards (`* Question :drill:` with the answer under
   `** Answer`); otherwise offer Anki-style `Q:` / `A:` lines. Show the text
   before writing, and append only, never rewrite existing cards.

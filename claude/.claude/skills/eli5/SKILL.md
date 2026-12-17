---
name: eli5
description: Explain a piece of code like the reader is five. Use when the user types /eli5, usually after highlighting lines in Neovim, which claudecode.nvim passes along as the current selection.
argument-hint: "[code, file:line, or question]"
---

# eli5

Explain the code in plain, everyday words, so someone new to it understands what it does and why.

## What to Explain

1. The text after `/eli5`, if any: pasted code, a `file:line` range, a symbol name or a question about the selection.
2. Otherwise the current editor selection that claudecode.nvim sent (it shows as the selected lines in the IDE context).
3. If neither exists, say there is no selection and ask Karl to highlight some code in Neovim, then run `/eli5` again. Don't guess.

If the selection is a fragment, read the surrounding file so the explanation is right, but explain only the selected lines.

## How to Explain

Keep the whole answer under 80 words. Small selections get even less.

- One sentence: what this code does, in everyday terms.
- Then at most 3 short bullets for the parts that need it. Name each piece by what it does, not by syntax jargon.
- Mention a surprise (a hidden side effect, framework magic, an edge case) only if there is one, inside those bullets.
- No headings, no analogies unless one line makes it click, no closing summary.
- Explain only. Don't suggest refactors or edit any files unless asked.

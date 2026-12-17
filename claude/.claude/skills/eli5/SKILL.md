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

- Start with one sentence: what this code does, in everyday terms.
- Use a short real-world analogy when it genuinely helps. Skip it when it would be forced.
- Walk through the code in order, in small steps. Name each piece by what it does, not by syntax jargon. When a technical term matters, say it once and explain it in the same breath.
- Point out anything surprising: a hidden side effect, a framework doing work behind the scenes (Laravel magic, Vue reactivity, Lua metatables), an edge case.
- End with one line on why someone would write it this way.
- Keep it short. A few short paragraphs or a handful of bullets, not an essay. Quote only the bits of code you are talking about.
- Explain only. Don't suggest refactors or edit any files unless asked.

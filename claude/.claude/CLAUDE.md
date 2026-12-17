# Stacked Pull Requests

Default to a stack whenever work splits into parts that review better separately
but should ship together. Do **not** fold separate concerns into one PR just to
get a single merge button — that is what the stack is for.

## Shape

The bottom PR targets the trunk. **Every PR above it targets the branch of the
PR below it.**

```
main
 └── #580  feat/thing        ← base: main
      └── #581  docs/thing   ← base: feat/thing
           └── #582  test/thing  ← base: docs/thing
```

**Use the `gh stack` extension (`github/gh-stack`) — it is already installed.** It
is the only path that registers the stack on GitHub in one go:

```bash
gh stack init feat/thing docs/thing   # bottom to top; adopts existing branches
gh stack add test/thing               # add a layer on top later
gh stack submit                       # push, create/update PRs, create the stack
gh stack sync                         # re-sync local with remote
```

`gh stack submit` opens a single-screen editor (Ctrl+S to submit, `--auto` to skip
it). If the branches already have open PRs but no stack yet, deselect every new PR
and press **Ctrl+B** to link the existing PRs into a stack.

### Chaining bases is not the same as creating a stack

`gh pr create --base <parent-branch>` sets up the right branch relationships, and
GitHub will detect them and offer a **"Preview stack" → "Create stack"** dialog on
the PR. But until someone clicks that button, it is only a chain of bases — not a
registered stack — so **the one-button stacked merge is not available yet.**

If a stack was built by hand this way, either click "Create stack" once or link the
PRs with `gh stack submit` + Ctrl+B. Do not tell the user a hand-built chain is
"stacked" without one of those steps.

Note that `gh stack init` adopts and may rebase existing branches, and `submit`
updates PR bases — so on branches that are already pushed with carefully written
PR descriptions, prefer the one-time click over re-driving the tooling.

## Common layerings

- **feature → tests.** The implementation reviews on its own; the tests review on
  their own. Merge the **top** so both land together. Never merge the feature
  layer alone — the trunk would take untested code, and that layer's own CI run
  proves nothing about the new code precisely because the tests are one PR up.
- **feature → docs.** Same idea; the doc is dead weight without the feature.
- **refactor → feature.** Put the mechanical move at the bottom so the
  interesting diff on top stays small.

When only part of a stack is genuinely ready, merge mid-stack — everything below
goes with it and the layers above retarget themselves.

## Merging

- **Merging the top PR merges the whole stack.** One button.
- Merging mid-stack merges everything below it; PRs above it **auto-retarget**.
- Stacks merge bottom-up, but the whole stack need not merge at once.

## Constraints

- All branches must live in the **same repository** — no cross-fork stacks.
- **Branch protection and required checks apply to every PR in the stack.** The
  top PR being green is not enough; each layer needs its own green run before a
  stacked merge will go. Check them all before telling the user it is ready.
- Supported in the GitHub CLI, website and mobile. **Not** GitHub Desktop.
- API-based merging needs the asynchronous merge API.

## Gotchas

- **Creating or rebasing a stack rewrites every layer.** GitHub rebases all
  branches in the stack — each SHA changes — and that re-triggers the full check
  suite on every layer, even ones that were already green. "Not ready" right after
  registering a stack usually just means the re-run is in flight. Wait for it
  rather than diagnosing it.
- **A chained-but-unregistered PR gets no checks at all** when workflows filter
  `pull_request: branches: [main]`, because its base is a feature branch and the
  filter excludes it. Symptom: the PR shows only third-party checks (a reviewer
  bot) and zero workflow runs. Registering the stack is what makes the layers
  start getting checked — so if a layer looks unchecked, check registration first,
  before touching any CI filter.
- **After a GitHub-side rebase your local branches are stale** — they point at the
  pre-rebase commits. Re-pull from GitHub or `gh stack sync` before doing anything
  further on them, and never push a stale local branch over a rebased remote.
- **Reshaping a stack rewrites history.** Use `git push --force-with-lease`, never
  a bare `--force`.
- **If a parent is merged out from under you** (likely with squash-merge, which
  deletes the branch), the child's base is now a merged commit. Re-fetch, rebase
  the child onto the new trunk, and confirm it carries no duplicate changes — a
  squash rewrites the parent's commits, so an auto-rebase can leave the child
  looking like it re-applies them. **Do not `git push` a branch whose remote was
  just deleted by a merge** — that silently resurrects it with a stale base.
- **Verify the shape before claiming it is stacked**, because a wrong base looks
  identical in the PR list:
  ```bash
  gh pr view <n> --json baseRefName,headRefName --jq '"\(.headRefName) -> \(.baseRefName)"'
  ```

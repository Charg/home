# Agent notes

## GitHub Actions

- Pin every `uses:` to a full commit SHA with a version comment.
- After adding or bumping an action, regenerate the lockfile with
  `gh actions-lock --no-narrow`. Without `--no-narrow` it rewrites SHA pins to
  tags, which zizmor's `unpinned-uses` audit rejects.

## Claude Code permissions

- In `nix/programs/claude-code/hm.nix`, every credential `Read(<path>)` deny
  in `permissions.deny` must be followed directly by matching `Grep(<path>)`
  and `Glob(<path>)` denies. Code Mode (`CLAUDE_CODE_EXPERIMENTAL_CODE_MODE`)
  is on, and `Read`/`Bash` rules don't cover searches made from `REPL` code.
- Do not add `REPL` to `permissions.deny`.

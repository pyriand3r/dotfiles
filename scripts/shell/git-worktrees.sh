# git-worktree.sh -- helper functions for working with git worktrees
#
# Source this from ~/.bashrc or ~/.zshrc:
#   [ -r ~/.config/shell/git-worktree.sh ] && . ~/.config/shell/git-worktree.sh
#
# Do NOT execute this file -- it must be sourced, otherwise the `cd` calls
# would happen in a subshell and have no effect on your current shell.
#
# NOTE: never declare a local variable named `path` here. In zsh `path` is
# tied to `PATH`, so `local path` empties PATH for the whole function and
# every external command (git, awk, ...) stops resolving.
#
# Optional environment overrides:
#   WT_ROOT  -- directory holding the worktrees   (default: <repo-parent>/worktrees)
#   WT_KEY   -- key file copied into each worktree (default: <repo-parent>/private_key_sv4.pem)

# ---------------------------------------------------------------------------
# wt -- create (or check out) a worktree and jump into it
#
# Usage: wt <name> [branch]
#   <name>   plain directory name, NOT a path -- the location is derived
#            from the main worktree (see WT_ROOT)
#   branch   defaults to <name>
#
# Resolution order for the branch:
#   1. local branch exists          -> check it out
#   2. origin/<branch> exists       -> create a tracking branch
#   3. neither                      -> create a new branch from HEAD
#
# Example: wt imp-3244 'improvement/#3244'
# ---------------------------------------------------------------------------
wt() {
  local wt_name="$1" wt_branch="${2:-$1}"
  [ -n "$wt_name" ] || { echo "usage: wt <name> [branch]" >&2; return 2; }

  case "$wt_name" in
    */*) echo "wt: <name> must be a plain directory name, not a path" >&2; return 2 ;;
  esac

  git rev-parse --is-inside-work-tree >/dev/null 2>&1 || {
    echo "wt: not inside a Git work tree" >&2; return 1
  }

  local wt_main wt_base wt_root wt_key wt_dest
  # First line of `worktree list --porcelain` is always the main worktree.
  wt_main=$(git worktree list --porcelain | awk 'NR==1 {sub(/^worktree /, ""); print}')
  wt_base=$(dirname "$wt_main")
  wt_root="${WT_ROOT:-$wt_base/worktrees}"
  wt_key="${WT_KEY:-$wt_base/private_key_sv4.pem}"
  wt_dest="$wt_root/$wt_name"

  if [ -e "$wt_dest" ]; then
    echo "wt: '$wt_dest' already exists." >&2; return 1
  fi
  mkdir -p "$wt_root" || return 1

  if git show-ref --verify --quiet "refs/heads/$wt_branch"; then
    echo "wt: local branch '$wt_branch' exists -> checking out"
    git worktree add "$wt_dest" "$wt_branch" || return 1
  elif git show-ref --verify --quiet "refs/remotes/origin/$wt_branch"; then
    echo "wt: found remote branch 'origin/$wt_branch' -> creating tracking branch"
    git worktree add --track -b "$wt_branch" "$wt_dest" "origin/$wt_branch" || return 1
  else
    echo "wt: creating new branch '$wt_branch'"
    git worktree add -b "$wt_branch" "$wt_dest" || return 1
  fi

  if [ -f "$wt_key" ]; then
    cp "$wt_key" "$wt_dest/" || echo "wt: warning - could not copy key file" >&2
  else
    echo "wt: warning - key file not found: $wt_key" >&2
  fi

  cd "$wt_dest" || return 1
  echo "Now in: $PWD ($(git symbolic-ref --quiet --short HEAD))"
}

# ---------------------------------------------------------------------------
# wtrm -- remove the worktree you are currently in, return to the main
#         worktree and delete the associated branch
#
# Usage: wtrm [-f]
#   -f  force removal of a dirty/locked worktree and delete the branch
#       with `git branch -D` (i.e. even if it is not merged)
#
# Without -f the branch is deleted via `git branch -d`, which refuses to
# drop unmerged work.
# ---------------------------------------------------------------------------
wtrm() {
  local wt_force=0
  case "$1" in
    -f|--force) wt_force=1 ;;
    "") ;;
    *) echo "usage: wtrm [-f]" >&2; return 2 ;;
  esac

  git rev-parse --is-inside-work-tree >/dev/null 2>&1 || {
    echo "wtrm: not inside a Git work tree" >&2; return 1
  }

  local wt_gitdir wt_commondir wt_current wt_main wt_branch
  wt_gitdir=$(git rev-parse --path-format=absolute --git-dir)           || return 1
  wt_commondir=$(git rev-parse --path-format=absolute --git-common-dir) || return 1

  # In the main worktree both paths are identical -> refuse.
  if [ "$wt_gitdir" = "$wt_commondir" ]; then
    echo "wtrm: you are in the main worktree, it cannot be removed." >&2
    return 1
  fi

  wt_current=$(git rev-parse --show-toplevel) || return 1
  # Remember the branch BEFORE the worktree is gone. Empty on detached HEAD.
  wt_branch=$(git symbolic-ref --quiet --short HEAD 2>/dev/null)

  wt_main=$(git worktree list --porcelain | awk 'NR==1 {sub(/^worktree /, ""); print}')
  [ -d "$wt_main" ] || { echo "wtrm: main worktree not found" >&2; return 1; }

  # Leave the directory first, then delete it -- otherwise the shell ends up
  # sitting in a path that no longer exists.
  cd "$wt_main" || return 1

  if [ "$wt_force" -eq 1 ]; then
    git worktree remove --force "$wt_current"
  else
    git worktree remove "$wt_current"
  fi || {
    echo "wtrm: removal failed, changing back." >&2
    cd "$wt_current" 2>/dev/null
    return 1
  }
  echo "Worktree removed: $wt_current"

  if [ -n "$wt_branch" ]; then
    if [ "$wt_force" -eq 1 ]; then
      git branch -D "$wt_branch" && echo "Branch deleted (forced): $wt_branch"
    else
      if git branch -d "$wt_branch" 2>/dev/null; then
        echo "Branch deleted: $wt_branch"
      else
        echo "Branch '$wt_branch' NOT deleted (not merged). Force with 'git branch -D $wt_branch'."
      fi
    fi
  else
    echo "No branch deleted (detached HEAD)."
  fi

  echo "Now in: $PWD"
}

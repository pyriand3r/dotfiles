# git-commit-branch.sh -- commit with the current branch name as message prefix
#
# Source this from ~/.zshrc (done automatically for ~/.scripts/shell/*.sh).
# Do NOT execute this file.
#
# NOTE: never declare a local variable named `path` here (zsh ties it to PATH).
#
# Usage: gcm <message words...>
#   gcm Fix null pointer in parser   ->  git commit -m "bug/#1234 Fix null pointer in parser"
#
# Prefix is only added when the branch name contains '#'. The global
# prepare-commit-msg hook (~/.scripts/git-hooks) skips messages that already
# start with the branch name, so there is never a double prefix.
unalias gcm 2>/dev/null   # oh-my-zsh git plugin aliases gcm to "git checkout <main>"
gcm() {
  if [ $# -eq 0 ]; then
    echo "usage: gcm <message words...>" >&2
    return 1
  fi
  local branch
  branch=$(git symbolic-ref --short -q HEAD) || {
    echo "gcm: not on a branch (detached HEAD?)" >&2
    return 1
  }
  case "$branch" in
    *'#'*) git commit -m "$branch $*" ;;
    *)     git commit -m "$*" ;;
  esac
}

# git_smart: runs a git command quietly first (non-interactive);
# if it fails (including due to missing credentials), it re-runs interactively without --quiet.
# no stdout/stderr noise from the helper itself — only from git.
git_smart() {
  if [[ $# -eq 0 ]]; then
    return 2
  fi

  local -a orig_args=("$@")
  local -a quiet_args=()
  local have_quiet=0

  # detect if user already passed -q/--quiet
  for a in "${orig_args[@]}"; do
    if [[ "$a" == "-q" || "$a" == "--quiet" ]]; then
      have_quiet=1
      break
    fi
  done

  if (( have_quiet )); then
    quiet_args=("${orig_args[@]}")
  else
    quiet_args=("${orig_args[@]}" "--quiet")
  fi

  local errfile
  errfile="$(mktemp -t git_smart_stderr.XXXXXX)"

  # first attempt: quiet + no prompts
  GIT_TERMINAL_PROMPT=0 git "${quiet_args[@]}" 2> "$errfile"
  local rc=$?

  if [[ $rc -eq 0 ]]; then
    rm -f "$errfile"
    return 0
  fi

  # strip -q / --quiet for re-run
  local -a interactive_args=()
  for a in "${orig_args[@]}"; do
    if [[ "$a" == "-q" || "$a" == "--quiet" ]]; then
      continue
    fi
    interactive_args+=("$a")
  done

  rm -f "$errfile"

  # second attempt: prompts enabled, not quiet
  GIT_TERMINAL_PROMPT=1 git "${interactive_args[@]}"
  return $?
}

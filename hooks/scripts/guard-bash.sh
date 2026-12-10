#!/usr/bin/env bash
# O2 PreToolUse hook (Bash): denies catastrophic commands, asks before destructive ones,
# and blocks reading secret files through the shell.
# Commands are split on ; && || | & and each segment is checked on its own. Quoting is
# handled loosely (quotes are stripped), which errs on the side of blocking.
set -u
. "${BASH_SOURCE[0]%/*}/lib.sh"
input="$(cat)"
cmd="$(json_field "$input" command)"
[ -z "$cmd" ] && exit 0

DANGER_TARGETS=" / /* ~ ~/ ~/* \$HOME \$HOME/ \$HOME/* \${HOME} \${HOME}/ \${HOME}/* . ./ ./* .. ../ ../* * /bin /boot /dev /etc /home /lib /opt /root /sbin /usr /var /Users /System /Applications "
READERS=" cat less more head tail bat nl strings xxd od tac base64 source . "

ask_reason=""

check_rm() { # args after rm
  local recursive="" a
  local targets=()
  for a in "$@"; do
    case "$a" in
      --recursive|-r|-R) recursive=1 ;;
      --*) ;;
      -*) [[ "$a" == *[rR]* ]] && recursive=1 ;;
      *) targets+=("$a") ;;
    esac
  done
  [ -z "$recursive" ] && return 0
  for a in "${targets[@]}"; do
    a="${a%/}"; [ -z "$a" ] && a="/"
    case "$DANGER_TARGETS" in *" $a "*|*" $a/ "*)
      decide deny "O2 guard: recursive delete of '$a' (root, home, system, parent or wildcard path) is blocked. Delete specific paths instead." ;;
    esac
  done
}

check_git() { # args after git
  local args=("$@") i=0 sub=""
  while [ $i -lt ${#args[@]} ]; do # skip global options
    case "${args[$i]}" in
      -C|-c|--git-dir|--work-tree) i=$((i+2)) ;;
      -*) i=$((i+1)) ;;
      *) sub="${args[$i]}"; i=$((i+1)); break ;;
    esac
  done
  local rest=("${args[@]:$i}") a
  case "$sub" in
    push)
      local force="" lease="" protected="" delete_protected="" deleting="" positional=0
      for a in "${rest[@]}"; do
        case "$a" in
          --force-with-lease*|--force-if-includes) lease=1 ;;
          --force|-f) force=1 ;;
          --mirror) ask_reason="O2 guard: git push --mirror overwrites and deletes remote refs. Confirm it is intended." ;;
          -*) [[ "$a" =~ ^-[a-zA-Z]*f ]] && force=1 ;;
          +*) force=1; a="${a#+}" ;;
        esac
        case "$a" in main|master|*:main|*:master|refs/heads/main|refs/heads/master|*:refs/heads/main|*:refs/heads/master) protected=1 ;; esac
        case "$a" in :main|:master|:refs/heads/main|:refs/heads/master) delete_protected=1 ;; esac
        case "$a" in --delete|-d) deleting=1 ;; -*) ;; *) positional=$((positional+1)) ;; esac
      done
      if [ -n "$deleting" ] && [ -n "$protected" ]; then delete_protected=1; fi
      [ -n "$delete_protected" ] && decide deny "O2 guard: deleting the remote main/master branch is blocked."
      if { [ -n "$force" ] || [ -n "$lease" ]; } && [ "$positional" -le 1 ]; then
        case "$(git rev-parse --abbrev-ref HEAD 2>/dev/null)" in main|master) protected=1 ;; esac
      fi
      if [ -n "$force" ] && [ -n "$protected" ]; then decide deny "O2 guard: force-pushing to main/master is blocked."; fi
      if [ -n "$force" ] || [ -n "$lease" ]; then ask_reason="O2 guard: force push rewrites remote history. Confirm it is intended."; fi ;;
    reset) for a in "${rest[@]}"; do [ "$a" = "--hard" ] && ask_reason="O2 guard: git reset --hard discards uncommitted work. Confirm it is intended."; done ;;
    clean) for a in "${rest[@]}"; do [[ "$a" =~ ^-[a-zA-Z]*f ]] && ask_reason="O2 guard: git clean -f deletes untracked files. Confirm it is intended."; done ;;
    branch) for a in "${rest[@]}"; do [ "$a" = "-D" ] && ask_reason="O2 guard: git branch -D deletes a branch even if unmerged. Confirm it is intended."; done ;;
    checkout|restore)
      local saw_dd=""
      for a in "${rest[@]}"; do
        [ "$a" = "--" ] && { saw_dd=1; continue; }
        if { [ -n "$saw_dd" ] || [ "$sub" = "checkout" ]; } && [ "$a" = "." ]; then ask_reason="O2 guard: this discards all uncommitted changes. Confirm it is intended."; fi
      done
      [ "$sub" = "restore" ] && [ "${rest[*]:-}" = "." ] && ask_reason="O2 guard: this discards all uncommitted changes. Confirm it is intended." ;;
  esac
}

check_segment() {
  local seg="$1" words=() w
  seg="${seg//\"/}"; seg="${seg//\'/}"
  read -r -a words <<< "$seg"
  # skip env assignments and wrappers
  while [ ${#words[@]} -gt 0 ]; do
    w="${words[0]}"
    case "$w" in
      sudo|doas|command|exec|nohup|time|env|xargs|stdbuf) words=("${words[@]:1}") ;;
      timeout|nice|ionice) words=("${words[@]:1}")
        # drop their numeric/duration argument (timeout 5, nice -n 10)
        while [ ${#words[@]} -gt 0 ] && [[ "${words[0]}" =~ ^(-[a-z]|-?[0-9][0-9.]*[smhd]?)$ ]]; do words=("${words[@]:1}"); done ;;
      -*) words=("${words[@]:1}") ;;
      *=*) words=("${words[@]:1}") ;;
      *) break ;;
    esac
  done
  [ ${#words[@]} -eq 0 ] && return 0
  local prog="${words[0]##*/}"
  case "$prog" in
    bash|sh|zsh|dash|ksh)
      local i
      for ((i=1; i<${#words[@]}; i++)); do
        if [ "${words[$i]}" = "-c" ]; then check_segment "${words[*]:$((i+1))}"; return; fi
      done ;;
    eval) check_segment "${words[*]:1}"; return ;;
    rm) check_rm "${words[@]:1}" ;;
    find)
      case " ${words[*]} " in *" -delete "*|*" -exec rm "*|*" -execdir rm "*)
        for w in "${words[@]:1}"; do
          case "$w" in -*) break ;; esac
          w="${w%/}"; [ -z "$w" ] && w="/"
          case "$DANGER_TARGETS" in *" $w "*) decide deny "O2 guard: find with deletion over '$w' is blocked. Target a specific directory." ;; esac
        done ;;
      esac ;;
    git) check_git "${words[@]:1}" ;;
  esac
  case "$READERS" in *" $prog "*)
    for w in "${words[@]:1}"; do
      case "$w" in -*) continue ;; esac
      if is_secret_path "$w"; then
        decide deny "O2 guard: reading ${w##*/} through the shell is blocked (secret file). Ask the user for the specific value you need."
      fi
    done ;;
  esac
}

# split on ; && || | & (and newlines)
normalized="$(printf '%s' "$cmd" | sed -E 's/(\|\||&&|[;|&])/\n/g')"
while IFS= read -r segment; do
  [ -n "${segment// /}" ] && check_segment "$segment"
done <<< "$normalized"

[ -n "$ask_reason" ] && decide ask "$ask_reason"
exit 0

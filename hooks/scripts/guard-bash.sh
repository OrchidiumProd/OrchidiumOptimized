#!/usr/bin/env bash
# O2 PreToolUse hook (Bash): denies catastrophic commands, asks before destructive ones,
# and blocks reading secret files through the shell.
# Commands are split into simple commands (see split_command) and each is checked on its own.
# Quotes and backslashes are then stripped, which errs on the side of blocking.
set -u
. "${BASH_SOURCE[0]%/*}/lib.sh"
input="$(cat)"
cmd="$(json_field "$input" command)"
[ -z "$cmd" ] && exit 0

# Normalized targets (see norm_target) that a recursive delete must never hit.
DANGER_TARGETS=" / ~ . .. * /bin /boot /dev /etc /home /lib /opt /root /sbin /usr /var /Users /System /Applications "
# Commands that may name a secret file without exposing its content.
SECRET_SAFE=" ls stat test [ touch rm chmod chown mkdir mv echo printf file wc find tee ssh scp sftp ssh-add ssh-keygen docker docker-compose podman "
CWD="$(pwd -P 2>/dev/null || pwd)"

ask_reason=""

# norm_target <path>: canonical form for comparison with DANGER_TARGETS.
norm_target() {
  local a="$1" prev=""
  case "$a" in \$HOME|\$HOME/*) a="~${a#\$HOME}" ;; \$PWD|\$PWD/*) a=".${a#\$PWD}" ;; esac
  while [ "$a" != "$prev" ]; do
    prev="$a"
    a="${a//\/\//\/}"; a="${a//\/.\//\/}"
    case "$a" in */.) a="${a%/.}" ;; */\*) a="${a%/\*}" ;; ?*/) a="${a%/}" ;; esac
    [ -z "$a" ] && a="/"
  done
  case "$a" in "$HOME") a="~" ;; "$HOME"/*) [ "${a#"$HOME"/}" = "*" ] && a="~" ;; esac
  [ "$a" = "$CWD" ] && a="."
  printf '%s' "$a"
}

is_danger() { case "$DANGER_TARGETS" in *" $1 "*) return 0 ;; esac; return 1; }

check_rm() { # args after rm
  local recursive="" a n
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
  for a in ${targets[@]+"${targets[@]}"}; do
    n="$(norm_target "$a")"
    is_danger "$n" && decide deny "O2 guard: recursive delete of '$a' (root, home, system, current, parent or wildcard path) is blocked. Delete specific paths instead."
  done
}

check_find() { # args after find
  local w n filtered="" deleting=""
  case " $* " in *" -delete "*|*" -exec rm "*|*" -execdir rm "*) deleting=1 ;; esac
  [ -z "$deleting" ] && return 0
  case " $* " in *" -name "*|*" -iname "*|*" -path "*|*" -ipath "*|*" -regex "*|*" -type "*|*" -mtime "*|*" -mmin "*|*" -newer "*|*" -empty "*|*" -size "*) filtered=1 ;; esac
  for w in "$@"; do
    case "$w" in -*|!) break ;; esac
    n="$(norm_target "$w")"
    if [ "$n" = "." ]; then
      [ -z "$filtered" ] && ask_reason="O2 guard: find deletes everything under the current directory. Confirm it is intended."
    elif is_danger "$n"; then
      decide deny "O2 guard: find with deletion over '$w' is blocked. Target a specific directory."
    fi
  done
}

check_git() { # args after git
  local args=("$@") i=0 sub=""
  [ $# -eq 0 ] && return 0
  while [ $i -lt ${#args[@]} ]; do # skip global options
    case "${args[$i]}" in
      -C|-c|--git-dir|--work-tree) i=$((i+2)) ;;
      -*) i=$((i+1)) ;;
      *) sub="${args[$i]}"; i=$((i+1)); break ;;
    esac
  done
  local rest=("${args[@]:$i}") a current
  case "$sub" in
    push)
      local force="" lease="" protected="" delete_protected="" deleting="" positional=0
      current="$(git rev-parse --abbrev-ref HEAD 2>/dev/null)"
      for a in ${rest[@]+"${rest[@]}"}; do
        case "$a" in
          --force-with-lease*|--force-if-includes) lease=1 ;;
          --force|-f) force=1 ;;
          --mirror) ask_reason="O2 guard: git push --mirror overwrites and deletes remote refs. Confirm it is intended." ;;
          -*) [[ "$a" =~ ^-[a-zA-Z]*f ]] && force=1 ;;
          +*) force=1; a="${a#+}" ;;
        esac
        case "$a" in HEAD|@|HEAD:HEAD) a="$current" ;; esac
        case "$a" in main|master|*:main|*:master|refs/heads/main|refs/heads/master|*:refs/heads/main|*:refs/heads/master) protected=1 ;; esac
        case "$a" in :main|:master|:refs/heads/main|:refs/heads/master) delete_protected=1 ;; esac
        case "$a" in --delete|-d) deleting=1 ;; -*) ;; *) positional=$((positional+1)) ;; esac
      done
      if [ -n "$deleting" ] && [ -n "$protected" ]; then delete_protected=1; fi
      [ -n "$delete_protected" ] && decide deny "O2 guard: deleting the remote main/master branch is blocked."
      if { [ -n "$force" ] || [ -n "$lease" ]; } && [ "$positional" -le 1 ]; then
        case "$current" in main|master) protected=1 ;; esac
      fi
      if [ -n "$force" ] && [ -n "$protected" ]; then decide deny "O2 guard: force-pushing to main/master is blocked."; fi
      if [ -n "$force" ] || [ -n "$lease" ]; then ask_reason="O2 guard: force push rewrites remote history. Confirm it is intended."; fi ;;
    reset) for a in ${rest[@]+"${rest[@]}"}; do [ "$a" = "--hard" ] && ask_reason="O2 guard: git reset --hard discards uncommitted work. Confirm it is intended."; done ;;
    clean) for a in ${rest[@]+"${rest[@]}"}; do [[ "$a" =~ ^-[a-zA-Z]*f ]] && ask_reason="O2 guard: git clean -f deletes untracked files. Confirm it is intended."; done ;;
    branch) for a in ${rest[@]+"${rest[@]}"}; do [ "$a" = "-D" ] && ask_reason="O2 guard: git branch -D deletes a branch even if unmerged. Confirm it is intended."; done ;;
    checkout|restore)
      local saw_dd=""
      for a in ${rest[@]+"${rest[@]}"}; do
        [ "$a" = "--" ] && { saw_dd=1; continue; }
        if { [ -n "$saw_dd" ] || [ "$sub" = "checkout" ]; } && [ "$a" = "." ]; then ask_reason="O2 guard: this discards all uncommitted changes. Confirm it is intended."; fi
      done
      [ "$sub" = "restore" ] && [ "${rest[*]:-}" = "." ] && ask_reason="O2 guard: this discards all uncommitted changes. Confirm it is intended." ;;
  esac
}

# wrapper_value_opts <wrapper>: its short options that take a separate value.
wrapper_value_opts() {
  case "$1" in
    sudo) echo "u g C h p U r t D R T" ;;
    doas|env) echo "u C" ;;
    xargs) echo "n P I L s d E a" ;;
    timeout) echo "s k" ;;
    nice) echo "n" ;;
    ionice) echo "c n p" ;;
    stdbuf) echo "i o e" ;;
  esac
}

check_secret_args() { # prog, args: deny if a secret file is read, copied or sourced
  local prog="$1" w skip_next="" i=0 last
  shift
  case "$SECRET_SAFE" in *" $prog "*) return 0 ;; esac
  if [ "$prog" = "git" ]; then case "${1:-}" in rm|mv|status|check-ignore|ls-files) return 0 ;; esac; fi
  last=$#
  for w in "$@"; do
    i=$((i+1))
    if [ -n "$skip_next" ]; then skip_next=""; continue; fi
    case "$w" in
      ">"|">>"|"1>"|"2>"|"&>") skip_next=1; continue ;; # write target
      ">"*|[12]">"*|"&>"*) continue ;;
      "<") continue ;;
      "<"*) w="${w#<}" ;;
      -*=*) w="${w#*=}" ;;
      -*) continue ;;
    esac
    # cp/mv/install/ln: the last argument is a destination, not something read
    case "$prog" in cp|mv|install|ln) [ "$i" -eq "$last" ] && continue ;; esac
    if is_secret_path "$w"; then
      decide deny "O2 guard: reading ${w##*/} through the shell is blocked (secret file). Ask the user for the specific value you need."
    fi
  done
}

# split_command: one segment per line. Splits on ; & | ( ) and backticks outside quotes, on
# standalone { and } (command groups, not brace expansion), and on $( ) and backticks inside
# double quotes. Text inside single quotes is never split. ${VAR} becomes $VAR first.
split_command() {
  printf '%s' "$1" | sed -E 's/\$\{([A-Za-z_][A-Za-z0-9_]*)\}/$\1/g' | awk '
    BEGIN { RS = "\001" }
    {
      n = length($0); out = ""; sq = 0; dq = 0; sub_depth = 0
      for (i = 1; i <= n; i++) {
        c = substr($0, i, 1); p = (i > 1) ? substr($0, i - 1, 1) : " "; nx = (i < n) ? substr($0, i + 1, 1) : " "
        if (sq) { if (c == "\047") sq = 0; out = out c; continue }
        if (c == "\\") { out = out c nx; i++; continue }
        if (dq) {
          if (c == "\"") { dq = 0; out = out c; continue }
          if (c == "$" && nx == "(") { out = out "\n"; i++; sub_depth++; continue }
          if (c == ")" && sub_depth > 0) { out = out "\n"; sub_depth--; continue }
          if (c == "`") { out = out "\n"; continue }
          out = out c; continue
        }
        if (c == "\047") { sq = 1; out = out c; continue }
        if (c == "\"") { dq = 1; out = out c; continue }
        if (c == ";" || c == "&" || c == "|" || c == "(" || c == ")" || c == "`" || c == "\n") { out = out "\n"; continue }
        if ((c == "{" || c == "}") && (p ~ /[ \t;]/) && (nx ~ /[ \t;]/)) { out = out "\n"; continue }
        out = out c
      }
      printf "%s\n", out
    }'
}

check_command() {
  local segment
  while IFS= read -r segment; do
    [ -n "${segment// /}" ] && check_segment "$segment"
  done <<< "$(split_command "$1")"
}

check_segment() {
  local seg="$1" words=() w wrap="" vopts
  seg="${seg//\"/}"; seg="${seg//\'/}"; seg="${seg//\\/}"
  read -r -a words <<< "$seg"
  # skip env assignments and wrappers (with the values of their options)
  while [ ${#words[@]} -gt 0 ]; do
    w="${words[0]}"
    case "$w" in
      sudo|doas|command|exec|nohup|time|env|xargs|stdbuf|timeout|nice|ionice|builtin)
        wrap="$w"; words=("${words[@]:1}")
        if [ "$wrap" = "timeout" ]; then # options, then a duration
          while [ ${#words[@]} -gt 0 ] && [[ "${words[0]}" == -* ]]; do
            case " $(wrapper_value_opts timeout) " in *" ${words[0]#-} "*) words=("${words[@]:2}") ;; *) words=("${words[@]:1}") ;; esac
          done
          [ ${#words[@]} -gt 0 ] && [[ "${words[0]}" =~ ^[0-9][0-9.]*[smhd]?$ ]] && words=("${words[@]:1}")
        fi ;;
      --user|--group|--chdir|--host|--prompt|--role|--type|--other-user|--unset|--max-args|--max-procs|--signal|--kill-after|--adjustment|--class|--classdata|--input|--output|--error)
        words=("${words[@]:2}") ;;
      -?)
        vopts="$(wrapper_value_opts "$wrap")"
        case " $vopts " in *" ${w#-} "*) words=("${words[@]:2}") ;; *) words=("${words[@]:1}") ;; esac ;;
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
        if [[ "${words[$i]}" =~ ^-[a-zA-Z]*c[a-zA-Z]*$ ]]; then check_command "${words[*]:$((i+1))}"; return; fi
      done ;;
    eval) check_command "${words[*]:1}"; return ;;
    rm) check_rm "${words[@]:1}" ;;
    find) check_find "${words[@]:1}" ;;
    git) check_git "${words[@]:1}" ;;
  esac
  check_secret_args "$prog" "${words[@]:1}"
}

check_command "$cmd"

[ -n "$ask_reason" ] && decide ask "$ask_reason"
exit 0

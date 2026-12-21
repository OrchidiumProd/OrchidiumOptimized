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
# scp, sftp and docker cp send files elsewhere: they are checked, not listed here.
SECRET_SAFE=" ls stat test [ touch rm chmod chown mkdir mv echo printf file wc find tee ssh ssh-add ssh-keygen "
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
    case "$n" in
      .git|*/.git) ask_reason="O2 guard: deleting '$a' erases the repository's history. Confirm it is intended." ;;
      \~/.claude|"$HOME/.claude") ask_reason="O2 guard: deleting '$a' erases your whole Claude Code configuration. Confirm it is intended." ;;
    esac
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
    stash) case "${rest[0]:-}" in drop|clear) ask_reason="O2 guard: git stash ${rest[0]} deletes stashed work for good. Confirm it is intended." ;; esac ;;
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

# check_recursive_grep <prog> <args>: a recursive grep prints matching lines of every file,
# secret files included. Asks when a secret file exists under a searched directory, unless
# the command excludes files itself (--exclude, -g, ...).
check_recursive_grep() {
  local prog="$1" w recursive="" pattern_given="" skip="" dirs=() d f
  shift
  for w in "$@"; do
    [ -n "$skip" ] && { skip=""; continue; }
    case "$w" in
      --exclude=*|--exclude|--exclude-from*|--include*|-g|--glob*|--type*|-t) return 0 ;;
      -e|-f) pattern_given=1; skip=1 ;;
      --regexp*|--file*) pattern_given=1 ;;
      --recursive|--dereference-recursive|--hidden|--no-ignore*) recursive=1 ;;
      --*) ;;
      -u*) [ "$prog" = "rg" ] && recursive=1 ;;
      -*) [ "$prog" != "rg" ] && [[ "$w" == *[rR]* ]] && recursive=1 ;;
      *) if [ -z "$pattern_given" ]; then pattern_given=1; else dirs+=("$w"); fi ;;
    esac
  done
  [ -z "$recursive" ] && return 0
  [ ${#dirs[@]} -eq 0 ] && dirs=(.)
  for d in "${dirs[@]}"; do
    [ -d "$d" ] || continue
    while IFS= read -r f; do
      [ -n "$f" ] && is_secret_path "$f" && { ask_reason="O2 guard: this recursive search also reads ${f#./} (secret file). Add --exclude for it, or confirm."; return 0; }
    done <<< "$(find "$d" -maxdepth 4 \( -name node_modules -o -name .git \) -prune -o -type f \( -name '.env*' -o -name '.envrc' -o -name '*.pem' -o -name '*.key' -o -name '*.p12' -o -name '*.pfx' -o -name '*.tfvars*' -o -name 'credentials*' -o -name '.netrc' -o -name '.npmrc' -o -name '.pypirc' -o -name '.pgpass' -o -name '.git-credentials' -o -name '*service*account*.json' \) -print 2>/dev/null | head -50)"
  done
}

check_secret_args() { # prog, args: deny if a secret file is read, copied, sourced or sent
  local prog="$1" w prev="" skip_next="" skip_pattern="" i=0 last
  shift
  case "$SECRET_SAFE" in *" $prog "*) return 0 ;; esac
  case "$prog" in
    grep|egrep|fgrep|rg|ag|sed|awk|gawk|mawk|jq|yq) skip_pattern=1 ;; # first operand is a pattern or script
    git) # only subcommands that print file content; rev:path names a file too
      while [ $# -gt 0 ]; do
        case "$1" in -C|-c|--git-dir|--work-tree|--namespace) shift; [ $# -gt 0 ] && shift ;; -*) shift ;; *) break ;; esac
      done
      case "${1:-}" in show|diff|blame|cat-file|log|grep|archive) ;; *) return 0 ;; esac ;;
  esac
  last=$#
  for w in "$@"; do
    i=$((i+1))
    if [ -n "$skip_next" ]; then skip_next=""; prev="$w"; continue; fi
    case "$prog" in scp|sftp) # an identity file or ssh option is used, not sent
      case "$w" in -[iFoPJS]) skip_next=1; prev="$w"; continue ;; -[iF]?*) prev="$w"; continue ;; esac ;;
    esac
    case "$w" in
      *" "*|*"	"*) # quoted text: a command string after -c/--run/-S or for watch, else a message or pattern
        skip_pattern=""
        if [ "$prog" = "watch" ] || [[ "$prev" =~ ^(-[a-zA-Z]*c|-S|--split-string|--run|--command)$ ]]; then
          check_command "$w"
        elif [[ "$w" == */* ]] && is_secret_path "$w"; then
          decide deny "O2 guard: reading or sending ${w##*/} through the shell is blocked (secret file). Ask the user for the specific value you need."
        fi
        prev="$w"; continue ;;
      ">"|">>"|"1>"|"2>"|"&>"|"<<"|"<<<"|"<<-") skip_next=1; prev="$w"; continue ;; # write target or heredoc
      ">"*|[12]">"*|"&>"*|"<<"*) prev="$w"; continue ;;
      "<") prev="$w"; continue ;;
      "<"*) w="${w#<}" ;;
      --env-file|--env) skip_next=1; prev="$w"; continue ;; # loaded by the program, not printed
      --env-file=*|--env=*) prev="$w"; continue ;;
      --exclude|--include|--exclude-dir|--glob|-g) skip_next=1; prev="$w"; continue ;; # a file filter, not a file read
      --exclude=*|--include=*|--exclude-dir=*|--glob=*) prev="$w"; continue ;;
      -e|--regexp|--expression) skip_pattern=""; skip_next=1; prev="$w"; continue ;; # a pattern follows
      -f|--file) skip_pattern=""; prev="$w"; continue ;; # a file follows: checked
      -*=*) w="${w#*=}" ;;
      --*) prev="$w"; continue ;;
      -??*) w="${w:2}" ;; # value glued to a short option: -d@.env, -T.env
      -*) prev="$w"; continue ;;
      *)
        if [ -n "$skip_pattern" ]; then skip_pattern=""; prev="$w"; continue; fi ;;
    esac
    prev="$w"
    case "$w" in @*) w="${w#@}" ;; *=@*) w="${w#*=@}" ;; *=\<*) w="${w#*=<}" ;; esac
    [ "$prog" = "git" ] && w="${w#*:}"
    # cp/mv/install/ln: the last argument is a destination, not something read
    case "$prog" in cp|mv|install|ln) [ "$i" -eq "$last" ] && continue ;; esac
    if is_secret_path "$w"; then
      decide deny "O2 guard: reading or sending ${w##*/} through the shell is blocked (secret file). Ask the user for the specific value you need."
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

# split_words: the words of one simple command, one per line, with quotes and backslashes
# removed. A quoted string stays one word, spaces included.
split_words() {
  printf '%s' "$1" | awk '
    BEGIN { RS = "\001" }
    {
      n = length($0); w = ""; inw = 0; sq = 0; dq = 0
      for (i = 1; i <= n; i++) {
        c = substr($0, i, 1)
        if (sq) { if (c == "\047") sq = 0; else w = w c; continue }
        if (dq) {
          if (c == "\"") dq = 0
          else if (c == "\\" && i < n) { i++; w = w substr($0, i, 1) }
          else w = w c
          continue
        }
        if (c == " " || c == "\t" || c == "\n") { if (inw) { print w; w = ""; inw = 0 }; continue }
        inw = 1
        if (c == "\047") sq = 1
        else if (c == "\"") dq = 1
        else if (c == "\\") { if (i < n) { i++; w = w substr($0, i, 1) } }
        else w = w c
      }
      if (inw) print w
    }'
}

check_segment() {
  local words=() w wrap="" vopts
  while IFS= read -r w; do words+=("$w"); done <<< "$(split_words "$1")"
  [ ${#words[@]} -eq 1 ] && [ -z "${words[0]}" ] && return 0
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
  # a whole command passed as one quoted word (env -S "cmd", or a quoted command line)
  case "${words[0]}" in *" "*) check_command "${words[0]}"; return ;; esac
  # $(<file) and a bare "< file" print the file, like cat
  case "${words[0]}" in
    "<") check_secret_args cat "${words[@]:1}"; return ;;
    "<"*) check_secret_args cat "${words[0]#<}" "${words[@]:1}"; return ;;
  esac
  local prog="${words[0]##*/}"
  case "$prog" in
    grep|egrep|fgrep|rg) check_recursive_grep "$prog" "${words[@]:1}" ;;
    bash|sh|zsh|dash|ksh)
      local i
      for ((i=1; i<${#words[@]}; i++)); do
        if [[ "${words[$i]}" =~ ^-[a-zA-Z]*c[a-zA-Z]*$ ]]; then
          i=$((i+1)); [ "${words[$i]:-}" = "--" ] && i=$((i+1))
          [ $i -lt ${#words[@]} ] && check_command "${words[$i]}"; return
        fi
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

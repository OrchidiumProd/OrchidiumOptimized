#!/usr/bin/env bash
# O2 PreToolUse hook (Bash|PowerShell): denies catastrophic commands, asks before destructive ones,
# and blocks reading secret files through the shell.
# Commands are split into simple commands (see split_command) and each is checked on its own.
# Quotes and backslashes are then stripped, which errs on the side of blocking.
set -u
. "${BASH_SOURCE[0]%/*}/lib.sh"
input="$(cat)"
json_field "$input" command; cmd="$FIELD"
[ -z "$cmd" ] && exit 0
# PowerShell tool (Windows): \ separates folders and ` escapes, so make paths look like bash's.
POWERSHELL=""
if [[ "$input" =~ \"tool_name\"[[:space:]]*:[[:space:]]*\"PowerShell\" ]]; then
  POWERSHELL=1; cmd="${cmd//\\//}"; cmd="${cmd//\`/}"
fi

# may_matter <command>: false if no check below can object to the command, whatever its structure:
# it holds none of the names they look for, even with its quotes and backslashes removed. Most
# commands stop here, without starting a process. A check for a new name must add it here too.
RISKY_NAMES='rm([^a-z0-9_]|$)|delete|destroy|prune|volume|mkfs|wipefs|dropdb|of=/dev|curl|wget|iwr|irm|invoke-|powershell|pwsh|cmd'
RISKY_GIT='git.*(push|reset|clean|stash|branch|checkout|restore|switch|add|stage)'
RISKY_GREP='(grep|rg).*(-[a-z0-9]*[ru]|--hidden)'
SECRET_NAMES='\.env|\.pem|\.key|\.p12|\.pfx|\.keystore|\.jks|\.tfvars|id_(rsa|dsa|ecdsa|ed25519)|credentials|\.netrc|\.pgpass|\.npmrc|\.pypirc|service[-_]account|\.ssh|\.gnupg|\.kube|\.docker|\.config/gh'
may_matter() {
  local text="$1" rc=1 joined=$'\\\n'
  [ ${#text} -gt $BASH_LIMIT ] && return 0
  text="${text//"$joined"/}"; text="${text//[\"\'\\*]/}"
  shopt -s nocasematch
  [[ "$text" =~ $RISKY_NAMES || "$text" =~ $RISKY_GIT || "$text" =~ $RISKY_GREP || "$text" =~ $SECRET_NAMES ]] && rc=0
  shopt -u nocasematch
  return $rc
}
[ -z "$POWERSHELL" ] && ! may_matter "$cmd" && exit 0

# Normalized targets (see norm_target) that a recursive delete must never hit.
DANGER_TARGETS=" / ~ . .. * /bin /boot /dev /etc /home /lib /opt /root /sbin /usr /var /Users /System /Applications "
# Commands that may name a secret file without exposing its content.
# scp, sftp and docker cp send files elsewhere: they are checked, not listed here.
SECRET_SAFE=" ls stat test [ touch rm chmod chown mkdir mv echo printf file wc find tee ssh ssh-add ssh-keygen "
CWD="$(pwd -P 2>/dev/null || pwd)"

ask_reason=""
# Set by check_segment for check_command: the program it found, whether that program runs the
# script it gets on stdin, and whether it runs the text of the substitution that follows.
SEG_PROG=""; SEG_RUNS_STDIN=""; SEG_RUNS_NEXT=""
# PowerShell: what the segment before a pipe lists (Get-ChildItem C:\ | Remove-Item), as rm arguments.
LISTED=()

# norm_target <path>: canonical form for comparison with DANGER_TARGETS.
norm_target() {
  local a="$1" prev="" slash=/ # a variable: bash 3.2 (macOS) keeps the \ of an escaped / in the result
  case "$a" in \$HOME|\$HOME/*) a="~${a#\$HOME}" ;; \$PWD|\$PWD/*) a=".${a#\$PWD}" ;; esac
  while [ "$a" != "$prev" ]; do
    prev="$a"
    a="${a//\/\//$slash}"; a="${a//\/.\//$slash}"
    case "$a" in */.) a="${a%/.}" ;; */\*) a="${a%/\*}" ;; ?*/) a="${a%/}" ;; esac
    [ -z "$a" ] && a="/"
  done
  case "$a" in "$HOME") a="~" ;; "$HOME"/*) [ "${a#"$HOME"/}" = "*" ] && a="~" ;; esac
  [ "$a" = "$CWD" ] && a="."
  printf '%s' "$a"
}

is_danger() {
  case "$DANGER_TARGETS" in *" $1 "*) return 0 ;; esac
  case "$1" in */..) return 0 ;; esac # ../.., or any path that climbs back to a parent
  [ -z "$POWERSHELL" ] && return 1
  to_lower "$1"
  case "$LOWERED" in
    [a-z]:|[a-z]:/windows|[a-z]:/users|[a-z]:/program*files*|\$env:userprofile|\$env:homepath|\$env:systemroot|\$env:systemdrive|\$home) return 0 ;;
    [a-z]:/users/*/*) return 1 ;;
    [a-z]:/users/*) return 0 ;;
  esac
  return 1
}

# to_lower <text>: sets LOWERED to the text in lowercase, without starting a process (PowerShell
# needs it for each command) nor ${x,,}, which bash 3.2 on macOS lacks.
to_lower() {
  local up=ABCDEFGHIJKLMNOPQRSTUVWXYZ low=abcdefghijklmnopqrstuvwxyz i
  LOWERED="$1"
  case "$1" in *[[:upper:]]*) ;; *) return 0 ;; esac
  for ((i=0; i<26; i++)); do LOWERED="${LOWERED//${up:i:1}/${low:i:1}}"; done
}

check_rm() { # args after rm
  local recursive="" a n
  local targets=()
  for a in "$@"; do
    if [ -n "$POWERSHELL" ]; then
      case "$a" in /[sS]) recursive=1; continue ;; -*[pP]ath:?*) a="${a#*:}" ;; esac # cmd's rd /s, -Path:C:\
    fi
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

# check_find_exec <args>: checks the commands find runs (-exec, -ok...), with {} standing for the
# secret file that -name or -path selects, if any.
check_find_exec() {
  local w prev="" before="" secret="{}" run=()
  for w in "$@"; do
    case "$prev" in -name|-iname|-path|-ipath|-wholename|-iwholename)
      case "$before" in !|-not) ;; *) is_secret_path "${w//\*/}" && secret="${w//\*/}" ;; esac ;;
    esac
    before="$prev"; prev="$w"
  done
  while [ $# -gt 0 ]; do
    case "$1" in
      -exec|-execdir|-ok|-okdir)
        shift; run=()
        while [ $# -gt 0 ] && [ "$1" != ";" ] && [ "$1" != "+" ]; do run+=("${1//\{\}/$secret}"); shift; done
        [ ${#run[@]} -gt 0 ] && check_secret_args "${run[0]##*/}" "${run[@]:1}" ;;
      *) shift ;;
    esac
  done
}

check_find() { # args after find
  local w n filtered="" deleting=""
  check_find_exec "$@"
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
    add|stage) check_git_add ${rest[@]+"${rest[@]}"} ;;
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
    clean) for a in ${rest[@]+"${rest[@]}"}; do [[ "$a" =~ ^(--force$|-[a-zA-Z]*f) ]] && ask_reason="O2 guard: git clean -f deletes untracked files. Confirm it is intended."; done ;;
    stash) case "${rest[0]:-}" in drop|clear) ask_reason="O2 guard: git stash ${rest[0]} deletes stashed work for good. Confirm it is intended." ;; esac ;;
    branch)
      local del="" forced=""
      for a in ${rest[@]+"${rest[@]}"}; do
        case "$a" in --delete) del=1 ;; --force) forced=1 ;; --*) ;; -*D*) del=1; forced=1 ;; -*) [[ "$a" == *d* ]] && del=1; [[ "$a" == *f* ]] && forced=1 ;; esac
      done
      [ -n "$del" ] && [ -n "$forced" ] && ask_reason="O2 guard: git branch -D deletes a branch even if unmerged. Confirm it is intended." ;;
    checkout|restore|switch)
      local saw_dd="" dot="" staged="" worktree=""
      for a in ${rest[@]+"${rest[@]}"}; do
        [ "$a" = "--" ] && { saw_dd=1; continue; }
        # -f, alone or in a group, but not in a branch name glued to -b or -c
        if [ "$sub" != "restore" ] && [ -z "$saw_dd" ] && [[ "$a" =~ ^(--force|--discard-changes|-[^-bBcC]*f.*)$ ]]; then
          ask_reason="O2 guard: git $sub $a discards uncommitted changes. Confirm it is intended."
        fi
        case "$a" in .) dot=1 ;; --staged) staged=1 ;; --worktree) worktree=1 ;; --*) ;; -*) [[ "$a" == *S* ]] && staged=1; [[ "$a" == *W* ]] && worktree=1 ;; esac
      done
      # restore --staged alone only unstages
      [ "$sub" = "restore" ] && [ -n "$staged" ] && [ -z "$worktree" ] && dot=""
      [ -n "$dot" ] && [ "$sub" != "switch" ] && ask_reason="O2 guard: this discards all uncommitted changes. Confirm it is intended." ;;
  esac
}

# check_git_add <args>: asks when a secret file would be staged, named directly or found by git
# among the untracked files that `git add .`, -A or a folder would take.
check_git_add() {
  local a f all="" standard="--exclude-standard" paths=()
  for a in "$@"; do
    case "$a" in
      -n|--dry-run|-u|--update) return 0 ;;
      -A|--all) all=1 ;;
      --force) standard="" ;;
      --*) ;;
      -*) [[ "$a" == *f* ]] && standard=""; [[ "$a" == *A* ]] && all=1 ;;
      *) paths+=("$a"); is_secret_path "$a" && { ask_add "$a"; return 0; } ;;
    esac
  done
  [ ${#paths[@]} -eq 0 ] && [ -z "$all" ] && return 0
  while IFS= read -r f; do
    [ -n "$f" ] && is_secret_path "$f" && { ask_add "$f"; return 0; }
  done <<< "$(git ls-files --others ${standard:+"$standard"} -- ${paths[@]+"${paths[@]}"} 2>/dev/null \
    | grep -iE '(^|/)(\.env[^/]*|\.netrc|\.pgpass|\.npmrc|\.pypirc|\.git-credentials|\.?credentials[^/]*|id_[a-z0-9]+|[^/]*service[-_]account[^/]*|[^/]*\.(pem|key|p12|pfx|keystore|jks|tfvars|tfvars\.json))$' | head -50)"
}
ask_add() { ask_reason="O2 guard: this stages ${1##*/}, which looks like a secret file. Add it to .gitignore, or confirm it holds no secret."; }

# check_destructive <prog> <args>: asks before well-known commands that delete remote or
# system data for good.
check_destructive() {
  local prog="$1" a prev="" what=""
  shift
  case "$prog" in
    gh)
      case "${1:-} ${2:-}" in "repo delete"|"release delete"|"secret delete"|"variable delete") what="gh $1 $2" ;; esac
      if [ "${1:-}" = "api" ]; then
        for a in "$@"; do
          case "$a" in -XDELETE|--method=DELETE) what="gh api DELETE" ;; DELETE) case "$prev" in -X|--method) what="gh api DELETE" ;; esac ;; esac
          prev="$a"
        done
      fi ;;
    mkfs|mkfs.*|wipefs|dropdb) what="$prog" ;;
    dd) for a in "$@"; do case "$a" in of=/dev/null|of=/dev/std*) ;; of=/dev/*) what="dd to a device" ;; esac; done ;;
    kubectl)
      case " $* " in *" --dry-run"*) ;; *" delete "*) what="kubectl delete" ;; esac ;;
    terraform|tofu)
      case " $* " in *" plan "*) ;; *" destroy "*|*" -destroy "*) what="$prog destroy" ;; esac ;;
    docker|podman)
      case "${1:-} ${2:-}" in "volume rm"|"volume prune"|"system prune") what="$prog $1 $2" ;; esac ;;
  esac
  [ -n "$what" ] && ask_reason="O2 guard: $what deletes data that can't be recovered. Confirm it is intended."
  return 0
}

# note_runs <prog> <args>: sets SEG_RUNS_STDIN and SEG_RUNS_NEXT (see their definition).
note_runs() {
  local prog="$1" a last="" script="" inline="" stdin=""
  shift
  for a in "$@"; do
    [ -n "$a" ] && last="$a"
    case "$a" in -) stdin=1 ;; --*|"<"*|"") ;; -*) [[ "$a" =~ ^-[a-z]*[cme]$ ]] && inline=1; [[ "$a" =~ ^-[a-z]*s$ ]] && stdin=1 ;; *) script=1 ;; esac
  done
  case "$prog" in
    bash|sh|zsh|dash|ksh)
      if [ -n "$stdin" ] || { [ -z "$script" ] && [[ ! "$last" =~ ^-[a-z]*c$ ]]; }; then SEG_RUNS_STDIN=1; fi
      if [ "$last" = "<" ] || [[ "$last" =~ ^-[a-z]*c$ ]]; then SEG_RUNS_NEXT=1; fi ;;
    python|python[23]*|node|perl|ruby)
      if [ -n "$stdin" ] || { [ -z "$script" ] && [ -z "$inline" ]; }; then SEG_RUNS_STDIN=1; fi ;;
    eval|source|.|iex|invoke-expression) SEG_RUNS_NEXT=1; case "$prog" in iex|invoke-expression) SEG_RUNS_STDIN=1 ;; esac ;;
  esac
}
is_download() { case "$1" in curl|wget|iwr|irm|invoke-webrequest|invoke-restmethod) return 0 ;; esac; return 1; }

# powershell_prog <name>: sets PS_PROG to the bash name of a PowerShell command, so the same checks apply.
powershell_prog() {
  to_lower "$1"; PS_PROG="${LOWERED%.exe}"
  case "$PS_PROG" in
    remove-item|ri|rm|rd|rmdir|del|erase) PS_PROG="rm" ;;
    copy-item|copy|cpi) PS_PROG="cp" ;;
    move-item|move|mi) PS_PROG="mv" ;;
    set-content|add-content|out-file|new-item|ni|test-path|get-childitem|gci|dir) PS_PROG="touch" ;; # names a file, prints none
    format-volume|clear-disk) PS_PROG="mkfs" ;;
  esac
}

# list_targets <args>: sets LISTED from the arguments of Get-ChildItem or Get-Item. A filtered
# listing counts as a deliberate choice of files, like find with -name.
list_targets() {
  local a skip="" recursive="" paths=()
  LISTED=()
  for a in "$@"; do
    [ -n "$skip" ] && { skip=""; continue; }
    to_lower "$a"
    case "$LOWERED" in
      -fi*|-i*|-e|-ex*) return 0 ;; # -Filter, -File, -Include, -Exclude
      -r*|-s|/s) recursive="-r" ;;
      -*path:?*) paths+=("${a#*:}") ;;
      -depth|-erroraction|-ea) skip=1 ;;
      -*) ;;
      *) paths+=("$a") ;;
    esac
  done
  [ ${#paths[@]} -eq 0 ] && paths=(.)
  LISTED=(${recursive:+"$recursive"} "${paths[@]}")
}

# check_powershell_text <command>: checks the text given to powershell -Command or cmd /c.
check_powershell_text() {
  local outer="$POWERSHELL" text="${1//\\//}"
  POWERSHELL=1; check_command "$text"; POWERSHELL="$outer"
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
      *" "*|*"	"*|*$'\004'*) # quoted text: a command string after -c/--run/-S or for watch, else a message or pattern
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

# split_command: one segment per line. Splits on ; & | ( ), newlines and backticks outside quotes,
# on standalone { and } (command groups, not brace expansion), and inside $( ) and backticks even
# in double quotes. ${VAR} becomes $VAR first. A segment that reads the previous one through a pipe
# starts with \002, one opened by ( with \003. A newline inside quotes becomes \004.
# Text that does not run is left out: comments, and heredoc bodies except their $( ) and backticks.
# A body is split as commands when the command also names a shell (bash <<EOF, bash script.sh).
# If a quote or heredoc is still open at the end, the text was misread: every line is then split.
# st is the stack of what is open: N top level, P parenthesis, B backtick, S D A quotes ('' "" $\047),
# H heredoc body.
split_command() {
  printf '%s\n' "$1" | sed -E 's/\$\{([A-Za-z_][A-Za-z0-9_]*)\}/$\1/g' | awk -v loose="$POWERSHELL" -v ps="$POWERSHELL" '
    function heredoc(rest,   d) { # queues the heredoc that starts rest; returns the length of <<EOF
      if (!match(rest, /^<<-?[ \t]*(\\?[A-Za-z_][A-Za-z0-9_.-]*|\047[^\047]+\047|"[^"]+")/)) return 0
      d = substr(rest, 1, RLENGTH); tabs[++last] = (d ~ /^<<-/); sub(/^<<-?[ \t]*/, "", d)
      raw[last] = (d ~ /^[\\\047"]/); gsub(/[\\\047"]/, "", d); delim[last] = d
      return RLENGTH
    }
    function in_backtick(   k) { for (k = t; k > 0; k--) if (st[k] == "B") return k; return 0 }
    function split_line(line,   n, i, c, p, nx, s, k, out, was_joined) {
      if (st[t] == "H") {
        s = line; if (tabs[cur]) sub(/^\t+/, "", s)
        if (s == delim[cur]) { if (cur < last) cur++; else t--; return "" }
        bodies[++nbodies] = line
        if (raw[cur]) return ""
      } else if (line ~ /(^|[^A-Za-z0-9_.-])(bash|sh|zsh|dash|ksh|source|eval|ssh|su|sudo)([^A-Za-z0-9_-]|$)|(^|[;&|(])[ \t]*\.[ \t]|(^|[ \t;&|(])\.\//) shell = 1
      n = length(line); out = ""; was_joined = joined; joined = 0
      for (i = 1; i <= n; i++) {
        c = substr(line, i, 1); p = (i > 1) ? substr(line, i - 1, 1) : " "; nx = (i < n) ? substr(line, i + 1, 1) : " "
        s = st[t]
        if (s == "S") { if (c == "\047") t--; out = out c; continue }
        if (c == "\\") { if (i == n && s != "A") joined = 1; else if (s != "H") out = out c nx; i++; continue } # \ at the end joins lines
        if (s == "A") { if (c == "\047") t--; out = out c; continue }
        if (c == "`") { k = in_backtick(); has_sub[t] = 1; if (k) t = k - 1; else st[++t] = "B"; out = out "\n"; continue }
        if (s == "D" || s == "H") {
          if (c == "$" && nx == "(") { has_sub[t] = 1; st[++t] = "P"; out = out "\n\003"; i++; continue }
          if (s == "H") continue
          if (c == "\"") t--
          out = out c; continue
        }
        if (c == "\047") { st[++t] = (p == "$") ? "A" : "S"; out = out c; continue }
        if (c == "\"") { st[++t] = "D"; has_sub[t] = 0; out = out c; continue }
        if (!loose && c == "#" && (i == 1 ? !was_joined : p ~ /[ \t;&|(]/)) break
        if (!loose && c == "<" && nx == "<") {
          if (substr(line, i + 2, 1) == "<") k = 3; else k = heredoc(substr(line, i))
          if (k) { out = out substr(line, i, k); i += k - 1; continue }
        }
        if (c == "|" && nx != "|" && p != "|" && p != ">") { out = out "\n\002"; if (nx == "&") i++; continue }
        if (c == "(") { st[++t] = "P"; out = out "\n\003"; continue }
        if (c == ")") { if (s == "P") t--; out = out "\n"; continue }
        if (c == ";" || c == "&" || c == "|") { out = out "\n"; continue }
        if (ps && ((c == "{" && p != "$") || c == "}")) { out = out "\n"; continue } # a script block needs no spaces
        if ((c == "{" || c == "}") && (p ~ /[ \t;]/) && (nx ~ /[ \t;]/)) { out = out "\n"; continue }
        out = out c
      }
      if (joined) return out
      s = st[t]
      if (cur < last && s ~ /[NPB]/) { st[++t] = "H"; cur++ }
      # after a substitution, the rest of a quoted text may be a command line (bash -c "cd $(x)..."): split it
      return out ((!loose && (s ~ /[SA]/ || (s == "D" && !has_sub[t]))) ? "\004" : "\n")
    }
    function split_lines(lines, count,   k, n) {
      t = 1; st[1] = "N"; cur = last = joined = 0
      for (k = 1; k <= count; k++) result[k] = split_line(lines[k])
      if (st[t] != "N" && !loose) { loose = 1; nbodies = 0; split_lines(lines, count); loose = 0; return }
      for (k = 1; k <= count; k++) printf "%s", result[k]
      print ""
    }
    { input[NR] = $0 }
    END {
      split_lines(input, NR)
      while (shell && nbodies) { # a body can hold a heredoc of its own
        count = nbodies; nbodies = 0
        for (k = 1; k <= count; k++) input[k] = bodies[k]
        split_lines(input, count)
      }
    }'
}

check_command() {
  local line link="" prev_runs="" download="" outer="$SEG_PROG" words=()
  while IFS= read -r line; do
    case "$line" in w*) words+=("${line#w}"); continue ;; esac
    # an "s" line: the words of the segment before it are complete
    if [ ${#words[@]} -gt 0 ]; then
      SEG_PROG=""; SEG_RUNS_STDIN=""; SEG_RUNS_NEXT=""
      [ "$link" = "pipe" ] || LISTED=()
      check_segment "${words[@]}"
      if { [ -n "$download" ] && [ -n "$SEG_RUNS_STDIN" ]; } || { [ "$link" = "sub" ] && [ -n "$prev_runs" ] && is_download "$SEG_PROG"; }; then
        ask_reason="O2 guard: this runs a downloaded script without reading it. Download it to a file and read it first, or confirm."
      fi
      is_download "$SEG_PROG" && download=1
      prev_runs="$SEG_RUNS_NEXT"
      words=()
    fi
    link=""
    case "$line" in s$'\002') link=pipe ;; s$'\003') link=sub ;; esac
    [ "$link" = "pipe" ] || download=""
  done <<< "$(split_command "${1//$'\004'/$'\n'}" | split_words; echo s)"
  SEG_PROG="$outer"; SEG_RUNS_STDIN=""; SEG_RUNS_NEXT=""
}

# split_words: reads the segments of split_command and prints, for each, a line with "s" and its
# \002 or \003 mark, then its words, one per line after a "w", with quotes and backslashes removed.
# A quoted string stays one word, spaces included. One awk for all segments: a process per
# segment made long commands outlast the hook's timeout.
split_words() {
  awk '
    {
      mark = substr($0, 1, 1); line = $0
      if (mark == "\002" || mark == "\003") line = substr($0, 2); else mark = ""
      print "s" mark
      n = length(line); w = ""; inw = 0; sq = 0; dq = 0
      for (i = 1; i <= n; i++) {
        c = substr(line, i, 1); nx = substr(line, i + 1, 1)
        if (sq) { if (c == "\047") sq = 0; else w = w c; continue }
        if (dq) {
          if (c == "\"") dq = 0
          else if (c == "\\" && nx ~ /[$`"\\]/) { i++; w = w substr(line, i, 1) }
          else w = w c
          continue
        }
        if (c == " " || c == "\t") { if (inw) { print "w" w; w = ""; inw = 0 }; continue }
        inw = 1
        if (c == "\047") sq = 1
        else if (c == "\"") dq = 1
        else if (c == "\\") { if (i < n) { i++; w = w substr(line, i, 1) } }
        else w = w c
      }
      if (inw) print "w" w
    }'
}

check_segment() { # the words of one simple command
  local words=("$@") w wrap="" vopts
  [ $# -eq 1 ] && [ -z "$1" ] && return 0
  # skip shell keywords, env assignments and wrappers (with the values of their options)
  while [ ${#words[@]} -gt 0 ]; do
    w="${words[0]}"
    case "$w" in
      if|then|elif|else|while|until|do|!|"{") words=("${words[@]:1}") ;;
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
  case "${words[0]}" in *" "*|*$'\004'*) check_command "${words[0]}"; return ;; esac
  # $(<file) and a bare "< file" print the file, like cat
  case "${words[0]}" in
    "<") check_secret_args cat "${words[@]:1}"; return ;;
    "<"*) check_secret_args cat "${words[0]#<}" "${words[@]:1}"; return ;;
  esac
  local prog="${words[0]##*/}"
  if [ -n "$POWERSHELL" ]; then
    powershell_prog "$prog"; prog="$PS_PROG"
    [ "$prog" = "rm" ] && { check_rm "${words[@]:1}" ${LISTED[@]+"${LISTED[@]}"}; return; }
    case "$LOWERED" in get-childitem|gci|dir|ls|get-item|gi) list_targets "${words[@]:1}" ;; *) LISTED=() ;; esac
  fi
  SEG_PROG="$prog"
  check_destructive "$prog" "${words[@]:1}"
  case "$prog" in
    grep|egrep|fgrep|rg) check_recursive_grep "$prog" "${words[@]:1}" ;;
    bash|sh|zsh|dash|ksh)
      local i
      for ((i=1; i<${#words[@]}; i++)); do
        if [[ "${words[$i]}" =~ ^-[a-zA-Z]*c[a-zA-Z]*$ ]]; then
          i=$((i+1)); [ "${words[$i]:-}" = "--" ] && i=$((i+1))
          [ $i -lt ${#words[@]} ] && check_command "${words[$i]}"
          note_runs "$prog" "${words[@]:1}"; return
        fi
      done ;;
    powershell|powershell.exe|pwsh|pwsh.exe|cmd|cmd.exe)
      local j
      for ((j=1; j<${#words[@]}; j++)); do
        to_lower "${words[$j]}"
        case "$prog:$LOWERED" in
          cmd*:/c|cmd*:/k|cmd*://c|cmd*://k|p*:-c|p*:-co*) check_powershell_text "${words[*]:$((j+1))}"; return ;;
          p*:-f|p*:-fi*) break ;;
        esac
      done ;;
    eval) check_command "${words[*]:1}"; note_runs eval; return ;;
    rm) check_rm "${words[@]:1}" ;;
    find) check_find "${words[@]:1}" ;;
    git) check_git "${words[@]:1}" ;;
  esac
  check_secret_args "$prog" "${words[@]:1}"
  note_runs "$prog" "${words[@]:1}"
}

check_command "$cmd"
if [ -n "$POWERSHELL" ]; then # the .NET form of a download, whose parts the split separates
  to_lower "$cmd"
  case "$LOWERED" in *iex*downloadstring*|*invoke-expression*downloadstring*|*downloadstring*iex*|*downloadstring*invoke-expression*)
    ask_reason="O2 guard: this runs a downloaded script without reading it. Download it to a file and read it first, or confirm." ;;
  esac
fi

[ -n "$ask_reason" ] && decide ask "$ask_reason"
exit 0

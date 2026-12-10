#!/usr/bin/env bash
# O2 hook tests: feeds sample hook JSON to the guard scripts and checks each decision.
# Usage: tests/hooks.sh   (exit 0 = all pass)
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
S="$ROOT/hooks/scripts"
pass=0; fail=0

decision() { # script, json -> deny|ask|allow
  local out; out="$(printf '%s' "$2" | "$S/$1" 2>/dev/null)"
  local d; d="$(printf '%s' "$out" | jq -r '.hookSpecificOutput.permissionDecision // empty' 2>/dev/null)"
  echo "${d:-allow}"
}
check() { # expected, actual, label
  if [ "$1" = "$2" ]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL: $3 -> expected $1, got $2"; fi
}
bash_case() { check "$1" "$(decision guard-bash.sh "$(jq -nc --arg c "$2" '{tool_name:"Bash",tool_input:{command:$c}}')")" "bash: $2"; }
file_case() { check "$1" "$(decision guard-secrets.sh "$(jq -nc --arg p "$2" '{tool_name:"Read",tool_input:{file_path:$p}}')")" "file: $2"; }

# --- rm
bash_case deny  'rm -rf /'
bash_case deny  'rm -rf ~'
bash_case deny  'rm -rf ~/'
bash_case deny  'rm -rf $HOME'
bash_case deny  'rm -rf "$HOME"'
bash_case deny  'rm -rf ${HOME}'
bash_case deny  'rm -fr .'
bash_case deny  'rm -rf ./'
bash_case deny  'rm -rf ./*'
bash_case deny  'rm -rf *'
bash_case deny  'rm -rf ..'
bash_case deny  'rm -r -f /'
bash_case deny  'rm -rf build /'
bash_case deny  'rm -rf --no-preserve-root /'
bash_case deny  'cd /tmp && rm -rf /'
bash_case deny  'sudo rm -rf /'
bash_case allow 'rm -rf ./build'
bash_case allow 'rm -rf node_modules dist'
bash_case allow 'rm -f /tmp/foo.log'
bash_case allow 'rm -r src/old'
bash_case allow 'echo "rm -rf /"'
bash_case deny  'bash -c "rm -rf /"'
bash_case deny  'sh -c "git push -f origin main"'
bash_case deny  'timeout 5 rm -rf /'
bash_case deny  'eval rm -rf ~'
bash_case deny  'nice -n 10 rm -rf /'
bash_case allow 'bash -c "ls -la"'
bash_case allow 'rm -rf "$TMPDIR/x"'
bash_case allow 'find . -name x | xargs rm -rf'
# --- git push
bash_case deny  'git push --force origin main'
bash_case deny  'git push -f origin master'
bash_case deny  'git push origin +main'
bash_case deny  'git -C repo push --force origin main'
bash_case deny  'git push --force origin HEAD:refs/heads/main'
bash_case deny  'git push origin :main'
bash_case deny  'git push origin --delete master'
bash_case deny  'git push origin HEAD:main --force'
bash_case ask   'git push --force-with-lease origin main'
bash_case ask   'git push --force origin feature'
bash_case ask   'git push --force origin feature/main'
bash_case allow 'git push origin main'
bash_case allow 'git push -u origin feature && git log main'
# --- other destructive git
bash_case ask   'git reset --hard HEAD~1'
bash_case ask   'git clean -fd'
bash_case ask   'git branch -D old'
bash_case ask   'git checkout -- .'
bash_case ask   'git checkout .'
bash_case ask   'git restore .'
bash_case ask   'git push --mirror backup'
bash_case deny  'find / -delete'
bash_case deny  'find ~ -name x -delete'
bash_case allow 'find ./build -name "*.o" -delete'
bash_case allow 'git checkout main'
bash_case allow 'git reset HEAD file.txt'
bash_case allow 'git status'
# --- secrets via shell
bash_case deny  'cat .env'
bash_case deny  'less config/.env.production'
bash_case deny  'cat ~/.ssh/id_rsa'
bash_case allow 'cat .env.example'
bash_case allow 'cp .env.example .env'

# --- secret files
file_case deny  /p/.env
file_case deny  /p/.env.local
file_case deny  /p/cert.pem
file_case deny  /p/server.key
file_case deny  /home/u/.ssh/id_rsa
file_case deny  /home/u/.ssh/config
file_case deny  /home/u/.aws/credentials
file_case deny  /p/config/credentials.json
file_case allow /p/.env.example
file_case allow /p/.env.sample
file_case allow /home/u/.ssh/id_rsa.pub
file_case allow /p/src/secrets/index.ts
file_case allow /p/src/app.ts
check deny "$(decision guard-secrets.sh '{"tool_name":"NotebookEdit","tool_input":{"notebook_path":"/p/.env"}}')" "notebook .env"

# --- fail closed without jq (PATH without jq)
nojq="$(mktemp -d)"; for b in bash cat grep sed tr printf basename head; do p="$(command -v "$b")" && ln -s "$p" "$nojq/$b"; done
out="$(printf '{"tool_input":{"command":"rm -rf /"}}' | PATH="$nojq" "$S/guard-bash.sh" 2>/dev/null)"
case "$out" in *deny*) pass=$((pass+1));; *) fail=$((fail+1)); echo "FAIL: guard-bash without jq should deny rm -rf /";; esac
out="$(printf '{"tool_input":{"file_path":"/p/.env"}}' | PATH="$nojq" "$S/guard-secrets.sh" 2>/dev/null)"
case "$out" in *deny*) pass=$((pass+1));; *) fail=$((fail+1)); echo "FAIL: guard-secrets without jq should deny .env";; esac
out="$(printf '%s' '{"tool_input":{"command":"echo hi\nrm -rf /"}}' | PATH="$nojq" "$S/guard-bash.sh" 2>/dev/null)"
case "$out" in *deny*) pass=$((pass+1));; *) fail=$((fail+1)); echo "FAIL: guard-bash without jq should split on escaped newlines";; esac
out="$(printf '%s' '{"tool_input":{"file_path":"C:\\keys\\a.pem"}}' | "$S/guard-secrets.sh" 2>/dev/null)"
if printf '%s' "$out" | jq -e '.hookSpecificOutput.permissionDecision == "deny"' >/dev/null 2>&1; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL: deny output must stay valid JSON with backslashes"; fi
rm -rf "$nojq"

echo "hooks: $pass passed, $fail failed"
[ "$fail" -eq 0 ]

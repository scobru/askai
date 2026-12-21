#!/usr/bin/env bash
# Test senza rete: curl viene sostituito da un finto.
set -euo pipefail
cd "$(dirname "$0")"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
cat >"$T/curl" <<'FAKE'
#!/usr/bin/env bash
for a; do
  case "$a" in
    */api/tags) echo '{"models":[{"name":"llama3.2:latest"},{"name":"qwen:7b"}]}'; exit ;;
    */models) echo '{"data":[{"id":"a/b:free"},{"id":"c/paid"}]}'; exit ;;
    */chat/completions) url=$a ;;
    @*) cat "${a#@}" >"$FAKE_LOG.auth" ;;
    '{'*) model=$(jq -r .model <<<"$a") ;;
  esac
done
echo "$url $model" >"$FAKE_LOG"
echo '{"choices":[{"message":{"content":"ls -la"}}]}'
FAKE
chmod +x "$T/curl"
export PATH="$T:$PATH" XDG_CONFIG_HOME="$T" FAKE_LOG="$T/log"
unset OPENROUTER_API_KEY

# ollama, secondo modello
printf '2\n\n2\n' | ./askai --setup 2>/dev/null
[ "$(./askai elenca file)" = "ls -la" ]
grep -qx 'http://localhost:11434/v1/chat/completions qwen:7b' "$T/log"

# openrouter, solo modelli free
printf '1\nsk-test\n2\n' | ./askai --setup 2>/dev/null
./askai x >/dev/null
grep -qx 'https://openrouter.ai/api/v1/chat/completions a/b:free' "$T/log"
grep -qx 'Authorization: Bearer sk-test' "$T/log.auth"
[ "$(stat -c %a "$T/askai/config")" = 600 ]

# senza config basta la variabile d'ambiente, come lo script originale
rm "$T/askai/config"
OPENROUTER_API_KEY=sk-env ./askai x >/dev/null
grep -q ' openrouter/free$' "$T/log"

echo OK

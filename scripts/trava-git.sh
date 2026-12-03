#!/usr/bin/env bash
# trava-git.sh: hook "PreToolUse" (Bash) do Claude Code.
#
# Segunda linha de defesa, local, pra quando o GitHub não protege a main
# (repo privado em plano grátis) e pra pegar o erro antes de chegar lá.
# Bloqueia (exit 2, motivo no stderr):
#   - push direto na main/master e qualquer force-push;
#   - --no-verify e disableAllHooks (pular trava);
#   - gh pr merge com --admin, ou com CI que não está verde;
#   - apagar proteção de branch ou ruleset pelo gh api.

set -uo pipefail
ENTRADA="$(cat)"

CMD="$(printf '%s' "$ENTRADA" | python3 -c '
import json, sys
try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit(0)
print((d.get("tool_input") or {}).get("command") or "")
' 2>/dev/null)"
CWD="$(printf '%s' "$ENTRADA" | python3 -c '
import json, sys
try:
    print(json.load(sys.stdin).get("cwd") or "")
except Exception:
    pass
' 2>/dev/null)"

[ -n "$CMD" ] || exit 0
[ -n "$CWD" ] && cd "$CWD" 2>/dev/null

nega() { echo "Bloqueado pela trava do fluxo: $1" >&2; exit 2; }

case "$CMD" in
  *--no-verify*)     nega "não pula verificação (--no-verify). Corrija o que está vermelho." ;;
  *disableAllHooks*) nega "não desliga os hooks do projeto." ;;
esac

# Opção global entre "git" e o subcomando (git -C pasta push, git -c x=y push, git --git-dir=… push)
# não pode esconder um push: tira ela antes de olhar. A pasta do -C é onde se lê a branch atual.
DIR_C="$(printf '%s\n' "$CMD" | grep -oE 'git[[:space:]]+-C[[:space:]]+[^[:space:];&|]+' | head -n1 | awk '{print $3}' | tr -d "\"'")"
DIR_C="${DIR_C/#\~/$HOME}"
CMD="$(printf '%s\n' "$CMD" | sed -E 's/git(([[:space:]]+-[Cc][[:space:]]+[^[:space:]]+)|([[:space:]]+--[a-z-]+(=[^[:space:]]+)?))+[[:space:]]+push/git push/g')"

if [[ "$CMD" =~ git[[:space:]]+push ]]; then
  # Só o trecho de cada "git push" até o próximo ; & | conta (evita pegar o -f de um "rm -f" antes).
  PUSHES="$(printf '%s\n' "$CMD" | grep -oE 'git[[:space:]]+push[^;&|]*' || true)"
  if [[ "$PUSHES" =~ (^|[[:space:]])(-f|--force|--force-with-lease|--force-if-includes)([[:space:]=]|$) ]] || \
     [[ "$PUSHES" =~ (^|[[:space:]])\+[^[:space:]]+ ]]; then
    nega "force-push não. Faça um commit novo em cima."
  fi
  if [[ "$CMD" =~ git[[:space:]]+push[^\;\&\|]*[[:space:]:](main|master)([[:space:]]|$) ]]; then
    nega "push direto na main não. Suba numa branch e abra PR."
  fi
  ATUAL="$(git ${DIR_C:+-C "$DIR_C"} rev-parse --abbrev-ref HEAD 2>/dev/null || true)"
  if [[ "$ATUAL" == "main" || "$ATUAL" == "master" ]] && \
     ! [[ "$CMD" =~ git[[:space:]]+push[^\;\&\|]*[[:space:]][^-[:space:]][^[:space:]]*[[:space:]]+[^-[:space:]] ]]; then
    nega "você está na $ATUAL: push daqui iria direto pra ela. Crie uma branch e abra PR."
  fi
fi

if [[ "$CMD" =~ gh[[:space:]]+pr[[:space:]]+merge ]]; then
  [[ "$CMD" =~ --admin ]] && nega "merge com --admin passa por cima da proteção."
  ALVO="$(printf '%s\n' "$CMD" | sed -nE 's/.*gh[[:space:]]+pr[[:space:]]+merge[[:space:]]+([^-[:space:]][^[:space:]]*).*/\1/p' | head -n1)"
  if command -v gh >/dev/null 2>&1; then
    if ! SAIDA="$(gh pr checks $ALVO 2>&1)"; then
      nega "o CI desse PR não está verde (ou ainda está rodando). Espere fechar verde.
$(printf '%s\n' "$SAIDA" | head -n 15)"
    fi
  fi
fi

if [[ "$CMD" =~ gh[[:space:]]+api ]] && [[ "$CMD" =~ (protection|rulesets) ]] && \
   [[ "$CMD" =~ (-X[[:space:]]*DELETE|--method[[:space:]=]*DELETE) ]]; then
  nega "não remove proteção de branch nem ruleset."
fi

exit 0

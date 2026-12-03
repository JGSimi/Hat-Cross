#!/usr/bin/env bash
# verifica-pronto.sh: hook "Stop" do Claude Code.
#
# Quando a sessão tenta encerrar, roda a verificação escrita no OBJETIVO.md
# (bloco ```verifica). Se alguma linha falhar, devolve exit 2 com o motivo e a
# sessão é obrigada a continuar. Troca "acho que acabou" por "provou que acabou".
#
# Não trava quando:
#   - não existe OBJETIVO.md, ou ele não tem bloco ```verifica, ou "Estado: pausado";
#   - nada mudou em relação à branch principal (sessão só conversou);
#   - esse mesmo estado exato do código já passou verde antes;
#   - a última mensagem da sessão tem a marca [PRECISA-DO-JOAO] (decisão que só ele toma);
#   - já bloqueou "Voltas máximas" vezes seguidas (padrão 3): aí libera e avisa,
#     pra sessão parar e reportar o que trava em vez de girar sem fim.
#
# Estado fica dentro do .git (não suja o repo). Funciona em worktree.

set -uo pipefail

ENTRADA="$(cat)"

campo() {
  if ! command -v python3 >/dev/null 2>&1; then
    # Sem python3: leitura simples (texto até a primeira aspa escapada basta aqui).
    printf '%s' "$ENTRADA" | tr '\n' ' ' | sed -nE "s/.*\"$1\"[[:space:]]*:[[:space:]]*(\"([^\"\\\\]*)|(true|false)).*/\2\3/p" | head -n1
    return
  fi
  printf '%s' "$ENTRADA" | python3 -c '
import json, sys
try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit(0)
v = d.get(sys.argv[1])
if isinstance(v, bool):
    print("true" if v else "false")
elif v is not None:
    print(v)
' "$1" 2>/dev/null
}

CWD="$(campo cwd)"
[ -n "$CWD" ] || CWD="${CLAUDE_PROJECT_DIR:-$PWD}"
SESSAO="$(campo session_id | tr -cd 'A-Za-z0-9_-')"
[ -n "$SESSAO" ] || SESSAO="sem-sessao"
CONTINUANDO="$(campo stop_hook_active)"
ULTIMA="$(campo last_assistant_message)"

cd "$CWD" 2>/dev/null || exit 0
RAIZ="$(git rev-parse --show-toplevel 2>/dev/null)" || exit 0
cd "$RAIZ" || exit 0

OBJ="OBJETIVO.md"
[ -f "$OBJ" ] || exit 0

# "Estado: pausado" desliga a trava sem apagar o objetivo.
if grep -qiE '^Estado:[[:space:]]*pausado' "$OBJ"; then exit 0; fi

# Sessão parou de propósito pra pedir decisão do João.
case "$ULTIMA" in *"[PRECISA-DO-JOAO]"*) exit 0 ;; esac

# Comandos do bloco ```verifica (ignora linha vazia e comentário).
COMANDOS="$(awk '
  /^```verifica[[:space:]]*$/ {dentro=1; next}
  dentro && /^```/ {dentro=0; next}
  dentro && $0 !~ /^[[:space:]]*(#|$)/ {print}
' "$OBJ")"
[ -n "$COMANDOS" ] || exit 0

MAX="$(grep -iE '^Voltas m.{1,2}ximas:' "$OBJ" | head -n1 | tr -cd '0-9')"
[ -n "$MAX" ] || MAX=3

GITDIR="$(git rev-parse --absolute-git-dir)"
EST="$GITDIR/verifica-pronto"
mkdir -p "$EST"
VOLTAS_ARQ="$EST/voltas-$SESSAO"

# Foto do código como está agora (inclui arquivo novo, respeita .gitignore).
TMPIDX="$(mktemp)"
cp "$GITDIR/index" "$TMPIDX" 2>/dev/null || true
FOTO="$(GIT_INDEX_FILE="$TMPIDX" git add -A >/dev/null 2>&1 && GIT_INDEX_FILE="$TMPIDX" git write-tree 2>/dev/null)"
rm -f "$TMPIDX"

# Branch principal: origin/HEAD, senão origin/main, origin/master, senão HEAD.
BASE=""
for ref in "$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null)" origin/main origin/master; do
  if [ -n "$ref" ] && git rev-parse --verify -q "$ref" >/dev/null 2>&1; then BASE="$ref"; break; fi
done
if [ -n "$BASE" ]; then
  MB="$(git merge-base HEAD "$BASE" 2>/dev/null || true)"
  if [ -n "$MB" ] && [ -n "$FOTO" ] && [ "$FOTO" = "$(git rev-parse "$MB^{tree}" 2>/dev/null)" ]; then
    exit 0   # nada mudou em relação à principal
  fi
fi

# Mesmo código já provado verde: não roda de novo.
if [ -n "$FOTO" ] && [ -f "$EST/verde" ] && [ "$(cat "$EST/verde")" = "$FOTO" ]; then
  rm -f "$VOLTAS_ARQ"
  exit 0
fi

# Turno novo (veio do João, não do próprio hook): zera a contagem de voltas.
[ "$CONTINUANDO" = "true" ] || rm -f "$VOLTAS_ARQ"

LOG="$EST/ultima.log"
: > "$LOG"
FALHOU=""
while IFS= read -r cmd; do
  printf '\n$ %s\n' "$cmd" >> "$LOG"
  if ! bash -c "$cmd" >> "$LOG" 2>&1; then
    FALHOU="$cmd"
    break
  fi
done <<< "$COMANDOS"

if [ -z "$FALHOU" ]; then
  [ -n "$FOTO" ] && printf '%s' "$FOTO" > "$EST/verde"
  rm -f "$VOLTAS_ARQ"
  exit 0
fi

VOLTAS=$(( $(cat "$VOLTAS_ARQ" 2>/dev/null || echo 0) + 1 ))

# Passou das voltas: segura uma última vez só pra sessão reportar (o systemMessage de um
# Stop com exit 0 só aparece pro usuário, o Claude não lê). Na volta seguinte, libera.
if [ "$VOLTAS" -gt "$(( MAX + 1 ))" ]; then
  rm -f "$VOLTAS_ARQ"
  exit 0
fi
if [ "$VOLTAS" -gt "$MAX" ]; then
  printf '%s' "$VOLTAS" > "$VOLTAS_ARQ"
  {
    echo "A verificação do OBJETIVO.md continua vermelha depois de $MAX voltas (falhou: $FALHOU)."
    echo "Pare de tentar consertar. Anote na issue o que trava e o que você tentou, diga isso na resposta e encerre: na próxima parada o hook libera."
  } >&2
  exit 2
fi

printf '%s' "$VOLTAS" > "$VOLTAS_ARQ"
{
  echo "Ainda não está pronto: a verificação do OBJETIVO.md falhou (volta $VOLTAS de $MAX)."
  echo "Comando que falhou: $FALHOU"
  echo "Últimas linhas da saída:"
  tail -n 40 "$LOG" | cut -c1-300
  echo
  echo "Corrija a causa (não o teste) e encerre de novo. Se o que falta é decisão do João, escreva [PRECISA-DO-JOAO] com a pergunta e a sua recomendação."
} >&2
exit 2

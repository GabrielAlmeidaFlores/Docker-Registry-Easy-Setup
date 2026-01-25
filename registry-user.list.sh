#!/bin/bash
set -e

# ==============================================================================
# Docker Registry Users Listing Script
#
# Uso:
#   ./registry-user.list.sh                # Lista usuários (um por linha)
#   ./registry-user.list.sh -c|--count     # Conta usuários
#   ./registry-user.list.sh -j|--json      # Saída em JSON
#   ./registry-user.list.sh -r|--raw       # Lista na ordem do arquivo (sem sort)
#   ./registry-user.list.sh -h|--help      # Ajuda
#
# Lógica:
#   Lê ./auth/htpasswd (ou AUTH_FILE, se definido) e extrai logins (antes do ':').
#   Ignora linhas vazias ou comentadas. Suporta saída ordenada, contagem e JSON.
#   Não altera o arquivo; apenas leitura segura.
# ==============================================================================

# Permite override pelo ambiente: AUTH_FILE=/caminho/personalizado ./registry-user.list.sh
AUTH_FILE="${AUTH_FILE:-./auth/htpasswd}"

usage() {
  echo "Uso: $0 [opções]"
  echo "  -c, --count   Mostrar apenas a contagem de usuários"
  echo "  -j, --json    Saída em JSON (array)"
  echo "  -r, --raw     Ordem do arquivo, sem sort/uniq"
  echo "  -h, --help    Mostrar esta ajuda"
}

MODE="plain"
while [ $# -gt 0 ]; do
  case "$1" in
    -c|--count) MODE="count" ;;
    -j|--json)  MODE="json"  ;;
    -r|--raw)   MODE="raw"   ;;
    -h|--help)  usage; exit 0 ;;
    *) echo "Erro: opção desconhecida '$1'"; usage; exit 1 ;;
  esac
  shift
done

if [ ! -f "$AUTH_FILE" ]; then
  echo "Erro: arquivo de autenticação não encontrado: $AUTH_FILE"
  echo "Dica: crie com ./registry-user.create.sh <usuario>"
  exit 1
fi

read_users_sorted() {
  awk -F: 'NF>=2 && $1 !~ /^\\s*#/ && $1 ~ /[^[:space:]]/ {print $1}' "$AUTH_FILE" | sort -u
}

read_users_raw() {
  awk -F: 'NF>=2 && $1 !~ /^\\s*#/ && $1 ~ /[^[:space:]]/ {print $1}' "$AUTH_FILE"
}

print_json() {
  local -a arr=("$@")
  local len=${#arr[@]}
  printf '['
  for i in "${!arr[@]}"; do
    printf '"%s"' "${arr[$i]}"
    if [ "$i" -lt $((len-1)) ]; then printf ','; fi
  done
  printf ']\n'
}

case "$MODE" in
  count)
    mapfile -t USERS < <(read_users_sorted)
    echo "${#USERS[@]}"
    ;;
  json)
    mapfile -t USERS < <(read_users_sorted)
    print_json "${USERS[@]}"
    ;;
  raw)
    read_users_raw
    ;;
  plain)
    read_users_sorted
    ;;
esac

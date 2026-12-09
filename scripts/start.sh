#!/usr/bin/env bash
# Sobe o Cassino em qualquer máquina com Docker (Linux, macOS, WSL, Git Bash).
# Idempotente: pode ser executado quantas vezes quiser. Não apaga volumes nem dados.
set -euo pipefail
cd "$(dirname "$0")/.."

command -v docker >/dev/null || { echo "Docker não encontrado. Instale o Docker (Desktop ou Engine) e o plugin Compose v2." >&2; exit 1; }
docker info >/dev/null 2>&1 || { echo "O Docker não está em execução. Inicie-o e tente de novo." >&2; exit 1; }

# 1) .env com senhas aleatórias, somente se ainda não existir.
if [ ! -f .env ]; then
  gen() { head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n'; }
  umask 077
  {
    echo "POSTGRES_PASSWORD=$(gen)"
    echo "API_PASSWORD=$(gen)"
    echo "WORKER_PASSWORD=$(gen)"
    echo "INSPECT_PASSWORD=$(gen)"
  } > .env
  echo "Criado .env com senhas aleatórias (fica só nesta máquina)."
fi
docker compose config --quiet

# 2) Banco primeiro (o init só roda em volume novo).
docker compose up -d --build --wait postgres
psql_() { docker compose exec -T postgres psql -X -U postgres -d cassino -v ON_ERROR_STOP=1 "$@"; }

# 3) O .env é a fonte da verdade das senhas dos papéis (corrige volumes criados com outro .env).
docker compose exec -T postgres sh -c 'psql -X -U postgres -d cassino -v ON_ERROR_STOP=1 -q \
  -v api="$API_PASSWORD" -v worker="$WORKER_PASSWORD" -v inspect="$INSPECT_PASSWORD"' <<'SQL'
ALTER ROLE cassino_api PASSWORD :'api';
ALTER ROLE cassino_worker PASSWORD :'worker';
ALTER ROLE cassino_inspect PASSWORD :'inspect';
SQL

# 4) Migrations 002..006, na ordem, registradas em schema_migration.
has_log=$(psql_ -Atqc "SELECT to_regclass('public.schema_migration') IS NOT NULL")
installed=""
[ "$has_log" = "t" ] && installed=$(psql_ -Atqc "SELECT name FROM schema_migration")
for f in infra/postgres/00[2-6]-*.sql; do
  name=$(basename "$f" .sql)
  if printf '%s\n' "$installed" | grep -qx "$name"; then continue; fi
  # A 002 só é registrada pela 003; se a tabela já existe, não repetir.
  if [ "$name" = "002-ingest" ] && [ "$(psql_ -Atqc "SELECT to_regclass('public.lottery_draw') IS NOT NULL")" = "t" ]; then continue; fi
  echo "Aplicando migration $name"
  psql_ -q -f - < "$f"
done

# 5) Restante da stack.
docker compose up -d --build --wait
docker compose ps
cat <<MSG

Pronto.
  Dashboard:   http://localhost:3000
  CloudBeaver: http://localhost:8978  (opcional, acesso ao banco)
MSG

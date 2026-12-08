#!/usr/bin/env bash
# ==============================================================================
# TASKFLOW - INSTALAÇÃO SEGURA DOS ALERTAS (W1-W5) EM PRODUÇÃO
# Aplica: release_20261101_producao/sql/08_task_warnings_completo.sql
#
# Garantias:
#   1. Backup completo (pg_dump .sql.gz) ANTES de qualquer alteração; aborta se falhar.
#   2. Trava de segurança: o script 08 usa DROP VIEW ... CASCADE. Antes de aplicar,
#      verifica se existe alguma view/regra FORA do conjunto recriado pelo script
#      que dependa dessas views. Se existir, ABORTA sem alterar nada.
#   3. Execução em transação única (--single-transaction, ON_ERROR_STOP=1):
#      qualquer erro desfaz tudo.
#   4. Registro idempotente em public.taskflow_applied_migrations.
#   5. Validação pós-aplicação executando a RPC.
#
# Uso (na raiz do repositório, no servidor de produção):
#   ./scripts/aplicar_alertas_producao.sh
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
SQL_FILE="$ROOT_DIR/release_20261101_producao/sql/08_task_warnings_completo.sql"
MIGRATION_NAME="08_task_warnings_completo.sql"
BACKUP_DIR="$ROOT_DIR/backups"
LOG_DIR="$ROOT_DIR/logs"

mkdir -p "$BACKUP_DIR" "$LOG_DIR"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
LOG_FILE="$LOG_DIR/alertas_prod_${TIMESTAMP}.log"
BACKUP_FILE="$BACKUP_DIR/taskflow_prod_backup_alertas_${TIMESTAMP}.sql.gz"

exec > >(tee -a "$LOG_FILE") 2>&1

echo "======================================================================="
echo "  TASKFLOW - INSTALAÇÃO DOS ALERTAS (W1-W5) EM PRODUÇÃO"
echo "  Data/Hora: $(date)"
echo "  Log: $LOG_FILE"
echo "======================================================================="

if [ ! -f "$SQL_FILE" ]; then
  echo "❌ Arquivo não encontrado: $SQL_FILE"
  exit 1
fi

DOCKER_CMD="docker"
if ! docker ps >/dev/null 2>&1; then
  if sudo -n docker ps >/dev/null 2>&1 || sudo docker ps >/dev/null 2>&1; then
    DOCKER_CMD="sudo docker"
  fi
fi

DB_CONTAINER=""
for cname in "supabase-db" "supabase_db_taskflow" "supabase-db-taskflow" "taskflow_db"; do
  if $DOCKER_CMD ps --format '{{.Names}}' 2>/dev/null | grep -wq "$cname"; then
    DB_CONTAINER="$cname"
    break
  fi
done
if [ -z "$DB_CONTAINER" ]; then
  DB_CONTAINER="$($DOCKER_CMD ps --format '{{.Names}}' 2>/dev/null | grep -E "supabase.*db|postgres" | head -n 1 || true)"
fi
if [ -z "$DB_CONTAINER" ]; then
  echo "❌ Nenhum contêiner PostgreSQL em execução foi encontrado."
  exit 1
fi
echo "✅ Contêiner PostgreSQL: $DB_CONTAINER (via $DOCKER_CMD)"

psql_exec() {
  $DOCKER_CMD exec -i "$DB_CONTAINER" psql -U postgres -d postgres "$@"
}

# ------------------------------------------------------------------------------
echo ""
echo "[1/5] Trava de segurança: dependências externas das views recriadas..."
DEPENDENCIAS_EXTERNAS="$(psql_exec -At <<'SQL'
WITH alvo AS (
  SELECT c.oid FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = 'public' AND c.relname IN (
    'tasks_conc_encerramento_sap',
    'v_conflict_execution_events', 'v_conflict_por_dia_executor',
    'v_conflict_execution_events_frota', 'v_conflict_por_dia_frota',
    'v_task_warnings_base'
  )
)
SELECT DISTINCT dn.nspname || '.' || dc.relname
FROM alvo a
JOIN pg_depend d ON d.refobjid = a.oid
JOIN pg_rewrite r ON r.oid = d.objid
JOIN pg_class dc ON dc.oid = r.ev_class
JOIN pg_namespace dn ON dn.oid = dc.relnamespace
WHERE dc.oid <> a.oid
  AND NOT (dn.nspname = 'public' AND dc.relname IN (
    'tasks_conc_encerramento_sap',
    'v_conflict_execution_events', 'v_conflict_por_dia_executor',
    'v_conflict_execution_events_frota', 'v_conflict_por_dia_frota',
    'v_task_warnings_base'
  ));
SQL
)"
if [ -n "$DEPENDENCIAS_EXTERNAS" ]; then
  echo "❌ ABORTADO: existem objetos que dependem das views e seriam apagados pelo CASCADE:"
  echo "$DEPENDENCIAS_EXTERNAS"
  echo "   Nenhuma alteração foi feita. Envie esta lista para análise."
  exit 1
fi
echo "✅ Nenhuma dependência externa. O CASCADE só afeta objetos recriados pelo script."

# ------------------------------------------------------------------------------
echo ""
echo "[2/5] Gerando backup completo do banco..."
$DOCKER_CMD exec "$DB_CONTAINER" pg_dump -U postgres -d postgres --no-owner --no-privileges | gzip > "$BACKUP_FILE"
if [ ! -s "$BACKUP_FILE" ]; then
  echo "❌ ERRO CRÍTICO: backup falhou ou está vazio. Abortando sem alterar o banco."
  exit 1
fi
echo "✅ Backup: $BACKUP_FILE ($(du -h "$BACKUP_FILE" | cut -f1))"

# ------------------------------------------------------------------------------
echo ""
echo "[3/5] Aplicando $MIGRATION_NAME em transação única..."
psql_exec -v ON_ERROR_STOP=1 <<'SQL'
CREATE TABLE IF NOT EXISTS public.taskflow_applied_migrations (
  filename text PRIMARY KEY,
  applied_at timestamptz NOT NULL DEFAULT now()
);
SQL
psql_exec -v ON_ERROR_STOP=1 --single-transaction < "$SQL_FILE"
echo "✅ Script aplicado."

# ------------------------------------------------------------------------------
echo ""
echo "[4/5] Registrando migração e recarregando schema do PostgREST..."
psql_exec -v ON_ERROR_STOP=1 -c "INSERT INTO public.taskflow_applied_migrations (filename) VALUES ('$MIGRATION_NAME') ON CONFLICT (filename) DO UPDATE SET applied_at = now();" < /dev/null
psql_exec -v ON_ERROR_STOP=1 -c "NOTIFY pgrst, 'reload schema';" < /dev/null
echo "✅ Registrado."

# ------------------------------------------------------------------------------
echo ""
echo "[5/5] Validação: executando a RPC com um usuário root..."
psql_exec -v ON_ERROR_STOP=1 <<'SQL'
\timing on
SELECT p.oid::regprocedure AS rpc, p.prosecdef AS security_definer, p.proconfig AS config
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'get_task_warnings_for_user';
SELECT count(*) AS total_alertas_usuario_root
FROM public.get_task_warnings_for_user(
  (SELECT id FROM public.usuarios WHERE is_root = true AND ativo IS NOT FALSE LIMIT 1)
);
SQL

echo ""
echo "======================================================================="
echo "  ✅ ALERTAS INSTALADOS EM PRODUÇÃO"
echo "  Backup: $BACKUP_FILE"
echo "  Log:    $LOG_FILE"
echo "  No app: recarregue a página (Ctrl+Shift+R). O cache de alertas expira em 2 min."
echo "======================================================================="

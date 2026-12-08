#!/usr/bin/env bash
# ==============================================================================
# TASKFLOW - DIAGNÓSTICO (SOMENTE LEITURA) DOS ALERTAS EM PRODUÇÃO
#
# Não altera nada no banco. Verifica se a RPC get_task_warnings_for_user e as
# views necessárias existem, quais permissões têm e executa a RPC em uma
# transação READ ONLY para um usuário informado, medindo o tempo.
#
# Uso:
#   ./scripts/diagnosticar_alertas_producao.sh usuario@empresa.com.br
# ==============================================================================

set -uo pipefail

EMAIL="${1:-}"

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
  echo "❌ Nenhum contêiner PostgreSQL encontrado."
  exit 1
fi

psql_ro() {
  $DOCKER_CMD exec -i "$DB_CONTAINER" psql -U postgres -d postgres -P pager=off "$@"
}

echo "======================================================================="
echo "  DIAGNÓSTICO DE ALERTAS (somente leitura) - contêiner: $DB_CONTAINER"
echo "======================================================================="

psql_ro <<'SQL'
\echo
\echo '[1] Assinaturas da RPC get_task_warnings_for_user (esperado: versão com (uuid), SECURITY DEFINER=t, statement_timeout=60s)'
SELECT p.oid::regprocedure AS assinatura, p.prosecdef AS security_definer, p.proconfig AS config
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'get_task_warnings_for_user';

\echo
\echo '[2] Permissão EXECUTE da RPC (esperado: anon e authenticated)'
SELECT DISTINCT grantee, privilege_type
FROM information_schema.routine_privileges
WHERE routine_schema = 'public' AND routine_name = 'get_task_warnings_for_user'
ORDER BY 1;

\echo
\echo '[3] Objetos necessários (esperado: todos = true)'
SELECT nome, to_regclass('public.' || nome) IS NOT NULL AS existe
FROM (VALUES
  ('v_task_warnings_base'),
  ('tasks_conc_encerramento_sap'),
  ('v_conflict_execution_events'),
  ('v_conflict_por_dia_executor'),
  ('v_conflict_execution_events_frota'),
  ('v_conflict_por_dia_frota')
) AS t(nome);

\echo
\echo '[4] Função auxiliar status_sistema_encerrado (esperado: 1 linha)'
SELECT p.oid::regprocedure FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'status_sistema_encerrado';

\echo
\echo '[5] Códigos de alerta presentes na view base (esperado: W1..W5)'
SELECT CASE WHEN to_regclass('public.v_task_warnings_base') IS NULL
            THEN 'VIEW AUSENTE' END AS situacao;
SQL

if psql_ro -At -c "SELECT to_regclass('public.v_task_warnings_base') IS NOT NULL;" < /dev/null | grep -q t; then
  psql_ro -c "SET statement_timeout='60s'; SELECT warning_code, count(*) FROM public.v_task_warnings_base GROUP BY 1 ORDER BY 1;" < /dev/null \
    || echo "⚠️  Erro ao consultar v_task_warnings_base (ver mensagem acima)."
fi

if [ -n "$EMAIL" ]; then
  echo ""
  echo "[6] Execução da RPC para $EMAIL (transação READ ONLY, com tempo)"
  psql_ro -v ON_ERROR_STOP=0 -v email="$EMAIL" <<'SQL'
\timing on
BEGIN READ ONLY;
SELECT id AS usuario_id, is_root FROM public.usuarios WHERE lower(email) = lower(:'email');
SELECT count(*) AS total_alertas
FROM public.get_task_warnings_for_user(
  (SELECT id FROM public.usuarios WHERE lower(email) = lower(:'email') LIMIT 1)
);
ROLLBACK;
SQL
else
  echo ""
  echo "ℹ️  Para testar a RPC com um usuário real, rode novamente informando o e-mail:"
  echo "    ./scripts/diagnosticar_alertas_producao.sh usuario@empresa.com.br"
fi

echo ""
echo "======================================================================="
echo "  Diagnóstico concluído. Nenhuma alteração foi feita no banco."
echo "======================================================================="

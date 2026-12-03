-- ==============================================================================
-- FIX: Permitir exclusão de atividades em public.tasks pelo frontend (anon)
-- ==============================================================================
-- Problema:
--   A função de trigger `fn_preservar_apoios_antes_delete_task()` (disparada
--   BEFORE DELETE ON public.tasks) foi criada sem `SECURITY DEFINER`.
--   Como as tabelas `public.tasks_apoios_vinculos` e
--   `public.tasks_apoios_solicitacoes` tiveram o acesso revogado para
--   `PUBLIC, anon, authenticated`, qualquer `DELETE FROM public.tasks` feito
--   pelo app Flutter (role `anon`) falhava com "permission denied for table
--   tasks_apoios_vinculos".
--
-- Solução:
--   Recriar `fn_preservar_apoios_antes_delete_task()` com `SECURITY DEFINER`
--   (mesmo padrão já adotado em `fn_monitorar_alteracao_task_apoio()`).
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.fn_preservar_apoios_antes_delete_task()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- 1. Desativar vínculos antes que a FK ON DELETE SET NULL anule a referência
  UPDATE public.tasks_apoios_vinculos
  SET
    ativo = FALSE,
    desativado_em = NOW(),
    motivo_desativacao = COALESCE(motivo_desativacao, 'Atividade vinculada excluída do sistema')
  WHERE ativo = TRUE
    AND (task_principal_id = OLD.id OR task_apoio_id = OLD.id);

  -- 2. Cancelar solicitações ainda abertas desta tarefa preservando o snapshot
  UPDATE public.tasks_apoios_solicitacoes
  SET
    status = 'CANCELADA',
    ativo = FALSE,
    cancelado_em = NOW(),
    motivo_cancelamento = COALESCE(motivo_cancelamento, 'Atividade solicitante excluída do sistema')
  WHERE task_solicitante_id = OLD.id
    AND status IN ('PENDENTE', 'EM_ANALISE', 'CONTRAPROPOSTA', 'ACEITA');

  RETURN OLD;
END;
$$;


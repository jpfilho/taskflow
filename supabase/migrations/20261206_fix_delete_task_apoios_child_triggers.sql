-- ==============================================================================
-- FIX: Tornar SECURITY DEFINER as trigger functions filhas de apoios operacionais
-- ==============================================================================
-- Problema:
--   Mesmo com `fn_preservar_apoios_antes_delete_task()` usando `SECURITY DEFINER`,
--   o `ON DELETE SET NULL` das FKs de `tasks_apoios_vinculos` e
--   `tasks_apoios_solicitacoes` dispara as triggers `fn_before_vinculo_apoio()`,
--   `fn_after_vinculo_apoio_hist()`, `fn_before_solicitacao_apoio()` e
--   `fn_after_solicitacao_apoio_hist()`, que ainda estavam como `SECURITY INVOKER`
--   e falhavam com `permission denied for table tasks_apoios_vinculos` quando
--   `DELETE FROM public.tasks` era executado pela role `anon`.
--
-- Solução:
--   Aplicar `SECURITY DEFINER` nessas 4 funções de trigger.
-- ==============================================================================

ALTER FUNCTION public.fn_before_vinculo_apoio() SECURITY DEFINER;
ALTER FUNCTION public.fn_after_vinculo_apoio_hist() SECURITY DEFINER;
ALTER FUNCTION public.fn_before_solicitacao_apoio() SECURITY DEFINER;
ALTER FUNCTION public.fn_after_solicitacao_apoio_hist() SECURITY DEFINER;

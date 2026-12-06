-- ==============================================================================
-- FIX: Índice em public.notas_sap(ordem) para evitar statement timeout (57014)
-- ==============================================================================
-- Problema:
--   Ao vincular múltiplas ordens a uma tarefa (`INSERT INTO tasks_ordens`), a
--   trigger `trigger_vincular_notas_ao_vincular_ordem` (`vincular_notas_automaticamente`)
--   e o `OrdemService.vincularOrdemATarefa` consultam `public.notas_sap WHERE ordem = ...`.
--   Sem índice em `notas_sap(ordem)`, cada vinculação fazia um Seq Scan completo
--   em 377k+ linhas, estourando `canceling statement due to statement timeout (57014)`.
--
-- Solução:
--   Criar índice B-Tree parcial em `public.notas_sap(ordem)` (`WHERE ordem IS NOT NULL`).
-- ==============================================================================

CREATE INDEX IF NOT EXISTS idx_notas_sap_ordem
  ON public.notas_sap (ordem)
  WHERE ordem IS NOT NULL;

import { SYNTHETIC_ACTIVITIES, SYNTHETIC_DATA_NOTICE } from '../data/syntheticActivities.js';
import type {
  AtividadeSintetica,
  ConsultarAtividadesInput,
  ResumoProgramacaoInput,
} from '../schemas/toolSchemas.js';

export interface ActivityFilterCriteria {
  data_inicial?: string;
  data_final?: string;
  segmento?: AtividadeSintetica['segmento'];
  equipe?: string;
  status?: AtividadeSintetica['status'];
  local?: string;
}

/**
 * Filtra atividades sinteticas de forma deterministica.
 * Regra de intersecao de periodos: atividade [data_inicio, data_fim] intercepta
 * a janela [data_inicial, data_final] quando data_fim >= data_inicial e data_inicio <= data_final.
 */
export function filterSyntheticActivities(
  criteria: ActivityFilterCriteria,
  dataset: readonly AtividadeSintetica[] = SYNTHETIC_ACTIVITIES,
): AtividadeSintetica[] {
  const equipeQuery = criteria.equipe?.trim().toLowerCase();
  const localQuery = criteria.local?.trim().toLowerCase();

  return dataset.filter((item) => {
    if (criteria.data_inicial && item.data_fim < criteria.data_inicial) {
      return false;
    }
    if (criteria.data_final && item.data_inicio > criteria.data_final) {
      return false;
    }
    if (criteria.segmento && item.segmento !== criteria.segmento) {
      return false;
    }
    if (criteria.status && item.status !== criteria.status) {
      return false;
    }
    if (equipeQuery && !item.equipe.toLowerCase().includes(equipeQuery)) {
      return false;
    }
    if (localQuery && !item.local.toLowerCase().includes(localQuery)) {
      return false;
    }
    return true;
  });
}

export function queryActivities(input: ConsultarAtividadesInput) {
  const filtered = filterSyntheticActivities(input).sort((a, b) =>
    a.data_inicio.localeCompare(b.data_inicio) || a.id.localeCompare(b.id),
  );

  const paged = filtered.slice(input.offset, input.offset + input.limite);

  return {
    dados_sinteticos: true as const,
    aviso_dados: SYNTHETIC_DATA_NOTICE,
    total_encontrado: filtered.length,
    limite_aplicado: input.limite,
    offset: input.offset,
    possui_mais: input.offset + paged.length < filtered.length,
    atividades: paged,
  };
}

/**
 * Calcula indicadores deterministicos sobre o mesmo conjunto de atividades
 * retornado por filterSyntheticActivities, garantindo consistencia matematica.
 */
export function summarizeSchedule(input: ResumoProgramacaoInput) {
  const filtered = filterSyntheticActivities(input);

  const atividadesPorStatus: Record<string, number> = {
    PROG: 0,
    ANDA: 0,
    CONC: 0,
    CANC: 0,
    RPGR: 0,
  };
  const atividadesPorSegmento: Record<string, number> = {
    SUBESTACAO: 0,
    LINHA_TRANSMISSAO: 0,
    OPERACAO: 0,
  };
  const atividadesPorEquipe: Record<string, number> = {};
  const horasPorStatus: Record<string, number> = {
    PROG: 0,
    ANDA: 0,
    CONC: 0,
    CANC: 0,
    RPGR: 0,
  };
  const periodoMap = new Map<string, { quantidade: number; horas_programadas: number }>();

  let horasTotal = 0;

  for (const item of filtered) {
    atividadesPorStatus[item.status] = (atividadesPorStatus[item.status] ?? 0) + 1;
    atividadesPorSegmento[item.segmento] = (atividadesPorSegmento[item.segmento] ?? 0) + 1;
    atividadesPorEquipe[item.equipe] = (atividadesPorEquipe[item.equipe] ?? 0) + 1;

    horasTotal += item.horas_programadas;
    horasPorStatus[item.status] = (horasPorStatus[item.status] ?? 0) + item.horas_programadas;

    const mes = item.data_inicio.slice(0, 7); // YYYY-MM
    const current = periodoMap.get(mes) ?? { quantidade: 0, horas_programadas: 0 };
    current.quantidade += 1;
    current.horas_programadas += item.horas_programadas;
    periodoMap.set(mes, current);
  }

  const distribuicaoPorPeriodo = Array.from(periodoMap.entries())
    .sort(([a], [b]) => a.localeCompare(b))
    .map(([mes, stats]) => ({
      mes,
      quantidade: stats.quantidade,
      horas_programadas: stats.horas_programadas,
    }));

  return {
    dados_sinteticos: true as const,
    aviso_dados: SYNTHETIC_DATA_NOTICE,
    filtros_aplicados: {
      data_inicial: input.data_inicial ?? null,
      data_final: input.data_final ?? null,
      segmento: input.segmento ?? null,
      equipe: input.equipe ?? null,
      local: input.local ?? null,
    },
    total_atividades: filtered.length,
    atividades_por_status: atividadesPorStatus,
    atividades_por_segmento: atividadesPorSegmento,
    atividades_por_equipe: atividadesPorEquipe,
    distribuicao_por_periodo: distribuicaoPorPeriodo,
    horas_programadas_total: horasTotal,
    horas_programadas_por_status: horasPorStatus,
  };
}

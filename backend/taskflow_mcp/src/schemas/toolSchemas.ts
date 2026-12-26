import { z } from 'zod';

export const StatusAtividadeEnum = z.enum(['PROG', 'ANDA', 'CONC', 'CANC', 'RPGR']);
export type StatusAtividade = z.infer<typeof StatusAtividadeEnum>;

export const SegmentoAtividadeEnum = z.enum([
  'SUBESTACAO',
  'LINHA_TRANSMISSAO',
  'OPERACAO',
]);
export type SegmentoAtividade = z.infer<typeof SegmentoAtividadeEnum>;

const isoDateRegex = /^\d{4}-\d{2}-\d{2}$/;
const isoDateSchema = z
  .string()
  .regex(isoDateRegex, 'Data deve estar no formato YYYY-MM-DD.')
  .refine((val) => !Number.isNaN(Date.parse(`${val}T00:00:00Z`)), 'Data calendarica invalida.');

// -----------------------------------------------------------------------------
// 1. verificar_conexao
// -----------------------------------------------------------------------------
export const VerificarConexaoInputSchema = z
  .object({
    echo: z.string().trim().min(1).max(100).optional(),
  })
  .strict();

export const VerificarConexaoOutputSchema = z.object({
  status: z.literal('ok'),
  servico: z.literal('taskflow-mcp-server'),
  versao: z.string(),
  ambiente: z.enum(['dev', 'test']),
  modo_dados: z.literal('synthetic'),
  dados_sinteticos: z.literal(true),
  aviso_dados: z.string(),
  data_hora_consulta: z.string(),
  echo: z.string().optional(),
});

// -----------------------------------------------------------------------------
// 2. consultar_atividades
// -----------------------------------------------------------------------------
export const ConsultarAtividadesInputSchema = z
  .object({
    data_inicial: isoDateSchema.optional(),
    data_final: isoDateSchema.optional(),
    segmento: SegmentoAtividadeEnum.optional(),
    equipe: z.string().trim().min(1).max(50).optional(),
    status: StatusAtividadeEnum.optional(),
    local: z.string().trim().min(1).max(80).optional(),
    limite: z.number().int().min(1).max(25).default(10),
    offset: z.number().int().min(0).max(500).default(0),
  })
  .strict()
  .refine(
    (data) => {
      if (data.data_inicial && data.data_final) {
        return data.data_inicial <= data.data_final;
      }
      return true;
    },
    {
      message: 'data_inicial deve ser menor ou igual a data_final.',
      path: ['data_inicial'],
    },
  );

export const AtividadeSinteticaSchema = z.object({
  id: z.string(),
  descricao: z.string(),
  data_inicio: z.string(),
  data_fim: z.string(),
  segmento: SegmentoAtividadeEnum,
  equipe: z.string(),
  local: z.string(),
  status: StatusAtividadeEnum,
  horas_programadas: z.number().nonnegative(),
});

export const ConsultarAtividadesOutputSchema = z.object({
  dados_sinteticos: z.literal(true),
  aviso_dados: z.string(),
  total_encontrado: z.number().int().nonnegative(),
  limite_aplicado: z.number().int().positive(),
  offset: z.number().int().nonnegative(),
  possui_mais: z.boolean(),
  atividades: z.array(AtividadeSinteticaSchema),
});

// -----------------------------------------------------------------------------
// 3. resumo_programacao
// -----------------------------------------------------------------------------
export const ResumoProgramacaoInputSchema = z
  .object({
    data_inicial: isoDateSchema.optional(),
    data_final: isoDateSchema.optional(),
    segmento: SegmentoAtividadeEnum.optional(),
    equipe: z.string().trim().min(1).max(50).optional(),
    local: z.string().trim().min(1).max(80).optional(),
  })
  .strict()
  .refine(
    (data) => {
      if (data.data_inicial && data.data_final) {
        return data.data_inicial <= data.data_final;
      }
      return true;
    },
    {
      message: 'data_inicial deve ser menor ou igual a data_final.',
      path: ['data_inicial'],
    },
  );

export const ResumoProgramacaoOutputSchema = z.object({
  dados_sinteticos: z.literal(true),
  aviso_dados: z.string(),
  filtros_aplicados: z.object({
    data_inicial: z.string().nullable(),
    data_final: z.string().nullable(),
    segmento: SegmentoAtividadeEnum.nullable(),
    equipe: z.string().nullable(),
    local: z.string().nullable(),
  }),
  total_atividades: z.number().int().nonnegative(),
  atividades_por_status: z.record(z.string(), z.number().int().nonnegative()),
  atividades_por_segmento: z.record(z.string(), z.number().int().nonnegative()),
  atividades_por_equipe: z.record(z.string(), z.number().int().nonnegative()),
  distribuicao_por_periodo: z.array(
    z.object({
      mes: z.string(),
      quantidade: z.number().int().nonnegative(),
      horas_programadas: z.number().nonnegative(),
    }),
  ),
  horas_programadas_total: z.number().nonnegative(),
  horas_programadas_por_status: z.record(z.string(), z.number().nonnegative()),
});

export type AtividadeSintetica = z.infer<typeof AtividadeSinteticaSchema>;
export type ConsultarAtividadesInput = z.infer<typeof ConsultarAtividadesInputSchema>;
export type ResumoProgramacaoInput = z.infer<typeof ResumoProgramacaoInputSchema>;

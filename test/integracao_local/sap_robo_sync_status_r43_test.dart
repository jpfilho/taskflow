import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/services/sap_robo_sync_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/common/sap_robo_sync_badge.dart';

String _formatExpectedCurto(DateTime utcDt) {
  final local = utcDt.toLocal();
  final dd = local.day.toString().padLeft(2, '0');
  final mm = local.month.toString().padLeft(2, '0');
  final hh = local.hour.toString().padLeft(2, '0');
  final min = local.minute.toString().padLeft(2, '0');
  return 'Atualizado em $dd/$mm às $hh:$min';
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
    SapRoboSyncService.limparCacheParaTestes();
  });

  group('R43 — Última atualização por tabela do robô Python SAP (robo_logs)', () {
    test(
      'mapeia os 6 códigos de relatório e mantém horários independentes por tabela',
      () async {
        expect(
          {
            for (final t in SapRoboTabela.values) t.tabela: t.codigoRelatorio,
          },
          equals({
            'notas_sap': 'RIQMEL20_APC',
            'ordens': 'RIAUFK20',
            'sis': 'RIWCWA02_APC',
            'ats': 'RIWCWW02',
            'horas_sap': 'RIAFRU20',
            'confirmacao_sap': 'ORDER',
          }),
        );

        final tsNotas = DateTime.utc(2026, 12, 15, 13, 10);
        final tsOrdens = DateTime.utc(2026, 12, 15, 18, 45);
        final tsSis = DateTime.utc(2026, 12, 15, 11, 5);
        final tsAts = DateTime.utc(2026, 12, 15, 14, 20);
        final tsHoras = DateTime.utc(2026, 12, 15, 9, 30);
        final tsConfirm = DateTime.utc(2026, 12, 15, 20, 0);

        final timestamps = {
          'RIQMEL20_APC': tsNotas,
          'RIAUFK20': tsOrdens,
          'RIWCWA02_APC': tsSis,
          'RIWCWW02': tsAts,
          'RIAFRU20': tsHoras,
          'ORDER': tsConfirm,
        };

        final service = SapRoboSyncService(
          queryLogs: ({
            required relatorio,
            status,
            mensagemIlike,
            statuses,
            required limit,
          }) async {
            final dt = timestamps[relatorio]!;
            if (status == 'ETAPA') {
              return [
                {
                  'created_at': dt.toIso8601String(),
                  'status': 'ETAPA',
                  'mensagem': 'Banco de dados Supabase atualizado com sucesso!',
                },
              ];
            }
            return [
              {
                'created_at': dt.add(const Duration(seconds: 2)).toIso8601String(),
                'status': 'CONCLUIDO',
                'mensagem': null,
              },
            ];
          },
        );

        final infoNotas =
            await service.obterUltimaAtualizacao(SapRoboTabela.notasSap);
        final infoOrdens =
            await service.obterUltimaAtualizacao(SapRoboTabela.ordens);
        final infoSis = await service.obterUltimaAtualizacao(SapRoboTabela.sis);
        final infoAts = await service.obterUltimaAtualizacao(SapRoboTabela.ats);
        final infoHoras =
            await service.obterUltimaAtualizacao(SapRoboTabela.horasSap);
        final infoConfirm =
            await service.obterUltimaAtualizacao(SapRoboTabela.confirmacoes);

        expect(infoNotas.atualizadoEm, tsNotas.toLocal());
        expect(infoOrdens.atualizadoEm, tsOrdens.toLocal());
        expect(infoSis.atualizadoEm, tsSis.toLocal());
        expect(infoAts.atualizadoEm, tsAts.toLocal());
        expect(infoHoras.atualizadoEm, tsHoras.toLocal());
        expect(infoConfirm.atualizadoEm, tsConfirm.toLocal());
        expect(infoNotas.confirmadoUpsertSupabase, isTrue);
        expect(infoOrdens.confirmadoUpsertSupabase, isTrue);

        // Atualizar apenas ordens não altera o horário de notas_sap
        final tsOrdensNovo = DateTime.utc(2026, 12, 15, 22, 15);
        timestamps['RIAUFK20'] = tsOrdensNovo;
        final infoOrdensAtualizado = await service.obterUltimaAtualizacao(
          SapRoboTabela.ordens,
          forceRefresh: true,
        );
        final infoNotasCache =
            await service.obterUltimaAtualizacao(SapRoboTabela.notasSap);
        expect(infoOrdensAtualizado.atualizadoEm, tsOrdensNovo.toLocal());
        expect(infoNotasCache.atualizadoEm, tsNotas.toLocal());
      },
    );

    test(
      'prioriza ETAPA de upsert confirmado sobre CONCLUIDO sem escrita, usa fallback quando não há ETAPA e detecta erro recente',
      () async {
        final tsEtapaReal = DateTime.utc(2026, 12, 15, 16, 0);
        final tsSemDados = DateTime.utc(2026, 12, 15, 17, 0);
        final tsErroMaisRecente = DateTime.utc(2026, 12, 15, 18, 0);

        final serviceComEtapa = SapRoboSyncService(
          queryLogs: ({
            required relatorio,
            status,
            mensagemIlike,
            statuses,
            required limit,
          }) async {
            if (status == 'ETAPA') {
              return [
                {
                  'created_at': tsEtapaReal.toIso8601String(),
                  'status': 'ETAPA',
                  'mensagem': 'Banco de dados Supabase atualizado com sucesso!',
                },
              ];
            }
            return [
              {
                'created_at': tsErroMaisRecente.toIso8601String(),
                'status': 'ERRO',
                'mensagem': 'Timeout ao consultar SP02',
              },
              {
                'created_at': tsSemDados.toIso8601String(),
                'status': 'CONCLUIDO',
                'mensagem': 'Sem dados para exportar: tabela vazia',
              },
            ];
          },
        );

        final info = await serviceComEtapa
            .obterUltimaAtualizacao(SapRoboTabela.notasSap);
        expect(info.atualizadoEm, tsEtapaReal.toLocal());
        expect(info.confirmadoUpsertSupabase, isTrue);
        expect(info.ultimoCicloComErro, isTrue);
        expect(info.ultimoStatusCiclo, 'ERRO');
        expect(info.ultimaMensagem, 'Timeout ao consultar SP02');

        // Fallback quando não existe ETAPA: ignora "Sem dados para exportar" se houver CONCLUIDO real
        final tsConcluidoReal = DateTime.utc(2026, 12, 15, 15, 0);
        final serviceFallback = SapRoboSyncService(
          queryLogs: ({
            required relatorio,
            status,
            mensagemIlike,
            statuses,
            required limit,
          }) async {
            if (status == 'ETAPA') return [];
            return [
              {
                'created_at': tsSemDados.toIso8601String(),
                'status': 'CONCLUIDO',
                'mensagem': 'Sem dados para exportar: spool vazio',
              },
              {
                'created_at': tsConcluidoReal.toIso8601String(),
                'status': 'CONCLUIDO',
                'mensagem': null,
              },
            ];
          },
        );

        final infoFallback = await serviceFallback
            .obterUltimaAtualizacao(SapRoboTabela.ordens);
        expect(infoFallback.atualizadoEm, tsConcluidoReal.toLocal());
        expect(infoFallback.confirmadoUpsertSupabase, isFalse);
        expect(infoFallback.ultimoCicloComErro, isFalse);
      },
    );

    test(
      'respeita cache TTL, forceRefresh e não envenena cache após falha de rede',
      () async {
        var chamadas = 0;
        var falhar = true;
        final tsSucesso = DateTime.utc(2026, 12, 15, 19, 30);

        final service = SapRoboSyncService(
          cacheTtl: const Duration(minutes: 5),
          queryLogs: ({
            required relatorio,
            status,
            mensagemIlike,
            statuses,
            required limit,
          }) async {
            chamadas++;
            if (falhar) {
              throw Exception('Falha simulada em robo_logs');
            }
            if (status == 'ETAPA') {
              return [
                {
                  'created_at': tsSucesso.toIso8601String(),
                  'status': 'ETAPA',
                  'mensagem': 'Banco de dados Supabase atualizado com sucesso!',
                },
              ];
            }
            return [
              {
                'created_at': tsSucesso.toIso8601String(),
                'status': 'CONCLUIDO',
                'mensagem': null,
              },
            ];
          },
        );

        final falha =
            await service.obterUltimaAtualizacao(SapRoboTabela.sis);
        expect(falha.consultaDisponivel, isFalse);
        expect(falha.atualizadoEm, isNull);
        expect(chamadas, 1);

        // Recupera na tentativa seguinte sem ficar preso em cache de erro
        falhar = false;
        final recuperado =
            await service.obterUltimaAtualizacao(SapRoboTabela.sis);
        expect(recuperado.consultaDisponivel, isTrue);
        expect(recuperado.atualizadoEm, tsSucesso.toLocal());
        final chamadasAposRecuperacao = chamadas;
        expect(chamadasAposRecuperacao, greaterThanOrEqualTo(3));

        // Dentro do TTL não consulta novamente
        await service.obterUltimaAtualizacao(SapRoboTabela.sis);
        expect(chamadas, chamadasAposRecuperacao);

        // forceRefresh consulta novamente
        await service.obterUltimaAtualizacao(
          SapRoboTabela.sis,
          forceRefresh: true,
        );
        expect(chamadas, greaterThan(chamadasAposRecuperacao));
      },
    );

    testWidgets(
      'SapRoboSyncBadge renderiza em Claro, Escuro e AXIA em 320px a 200% sem overflow, exibe sem registro/erro e oculta quando indisponível',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final tsAtual = DateTime.utc(2026, 12, 15, 19, 12);
        var modo = 'ok';
        var refreshTrigger = 0;

        final service = SapRoboSyncService(
          queryLogs: ({
            required relatorio,
            status,
            mensagemIlike,
            statuses,
            required limit,
          }) async {
            if (modo == 'falha') {
              throw Exception('Offline');
            }
            if (modo == 'vazio') {
              return [];
            }
            if (modo == 'erro_recente') {
              if (status == 'ETAPA') {
                return [
                  {
                    'created_at': tsAtual.toIso8601String(),
                    'status': 'ETAPA',
                    'mensagem': 'Banco de dados Supabase atualizado com sucesso!',
                  },
                ];
              }
              return [
                {
                  'created_at':
                      tsAtual.add(const Duration(minutes: 15)).toIso8601String(),
                  'status': 'ERRO',
                  'mensagem': 'Falha na extração SAP',
                },
              ];
            }
            if (status == 'ETAPA') {
              return [
                {
                  'created_at': tsAtual.toIso8601String(),
                  'status': 'ETAPA',
                  'mensagem': 'Banco de dados Supabase atualizado com sucesso!',
                },
              ];
            }
            return [
              {
                'created_at': tsAtual.toIso8601String(),
                'status': 'CONCLUIDO',
                'mensagem': null,
              },
            ];
          },
        );

        Widget buildHost({
          required ThemeData theme,
          required int trigger,
        }) {
          return MaterialApp(
            theme: theme,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2.0),
              ),
              child: Scaffold(
                body: Wrap(
                  children: [
                    SapRoboSyncBadge(
                      tabela: SapRoboTabela.notasSap,
                      service: service,
                      refreshTrigger: trigger,
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final esperado = _formatExpectedCurto(tsAtual);
        for (final entry in {
          AppTheme.light: TaskFlowTheme.light(),
          AppTheme.dark: TaskFlowTheme.dark(),
          AppTheme.axia: TaskFlowTheme.axia(),
        }.entries) {
          await ThemeService.saveTheme(entry.key);
          await tester.pumpWidget(
            buildHost(theme: entry.value, trigger: refreshTrigger),
          );
          await tester.pumpAndSettle();

          expect(find.text(esperado), findsOneWidget);
          expect(find.byIcon(Icons.update), findsOneWidget);
        }

        // Erro recente mantém o horário da tabela mas muda para ícone de alerta
        modo = 'erro_recente';
        await tester.tap(
          find.byKey(const ValueKey('sap_robo_sync_badge_notas_sap')),
        );
        await tester.pumpAndSettle();
        expect(find.text(esperado), findsOneWidget);
        expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);

        // Sem registros no banco (via incremento de refreshTrigger em didUpdateWidget)
        modo = 'vazio';
        refreshTrigger++;
        await tester.pumpWidget(
          buildHost(theme: TaskFlowTheme.light(), trigger: refreshTrigger),
        );
        await tester.pumpAndSettle();
        expect(find.text('Atualização SAP: sem registro'), findsOneWidget);

        // Consulta indisponível oculta discretamente o badge
        modo = 'falha';
        refreshTrigger++;
        await tester.pumpWidget(
          buildHost(theme: TaskFlowTheme.light(), trigger: refreshTrigger),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('sap_robo_sync_badge_notas_sap')),
          findsNothing,
        );
      },
    );
  });
}

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:convert' show latin1, utf8;
import 'dart:async';
import '../models/ordem.dart';
import '../services/auth_service_simples.dart';
import '../services/centro_trabalho_service.dart';
import '../services/nota_sap_service.dart';

class OrdemService {
  final SupabaseClient _supabase = Supabase.instance.client;
  final AuthServiceSimples _authService = AuthServiceSimples();
  final CentroTrabalhoService _centroTrabalhoService = CentroTrabalhoService();

  // Importar ordens do CSV
  Future<Map<String, dynamic>> importarOrdensDoCSV(String csvContent) async {
    try {
      final linhas = csvContent.split('\n');
      if (linhas.length < 5) {
        throw Exception('CSV inválido: menos de 5 linhas');
      }

      // Encontrar o cabeçalho (linha que contém "Ordem" e "InícioBase" ou "Fim-base")
      // O cabeçalho pode não estar na primeira linha
      int linhaCabecalho = -1;
      for (int i = 0; i < linhas.length; i++) {
        final linha = linhas[i].trim();
        // Procurar por "Ordem" e ("InícioBase" ou "InícioBase" ou "Fim-base")
        // Normalizar para buscar sem acentos também
        final linhaLower = linha.toLowerCase();
        if (linhaLower.contains('ordem') && 
            (linhaLower.contains('início') || linhaLower.contains('iniciobase') || linhaLower.contains('fim-base') || linhaLower.contains('fim base'))) {
          linhaCabecalho = i;
          print('📋 Cabeçalho encontrado na linha ${i + 1}: ${linha.substring(0, linha.length > 100 ? 100 : linha.length)}...');
          break;
        }
      }

      if (linhaCabecalho == -1) {
        throw Exception('Cabeçalho não encontrado no CSV. Procure por uma linha contendo "Ordem" e "InícioBase" ou "Fim-base"');
      }

      // Processar linhas de dados (após o separador do cabeçalho)
      // Pular linhas de separador (que começam com |---- ou contêm apenas traços)
      final ordens = <Ordem>[];
      int linhasProcessadas = 0;
      int linhasIgnoradas = 0;
      int duplicatas = 0;

      // Começar a processar após o cabeçalho, pulando linhas de separador
      int linhaInicioDados = linhaCabecalho + 1;
      while (linhaInicioDados < linhas.length) {
        final linha = linhas[linhaInicioDados].trim();
        // Se a linha não é um separador (não começa com |---- ou contém apenas traços e pipes)
        // E contém pipes (delimitadores)
        if (linha.isNotEmpty && 
            linha.contains('|') &&
            linha.replaceAll('|', '').replaceAll('-', '').replaceAll(' ', '').replaceAll('_', '').isNotEmpty) {
          break; // Encontrou a primeira linha de dados
        }
        linhaInicioDados++;
      }
      
      print('📋 Iniciando processamento de dados a partir da linha ${linhaInicioDados + 1}');

      for (int i = linhaInicioDados; i < linhas.length; i++) {
        final linha = linhas[i].trim();
        if (linha.isEmpty || linha.startsWith('-')) continue;

        try {
          final ordem = _parseLinhaCSV(linha);
          if (ordem != null && ordem.ordem.isNotEmpty) {
            try {
              // Verificar se a ordem já existe
              final existe = await _ordemExiste(ordem.ordem);
              if (existe) {
                duplicatas++;
                continue;
              }
              ordens.add(ordem);
              linhasProcessadas++;
            } catch (e) {
              print('⚠️ Erro ao verificar/processar ordem na linha ${i + 1}: $e');
              linhasIgnoradas++;
            }
          } else {
            linhasIgnoradas++;
          }
        } catch (e, stackTrace) {
          print('⚠️ Erro ao processar linha ${i + 1}: $e');
          print('   Stack trace: $stackTrace');
          linhasIgnoradas++;
          // Continuar processando as próximas linhas mesmo se uma falhar
        }
      }

      // Inserir ordens no banco
      if (ordens.isNotEmpty) {
        print('💾 Inserindo ${ordens.length} ordens no banco de dados...');
        try {
          // Testar conexão com o banco antes de inserir
          try {
            await _supabase
                .from('ordens')
                .select('id')
                .limit(1);
            print('✅ Conexão com banco de dados OK');
          } catch (e) {
            print('❌ Erro ao testar conexão com banco: $e');
            throw Exception('Erro de conexão com banco de dados: $e');
          }
          
          await _inserirOrdens(ordens);
          print('✅ ${ordens.length} ordens inseridas com sucesso!');
        } catch (e, stackTrace) {
          print('❌ Erro ao inserir ordens no banco: $e');
          print('   Stack trace: $stackTrace');
          throw Exception('Erro ao inserir ordens no banco de dados: $e');
        }
      } else {
        print('⚠️ Nenhuma ordem válida para inserir');
      }

      print('📊 Resumo da importação:');
      print('   - Linhas processadas: $linhasProcessadas');
      print('   - Ordens importadas: ${ordens.length}');
      print('   - Duplicatas ignoradas: $duplicatas');
      print('   - Linhas ignoradas: $linhasIgnoradas');

      return {
        'sucesso': true,
        'total': linhasProcessadas,
        'duplicatas': duplicatas,
        'ignoradas': linhasIgnoradas,
        'importadas': ordens.length,
      };
    } catch (e) {
      print('❌ Erro ao importar CSV: $e');
      return {
        'sucesso': false,
        'erro': e.toString(),
      };
    }
  }

  // Obter centros de trabalho permitidos para o usuário (mesma regra das notas)
  Future<List<String>> _obterCentrosTrabalhoUsuario() async {
    try {
      final usuario = _authService.currentUser;
      // Root ou sem usuário: sem filtro por centro
      if (usuario == null || usuario.isRoot) return [];
      if (!usuario.temPerfilConfigurado()) return [];

      final todosCentros = await _centroTrabalhoService.getAllCentrosTrabalho();
      final centrosPermitidos = todosCentros.where((centro) {
        final okRegional = usuario.regionalIds.isEmpty || usuario.regionalIds.contains(centro.regionalId);
        final okDivisao = usuario.divisaoIds.isEmpty || usuario.divisaoIds.contains(centro.divisaoId);
        final okSegmento = usuario.segmentoIds.isEmpty || usuario.segmentoIds.contains(centro.segmentoId);
        return okRegional && okDivisao && okSegmento;
      }).toList();

      return centrosPermitidos
          .map((c) => c.centroTrabalho.trim())
          .where((c) => c.isNotEmpty)
          .toList();
    } catch (e) {
      print('⚠️ Erro ao obter centros de trabalho do usuário: $e');
      return [];
    }
  }

  // Parse de uma linha do CSV
  Ordem? _parseLinhaCSV(String linha) {
    try {
      // Ignorar linhas que são claramente separadores ou cabeçalhos
      if (linha.trim().isEmpty || 
          linha.replaceAll('|', '').replaceAll('-', '').replaceAll(' ', '').replaceAll('_', '').isEmpty ||
          linha.toLowerCase().contains('ordem') && linha.toLowerCase().contains('início')) {
        return null;
      }

      // O CSV usa pipes (|) como delimitadores
      // Formato: | Ordem | InícioBase | Fim-base | Tp. | Status do sistema | ...
      final partes = linha.split('|');
      if (partes.length < 13) {
        print('⚠️ Linha com número insuficiente de colunas: ${partes.length} (esperado: 13+)');
        return null;
      }

      // Remover espaços e limpar
      final valores = partes.map((p) {
        String trimmed = p.trim();
        // Garantir que a string está em UTF-8 válido
        if (trimmed.contains('')) {
          try {
            final bytes = latin1.encode(trimmed);
            trimmed = utf8.decode(bytes, allowMalformed: true);
          } catch (e) {
            // Se falhar, manter o original
          }
        }
        return trimmed;
      }).toList();

      // Validar que pelo menos a ordem não está vazia
      if (valores.length < 2 || valores[1].isEmpty) {
        print('⚠️ Linha sem número de ordem');
        return null;
      }

      // Criar objeto Ordem a partir dos valores parseados
      try {
        return Ordem.fromCSVParts(valores);
      } catch (e) {
        print('⚠️ Erro ao criar objeto Ordem: $e');
        print('   Linha: ${linha.substring(0, linha.length > 200 ? 200 : linha.length)}...');
        return null;
      }
    } catch (e) {
      print('⚠️ Erro ao parsear linha CSV: $e');
      return null;
    }
  }

  // Verificar se uma ordem já existe
  Future<bool> _ordemExiste(String ordem) async {
    try {
      if (ordem.isEmpty) return false;
      final response = await _supabase
          .from('ordens')
          .select('id')
          .eq('ordem', ordem)
          .limit(1)
          .maybeSingle();
      return response != null;
    } catch (e) {
      print('⚠️ Erro ao verificar se ordem existe: $e');
      // Em caso de erro, assumir que não existe para não bloquear a importação
      return false;
    }
  }

  // Sanitizar valores para Supabase (garantir UTF-8 válido)
  dynamic _sanitizeForSupabase(dynamic value) {
    if (value == null) return null;
    if (value is String) {
      // Remover caracteres de controle e garantir UTF-8 válido
      String cleaned = value.replaceAll(RegExp(r'[\x00-\x08\x0B-\x0C\x0E-\x1F\x7F]'), '');
      // Tentar garantir que está em UTF-8 válido
      try {
        final utf8Bytes = utf8.encode(cleaned);
        final verified = utf8.decode(utf8Bytes);
        return verified;
      } catch (e) {
        // Se não for UTF-8 válido, tentar corrigir
        try {
          final latin1Bytes = latin1.encode(cleaned);
          final utf8String = utf8.decode(latin1Bytes, allowMalformed: true);
          return utf8String.replaceAll('', '');
        } catch (e2) {
          print('⚠️ Erro ao sanitizar string: $e2');
          return cleaned; // Retornar limpo mesmo se não conseguir validar UTF-8
        }
      }
    }
    return value;
  }

  // Inserir ordens no banco
  Future<void> _inserirOrdens(List<Ordem> ordens) async {
    try {
      print('💾 Preparando ${ordens.length} ordens para inserção...');
      
      // Inserir em lotes menores para evitar timeouts ou erros de tamanho
      const batchSize = 50;
      int totalInseridas = 0;
      
      for (int i = 0; i < ordens.length; i += batchSize) {
        final batch = ordens.skip(i).take(batchSize).toList();
        print('📦 Processando lote ${(i ~/ batchSize) + 1} (${batch.length} ordens)...');
        
        final maps = <Map<String, dynamic>>[];
        for (final o in batch) {
          try {
            final map = o.toMap();
            // Remover campos que serão gerados pelo banco
            map.remove('id');
            map.remove('created_at');
            map.remove('updated_at');
            map.remove('data_importacao'); // Será definido pelo banco com DEFAULT NOW()
            
            // Validar que a ordem não está vazia
            if (map['ordem'] == null || (map['ordem'] as String).isEmpty) {
              print('⚠️ Ordem sem número, pulando...');
              continue;
            }
            
            // Sanitizar todos os valores de string para garantir UTF-8 válido
            // E remover valores nulos ou vazios que podem causar problemas
            final sanitizedMap = <String, dynamic>{};
            map.forEach((key, value) {
              if (value == null) {
                // Manter null para campos opcionais
                sanitizedMap[key] = null;
              } else if (value is String && value.isEmpty && key != 'ordem') {
                // Campos de texto vazios podem ser null
                sanitizedMap[key] = null;
              } else {
                sanitizedMap[key] = _sanitizeForSupabase(value);
              }
            });
            
            maps.add(sanitizedMap);
          } catch (e) {
            print('⚠️ Erro ao preparar ordem para inserção: $e');
            print('   Ordem: ${o.ordem}');
            continue; // Continuar com as outras ordens
          }
        }

        if (maps.isNotEmpty) {
          try {
            print('💾 Inserindo lote de ${maps.length} ordens no banco...');
            await _supabase.from('ordens').insert(maps);
            totalInseridas += maps.length;
            print('✅ Lote de ${maps.length} ordens inseridas com sucesso (${i + 1}-${i + maps.length} de ${ordens.length})');
          } catch (e, stackTrace) {
            print('❌ Erro ao inserir lote no banco: $e');
            print('   Stack trace: $stackTrace');
            // Log do primeiro mapa para debug
            if (maps.isNotEmpty) {
              print('   Exemplo de dados do primeiro item:');
              final exemplo = maps.first;
              exemplo.forEach((key, value) {
                if (value is String && value.length > 100) {
                  print('   $key: ${value.substring(0, 100)}... (${value.length} chars)');
                } else {
                  print('   $key: $value');
                }
              });
            }
            rethrow;
          }
        } else {
          print('⚠️ Nenhuma ordem válida no lote ${(i ~/ batchSize) + 1}');
        }
      }
      print('✅ Total de $totalInseridas ordens inseridas com sucesso de ${ordens.length} processadas');
    } catch (e, stackTrace) {
      print('❌ Erro crítico ao inserir ordens: $e');
      print('   Stack trace: $stackTrace');
      rethrow;
    }
  }

  // Buscar todas as ordens
  Future<List<Ordem>> getAllOrdens({
    String? filtroStatus,
    String? filtroLocal,
    String? filtroTipo,
    DateTime? dataInicio,
    DateTime? dataFim,
    int? limit,
    int? offset,
    bool apenasAbertas = false,
  }) async {
    // Definir fora do try para uso no fallback
    List<String> centrosUsuario = [];
    final usuario = _authService.currentUser;
    try {
      // Aplicar filtro por centro de trabalho do usuário (igual notas)
      if (usuario != null && !usuario.isRoot) {
        centrosUsuario = await _obterCentrosTrabalhoUsuario();
        if (centrosUsuario.isEmpty && usuario.temPerfilConfigurado()) {
          // Sem centros permitidos -> retornar vazio
          return [];
        }
      }

      // Tentar usar a VIEW ordens_com_local primeiro
      dynamic query = _supabase.from('ordens_com_local').select();

      if (filtroStatus != null && filtroStatus.isNotEmpty) {
        query = query.eq('status_sistema', filtroStatus);
      }

      if (apenasAbertas) {
        query = query.not('status_sistema', 'ilike', '%ENCE%');
        query = query.not('status_sistema', 'ilike', '%ENTE%');
      }

      if (filtroLocal != null && filtroLocal.isNotEmpty) {
        query = query.or('local.ilike.%$filtroLocal%,local_instalacao.ilike.%$filtroLocal%');
      }

      if (filtroTipo != null && filtroTipo.isNotEmpty) {
        query = query.eq('tipo', filtroTipo);
      }

      if (dataInicio != null) {
        query = query.gte('inicio_base', dataInicio.toIso8601String().split('T')[0]);
      }

      if (dataFim != null) {
        query = query.lte('fim_base', dataFim.toIso8601String().split('T')[0]);
      }

      // Filtro por centro de trabalho do usuário
      if (centrosUsuario.isNotEmpty) {
        if (centrosUsuario.length == 1) {
          query = query.ilike('centro_trabalho_responsavel', '%${centrosUsuario.first}%');
        } else {
          final orConditions = centrosUsuario.map((c) => 'centro_trabalho_responsavel.ilike.%$c%').join(',');
          query = query.or(orConditions);
        }
      }

      query = query.order('created_at', ascending: false);

      if (limit != null) {
        query = query.limit(limit);
      }

      if (offset != null) {
        query = query.range(offset, offset + (limit ?? 100) - 1);
      }

      final response = await query;
      return (response as List).map((map) => Ordem.fromMap(map)).toList();
    } catch (e) {
      // Se a VIEW não existir, usar a tabela ordens diretamente como fallback
      print('⚠️ VIEW ordens_com_local não encontrada, usando tabela ordens diretamente: $e');
      try {
        dynamic query = _supabase.from('ordens').select();

        if (filtroStatus != null && filtroStatus.isNotEmpty) {
          query = query.eq('status_sistema', filtroStatus);
        }

        if (apenasAbertas) {
          query = query.not('status_sistema', 'ilike', '%ENCE%');
          query = query.not('status_sistema', 'ilike', '%ENTE%');
        }

        if (filtroLocal != null && filtroLocal.isNotEmpty) {
          query = query.ilike('local_instalacao', '%$filtroLocal%');
        }

        if (filtroTipo != null && filtroTipo.isNotEmpty) {
          query = query.eq('tipo', filtroTipo);
        }

        if (dataInicio != null) {
          query = query.gte('inicio_base', dataInicio.toIso8601String().split('T')[0]);
        }

        if (dataFim != null) {
          query = query.lte('fim_base', dataFim.toIso8601String().split('T')[0]);
        }

        // Filtro por centro de trabalho do usuário
        if (centrosUsuario.isNotEmpty) {
          if (centrosUsuario.length == 1) {
            query = query.ilike('centro_trabalho_responsavel', '%${centrosUsuario.first}%');
          } else {
            final orConditions = centrosUsuario.map((c) => 'centro_trabalho_responsavel.ilike.%$c%').join(',');
            query = query.or(orConditions);
          }
        }

        query = query.order('created_at', ascending: false);

        if (limit != null) {
          query = query.limit(limit);
        }

        if (offset != null) {
          query = query.range(offset, offset + (limit ?? 100) - 1);
        }

        final response = await query;
        return (response as List).map((map) => Ordem.fromMap(map)).toList();
      } catch (e2) {
        print('❌ Erro ao buscar ordens (fallback): $e2');
        return [];
      }
    }
  }

  // Contar ordens
  Future<int> contarOrdens({
    String? filtroStatus,
    String? filtroLocal,
    String? filtroTipo,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) async {
    try {
      // Aplicar filtro por centro de trabalho do usuário (igual notas)
      final usuario = _authService.currentUser;
      List<String> centrosUsuario = [];
      if (usuario != null && !usuario.isRoot) {
        centrosUsuario = await _obterCentrosTrabalhoUsuario();
        if (centrosUsuario.isEmpty && usuario.temPerfilConfigurado()) {
          // Sem centros permitidos -> zero
          return 0;
        }
      }

      dynamic query = _supabase.from('ordens').select('id');

      if (filtroStatus != null && filtroStatus.isNotEmpty) {
        query = query.eq('status_sistema', filtroStatus);
      }

      if (filtroLocal != null && filtroLocal.isNotEmpty) {
        query = query.or('local.ilike.%$filtroLocal%,local_instalacao.ilike.%$filtroLocal%');
      }

      if (filtroTipo != null && filtroTipo.isNotEmpty) {
        query = query.eq('tipo', filtroTipo);
      }

      // Filtro por centro de trabalho do usuário
      if (centrosUsuario.isNotEmpty) {
        if (centrosUsuario.length == 1) {
          query = query.ilike('centro_trabalho_responsavel', '%${centrosUsuario.first}%');
        } else {
          final orConditions = centrosUsuario.map((c) => 'centro_trabalho_responsavel.ilike.%$c%').join(',');
          query = query.or(orConditions);
        }
      }

      if (dataInicio != null) {
        query = query.gte('inicio_base', dataInicio.toIso8601String().split('T')[0]);
      }

      if (dataFim != null) {
        query = query.lte('fim_base', dataFim.toIso8601String().split('T')[0]);
      }

      final response = await query;
      return (response as List).length;
    } catch (e) {
      print('❌ Erro ao contar ordens: $e');
      // Fallback: buscar todas e contar
      try {
        final todas = await getAllOrdens(
          filtroStatus: filtroStatus,
          filtroLocal: filtroLocal,
          filtroTipo: filtroTipo,
          dataInicio: dataInicio,
          dataFim: dataFim,
        );
        return todas.length;
      } catch (e2) {
        return 0;
      }
    }
  }

  // Buscar ordem por ID
  Future<Ordem?> getOrdemById(String id) async {
    try {
      // Tentar usar a VIEW ordens_com_local primeiro
      final response = await _supabase
          .from('ordens_com_local')
          .select()
          .eq('id', id)
          .maybeSingle();
      
      if (response == null) return null;
      return Ordem.fromMap(response);
    } catch (e) {
      // Se a VIEW não existir, usar a tabela ordens diretamente como fallback
      print('⚠️ VIEW ordens_com_local não encontrada, usando tabela ordens diretamente: $e');
      try {
        final response = await _supabase
            .from('ordens')
            .select()
            .eq('id', id)
            .maybeSingle();
        
        if (response == null) return null;
        return Ordem.fromMap(response);
      } catch (e2) {
        print('❌ Erro ao buscar ordem por ID (fallback): $e2');
        return null;
      }
    }
  }

  // Buscar ordem por número
  Future<Ordem?> getOrdemPorNumero(String ordem) async {
    try {
      final response = await _supabase
          .from('ordens')
          .select()
          .eq('ordem', ordem)
          .maybeSingle();
      
      if (response == null) return null;
      return Ordem.fromMap(response);
    } catch (e) {
      print('❌ Erro ao buscar ordem por número: $e');
      return null;
    }
  }

  // Obter valores únicos para filtros, com timeout e retry para evitar sumiço em UI
  Future<Map<String, List<String>>> getValoresFiltros({
    Duration timeout = const Duration(seconds: 12),
    int retries = 2,
  }) async {
    Map<String, List<String>> buildResult(List<dynamic> rows) {
      final statusSet = <String>{};
      final localSet = <String>{};
      final tipoSet = <String>{};

      for (final item in rows) {
        final map = item as Map<String, dynamic>;
        final status = map['status_sistema'] as String?;
        final local = map['local'] as String?;
        final localInst = map['local_instalacao'] as String?;
        final tipo = map['tipo'] as String?;

        if (status != null && status.isNotEmpty) statusSet.add(status);
        final loc = (local?.isNotEmpty ?? false) ? local : localInst;
        if (loc != null && loc.isNotEmpty) localSet.add(loc);
        if (tipo != null && tipo.isNotEmpty) tipoSet.add(tipo);
      }

      return {
        'status': statusSet.toList()..sort(),
        'local': localSet.toList()..sort(),
        'tipo': tipoSet.toList()..sort(),
      };
    }

    Future<List<dynamic>> fetchFrom(String table, {required bool includeLocal}) {
      final columns = includeLocal
          ? 'status_sistema, local, local_instalacao, tipo'
          : 'status_sistema, local_instalacao, tipo';
      return _supabase
          .from(table)
          .select(columns)
          .limit(20000)
          .timeout(timeout);
    }

    for (int attempt = 0; attempt <= retries; attempt++) {
      final isLast = attempt == retries;
      try {
        // Tentar view primeiro, depois fallback para tabela
        try {
          final viewResp = await fetchFrom('ordens_com_local', includeLocal: true);
          return buildResult(viewResp);
        } catch (e) {
          print('⚠️ Falha na view ordens_com_local (tentativa ${attempt + 1}): $e');
          final tableResp = await fetchFrom('ordens', includeLocal: false);
          return buildResult(tableResp);
        }
      } catch (e) {
        print('⚠️ Erro ao buscar valores de filtros (tentativa ${attempt + 1}): $e');
        if (isLast) {
          break;
        }
        // pequeno delay antes do retry
        await Future.delayed(const Duration(milliseconds: 300));
      }
    }

    // fallback vazio em caso de falha
    return {
      'status': [],
      'local': [],
      'tipo': [],
    };
  }

  // Deletar ordem
  Future<bool> deleteOrdem(String id) async {
    try {
      await _supabase.from('ordens').delete().eq('id', id);
      return true;
    } catch (e) {
      print('❌ Erro ao deletar ordem: $e');
      return false;
    }
  }

  // Atualizar ordem
  Future<bool> updateOrdem(Ordem ordem) async {
    try {
      await _supabase
          .from('ordens')
          .update(ordem.toMap())
          .eq('id', ordem.id);
      return true;
    } catch (e) {
      print('❌ Erro ao atualizar ordem: $e');
      return false;
    }
  }

  // Vincular ordem a uma tarefa
  Future<void> vincularOrdemATarefa(
    String taskId,
    String ordemId, {
    bool autoVincularNotas = true,
  }) async {
    try {
      // Verificar se já está vinculada
      final vinculoExistente = await _supabase
          .from('tasks_ordens')
          .select('id')
          .eq('task_id', taskId)
          .eq('ordem_id', ordemId)
          .maybeSingle();

      if (vinculoExistente != null) {
        return; // Já está vinculada, não precisa fazer nada
      }

      // Vincular a ordem (VINCULAÇÃO PRINCIPAL - se falhar, deve propagar o erro)
      await _supabase.from('tasks_ordens').insert({
        'task_id': taskId,
        'ordem_id': ordemId,
      });

      // VINCULAÇÃO AUTOMÁTICA DE NOTAS (apenas quando solicitado explicitamente)
      if (autoVincularNotas) {
        try {
          final ordemResponse = await _supabase
              .from('ordens')
              .select('ordem')
              .eq('id', ordemId)
              .maybeSingle();

          final ordemNumeroTrimmed =
              (ordemResponse?['ordem']?.toString() ?? '').trim();

          if (ordemNumeroTrimmed.isNotEmpty) {
            final notasResponse = await _supabase
                .from('notas_sap')
                .select('id')
                .eq('ordem', ordemNumeroTrimmed);

            final notasIds = (notasResponse as List)
                .map((item) => item['id']?.toString() ?? '')
                .where((id) => id.isNotEmpty)
                .toSet()
                .toList();

            if (notasIds.isNotEmpty) {
              const chunkSize = 100;
              for (var i = 0; i < notasIds.length; i += chunkSize) {
                final chunk = notasIds.sublist(
                  i,
                  (i + chunkSize).clamp(0, notasIds.length),
                );
                final jaVinculadasRes = await _supabase
                    .from('tasks_notas_sap')
                    .select('nota_sap_id')
                    .eq('task_id', taskId)
                    .inFilter('nota_sap_id', chunk);

                final existentes = (jaVinculadasRes as List)
                    .map((r) => r['nota_sap_id']?.toString() ?? '')
                    .where((id) => id.isNotEmpty)
                    .toSet();

                final novas = chunk
                    .where((id) => !existentes.contains(id))
                    .map((notaId) => {'task_id': taskId, 'nota_sap_id': notaId})
                    .toList();

                if (novas.isNotEmpty) {
                  await _supabase.from('tasks_notas_sap').insert(novas);
                }
              }
            }
          }
        } catch (e) {
          print('⚠️ Erro na vinculação automática de notas (não crítico): $e');
        }
      }
      NotaSAPService.invalidarCacheVinculosTarefas();
    } catch (e) {
      print('❌ Erro ao vincular ordem: $e');
      rethrow;
    }
  }

  /// Vincula múltiplas ordens a uma tarefa em blocos de 100, evitando milhares de
  /// round-trips sequenciais no PostgREST e mantendo vínculo automático das notas.
  Future<({int vinculadas, int jaVinculadas, int erros})> vincularOrdensATarefaBatch({
    required String taskId,
    required List<Ordem> ordens,
    bool autoVincularNotas = true,
    void Function(int processadas, int total)? onProgress,
  }) async {
    final ordensUnicas = <String, Ordem>{};
    for (final o in ordens) {
      if (o.id.trim().isNotEmpty) {
        ordensUnicas[o.id] = o;
      }
    }
    if (ordensUnicas.isEmpty) {
      return (vinculadas: 0, jaVinculadas: 0, erros: 0);
    }

    final listaUnica = ordensUnicas.values.toList();
    final total = listaUnica.length;
    const chunkSize = 100;

    int vinculadas = 0;
    int jaVinculadas = 0;
    int erros = 0;
    int processadas = 0;
    final numerosOrdemSucesso = <String>{};

    for (var i = 0; i < listaUnica.length; i += chunkSize) {
      final chunk = listaUnica.sublist(
        i,
        (i + chunkSize).clamp(0, listaUnica.length),
      );
      final chunkIds = chunk.map((o) => o.id).toList();

      try {
        final existentesRes = await _supabase
            .from('tasks_ordens')
            .select('ordem_id')
            .eq('task_id', taskId)
            .inFilter('ordem_id', chunkIds);

        final existentes = (existentesRes as List)
            .map((r) => r['ordem_id']?.toString() ?? '')
            .where((id) => id.isNotEmpty)
            .toSet();

        final novas = chunk.where((o) => !existentes.contains(o.id)).toList();
        jaVinculadas += existentes.length;
        for (final o in chunk) {
          if (existentes.contains(o.id) && o.ordem.trim().isNotEmpty) {
            numerosOrdemSucesso.add(o.ordem.trim());
          }
        }

        if (novas.isNotEmpty) {
          await _supabase.from('tasks_ordens').insert(
            novas
                .map((o) => {'task_id': taskId, 'ordem_id': o.id})
                .toList(),
          );
          vinculadas += novas.length;
          for (final o in novas) {
            if (o.ordem.trim().isNotEmpty) {
              numerosOrdemSucesso.add(o.ordem.trim());
            }
          }
        }

        processadas += chunk.length;
        onProgress?.call(processadas, total);
      } catch (chunkError) {
        print('⚠️ Falha no bloco de vinculação de ordens ($chunkError); tentando item a item.');
        for (final ordem in chunk) {
          try {
            await vincularOrdemATarefa(
              taskId,
              ordem.id,
              autoVincularNotas: false,
            );
            vinculadas++;
            if (ordem.ordem.trim().isNotEmpty) {
              numerosOrdemSucesso.add(ordem.ordem.trim());
            }
          } catch (e) {
            print('❌ Erro ao vincular ordem ${ordem.ordem}: $e');
            erros++;
          }
          processadas++;
          onProgress?.call(processadas, total);
        }
      }
    }

    if (autoVincularNotas && numerosOrdemSucesso.isNotEmpty) {
      try {
        final numerosLista = numerosOrdemSucesso.toList();
        final notaIds = <String>{};

        for (var i = 0; i < numerosLista.length; i += chunkSize) {
          final chunkNums = numerosLista.sublist(
            i,
            (i + chunkSize).clamp(0, numerosLista.length),
          );
          final notasRes = await _supabase
              .from('notas_sap')
              .select('id')
              .inFilter('ordem', chunkNums);

          for (final item in (notasRes as List)) {
            final nId = item['id']?.toString() ?? '';
            if (nId.isNotEmpty) notaIds.add(nId);
          }
        }

        final notaIdsLista = notaIds.toList();
        for (var i = 0; i < notaIdsLista.length; i += chunkSize) {
          final chunkNotas = notaIdsLista.sublist(
            i,
            (i + chunkSize).clamp(0, notaIdsLista.length),
          );
          final jaVincRes = await _supabase
              .from('tasks_notas_sap')
              .select('nota_sap_id')
              .eq('task_id', taskId)
              .inFilter('nota_sap_id', chunkNotas);

          final existentesNotas = (jaVincRes as List)
              .map((r) => r['nota_sap_id']?.toString() ?? '')
              .where((id) => id.isNotEmpty)
              .toSet();

          final faltantes = chunkNotas
              .where((id) => !existentesNotas.contains(id))
              .map((id) => {'task_id': taskId, 'nota_sap_id': id})
              .toList();

          if (faltantes.isNotEmpty) {
            await _supabase.from('tasks_notas_sap').insert(faltantes);
          }
        }
      } catch (e) {
        print('⚠️ Erro na vinculação em lote de notas correspondentes (não crítico): $e');
      }
    }

    NotaSAPService.invalidarCacheVinculosTarefas();
    return (
      vinculadas: vinculadas + jaVinculadas,
      jaVinculadas: jaVinculadas,
      erros: erros,
    );
  }

  /// Remove em blocos de 100 vínculos de ordens e notas correspondentes.
  Future<({
    int sucessos,
    int falhas,
    List<({String ordemId, String taskId})> removidos,
  })> desvincularOrdensEmLote(
    List<({String ordemId, String ordemNumero, String taskId})> pares,
  ) async {
    if (pares.isEmpty) {
      return (
        sucessos: 0,
        falhas: 0,
        removidos: <({String ordemId, String taskId})>[],
      );
    }

    final porTarefa = <String, List<({String ordemId, String ordemNumero, String taskId})>>{};
    for (final par in pares) {
      porTarefa.putIfAbsent(par.taskId, () => []).add(par);
    }

    int sucessos = 0;
    int falhas = 0;
    final removidos = <({String ordemId, String taskId})>[];
    const chunkSize = 100;

    for (final entry in porTarefa.entries) {
      final taskId = entry.key;
      final itens = entry.value;

      for (var i = 0; i < itens.length; i += chunkSize) {
        final chunk = itens.sublist(i, (i + chunkSize).clamp(0, itens.length));
        final chunkIds = chunk.map((p) => p.ordemId).toList();

        try {
          await _supabase
              .from('tasks_ordens')
              .delete()
              .eq('task_id', taskId)
              .inFilter('ordem_id', chunkIds);

          final restantesRes = await _supabase
              .from('tasks_ordens')
              .select('ordem_id')
              .eq('task_id', taskId)
              .inFilter('ordem_id', chunkIds);

          final restantesIds = (restantesRes as List)
              .map((r) => r['ordem_id']?.toString() ?? '')
              .where((id) => id.isNotEmpty)
              .toSet();

          final numerosRemovidos = <String>{};
          for (final par in chunk) {
            if (restantesIds.contains(par.ordemId)) {
              falhas++;
            } else {
              sucessos++;
              removidos.add((ordemId: par.ordemId, taskId: taskId));
              final numTrim = par.ordemNumero.trim();
              if (numTrim.isNotEmpty) numerosRemovidos.add(numTrim);
            }
          }

          if (numerosRemovidos.isNotEmpty) {
            try {
              final nums = numerosRemovidos.toList();
              final notasRes = await _supabase
                  .from('notas_sap')
                  .select('id')
                  .inFilter('ordem', nums);
              final notaIds = (notasRes as List)
                  .map((r) => r['id']?.toString() ?? '')
                  .where((id) => id.isNotEmpty)
                  .toSet()
                  .toList();
              for (var j = 0; j < notaIds.length; j += chunkSize) {
                final chunkNotas = notaIds.sublist(
                  j,
                  (j + chunkSize).clamp(0, notaIds.length),
                );
                await _supabase
                    .from('tasks_notas_sap')
                    .delete()
                    .eq('task_id', taskId)
                    .inFilter('nota_sap_id', chunkNotas);
              }
            } catch (e) {
              print('⚠️ Erro ao limpar notas correspondentes no lote: $e');
            }
          }
        } catch (chunkErr) {
          print('⚠️ Erro no bloco de desvinculação de ordens ($chunkErr); tentando item a item.');
          for (final par in chunk) {
            try {
              await desvincularOrdemDeTarefa(par.taskId, par.ordemId);
              sucessos++;
              removidos.add((ordemId: par.ordemId, taskId: par.taskId));
            } catch (_) {
              falhas++;
            }
          }
        }
      }
    }

    NotaSAPService.invalidarCacheVinculosTarefas();
    return (sucessos: sucessos, falhas: falhas, removidos: removidos);
  }

  // Desvincular ordem de uma tarefa
  Future<void> desvincularOrdemDeTarefa(String taskId, String ordemId) async {
    try {
      // Buscar o número da ordem
      final ordemResponse = await _supabase
          .from('ordens')
          .select('ordem')
          .eq('id', ordemId)
          .maybeSingle();
      
      String? ordemNumero;
      if (ordemResponse != null && ordemResponse['ordem'] != null) {
        ordemNumero = ordemResponse['ordem'] as String;
      }
      
      // Desvincular a ordem
      await _supabase
          .from('tasks_ordens')
          .delete()
          .eq('task_id', taskId)
          .eq('ordem_id', ordemId);
      final restante = await _supabase
          .from('tasks_ordens')
          .select('id')
          .eq('task_id', taskId)
          .eq('ordem_id', ordemId)
          .maybeSingle();
      if (restante != null) {
        throw StateError(
          'Não foi possível remover o vínculo da ordem no servidor (verifique permissão ou estado do vínculo).',
        );
      }
      NotaSAPService.invalidarCacheVinculosTarefas();
      print('✅ Ordem desvinculada da tarefa');
      
      // Se havia um número de ordem, desvincular todas as notas correspondentes
      if (ordemNumero != null) {
        // Buscar todas as notas SAP com o mesmo número de ordem
        final notasResponse = await _supabase
            .from('notas_sap')
            .select('id')
            .eq('ordem', ordemNumero);
        
        if (notasResponse.isNotEmpty) {
          final notasIds = (notasResponse as List)
              .map((item) => item['id'] as String)
              .toList();
          
          // Desvincular todas as notas
          for (final notaId in notasIds) {
            try {
              await _supabase
                  .from('tasks_notas_sap')
                  .delete()
                  .eq('task_id', taskId)
                  .eq('nota_sap_id', notaId);
            } catch (e) {
              print('⚠️ Erro ao desvincular nota $notaId: $e');
            }
          }
          NotaSAPService.invalidarCacheVinculosTarefas();
          
          print('✅ ${notasIds.length} nota(s) desvinculada(s) automaticamente');
        }
      }
    } catch (e) {
      print('❌ Erro ao desvincular ordem: $e');
      rethrow;
    }
  }

  // Contar ordens vinculadas por tarefas
  Future<Map<String, int>> contarOrdensPorTarefas(List<String> taskIds) async {
    try {
      if (taskIds.isEmpty) return {};

      if (taskIds.length > 100) {
        final chunks = <List<String>>[];
        for (var i = 0; i < taskIds.length; i += 100) {
          chunks.add(taskIds.sublist(i, i + 100 > taskIds.length ? taskIds.length : i + 100));
        }
        final futures = chunks.map((chunk) => contarOrdensPorTarefas(chunk));
        final results = await Future.wait(futures);
        
        final Map<String, int> merged = {};
        for (final r in results) {
          merged.addAll(r);
        }
        return merged;
      }

      // Usar VIEW otimizada do Supabase para buscar todas as contagens de uma vez
      dynamic query = _supabase
          .from('contagens_ordens_tarefas')
          .select('task_id, quantidade');

      if (taskIds.length == 1) {
        query = query.eq('task_id', taskIds[0]);
      } else {
        query = query.inFilter('task_id', taskIds);
      }

      final response = await query;

      final contagens = <String, int>{};
      for (var item in response) {
        final taskId = item['task_id']?.toString();
        final rawQtd = item['quantidade'];
        final quantidade = rawQtd is int
            ? rawQtd
            : (rawQtd != null ? int.tryParse(rawQtd.toString()) : null);
        if (taskId != null && quantidade != null && quantidade > 0) {
          contagens[taskId] = quantidade;
        }
      }

      return contagens;
    } catch (e) {
      print('❌ Erro ao contar ordens das tarefas: $e');
      return {};
    }
  }

  /// Retorna, para cada `taskId`, a menor data de tolerância entre as ordens vinculadas.
  Future<Map<String, DateTime>> obterMenorToleranciaPorTarefas(
    List<String> taskIds,
  ) async {
    try {
      if (taskIds.isEmpty) return {};

      if (taskIds.length > 100) {
        final chunks = <List<String>>[];
        for (var i = 0; i < taskIds.length; i += 100) {
          chunks.add(
            taskIds.sublist(i, i + 100 > taskIds.length ? taskIds.length : i + 100),
          );
        }
        final results = await Future.wait<Map<String, DateTime>>(
          chunks.map((c) => obterMenorToleranciaPorTarefas(c)),
        );
        final merged = <String, DateTime>{};
        for (final r in results) {
          r.forEach((taskId, dt) {
            final atual = merged[taskId];
            if (atual == null || dt.isBefore(atual)) {
              merged[taskId] = dt;
            }
          });
        }
        return merged;
      }

      final menores = <String, DateTime>{};
      const pageSize = 1000;
      var offset = 0;
      while (offset <= 20000) {
        dynamic query = _supabase
            .from('tasks_ordens')
            .select('task_id, ordens(tolerancia, status_sistema)');
        if (taskIds.length == 1) {
          query = query.eq('task_id', taskIds[0]);
        } else {
          query = query.inFilter('task_id', taskIds);
        }

        final response = await query
            .order('task_id', ascending: true)
            .order('ordem_id', ascending: true)
            .range(offset, offset + pageSize - 1) as List;

        for (final raw in response) {
          if (raw is! Map) continue;
          final taskId = raw['task_id']?.toString();
          if (taskId == null || taskId.isEmpty) continue;
          final ordemMap = raw['ordens'];
          if (ordemMap is! Map) continue;
          final statusSist =
              (ordemMap['status_sistema']?.toString() ?? '').toUpperCase();
          if (statusSist.contains('ENCE') ||
              statusSist.contains('ENTE') ||
              statusSist.contains('MSEN') ||
              statusSist.contains('CONC') ||
              statusSist.contains('CANC')) {
            continue;
          }
          final rawData = ordemMap['tolerancia'];
          if (rawData == null) continue;
          final parsed = DateTime.tryParse(rawData.toString());
          if (parsed == null) continue;
          final dt = DateTime(parsed.year, parsed.month, parsed.day);
          final atual = menores[taskId];
          if (atual == null || dt.isBefore(atual)) {
            menores[taskId] = dt;
          }
        }
        if (response.length < pageSize) break;
        offset += pageSize;
      }
      return menores;
    } catch (e) {
      print('⚠️ Erro ao obter tolerâncias das ordens por tarefas: $e');
      return {};
    }
  }

  static const int chunkSize = 100;

  static List<Map<String, dynamic>> _normalizarLinhasMapa(dynamic response) {
    if (response is! List) return const [];
    return response
        .whereType<Map>()
        .map((item) => item.map((k, v) => MapEntry(k.toString(), v)))
        .toList();
  }

  @visibleForTesting
  static Future<List<Ordem>> carregarOrdensPorIdsEmLotes({
    required List<String> ordemIds,
    required Future<List<Map<String, dynamic>>> Function(List<String> chunk)
    buscarNaView,
    required Future<List<Map<String, dynamic>>> Function(List<String> chunk)
    buscarNaTabelaBase,
    int chunkSize = 100,
    int maxConcurrency = 4,
  }) async {
    final idsUnicos = <String>[];
    final vistos = <String>{};
    for (final raw in ordemIds) {
      final id = raw.trim();
      if (id.isNotEmpty && vistos.add(id)) {
        idsUnicos.add(id);
      }
    }
    if (idsUnicos.isEmpty) return [];

    final tamanhoLote = chunkSize > 0 ? chunkSize : 100;
    final concorrencia = maxConcurrency > 0 ? maxConcurrency : 4;
    final chunks = <List<String>>[];
    for (var i = 0; i < idsUnicos.length; i += tamanhoLote) {
      final end = (i + tamanhoLote > idsUnicos.length)
          ? idsUnicos.length
          : i + tamanhoLote;
      chunks.add(idsUnicos.sublist(i, end));
    }

    var usarTabelaBase = false;
    Future<List<Map<String, dynamic>>> buscarLote(List<String> chunk) async {
      if (usarTabelaBase) {
        return await buscarNaTabelaBase(chunk);
      }
      try {
        return await buscarNaView(chunk);
      } catch (e) {
        print(
          '⚠️ VIEW ordens_com_local indisponível neste lote (${chunk.length} IDs), usando tabela ordens: $e',
        );
        usarTabelaBase = true;
        return await buscarNaTabelaBase(chunk);
      }
    }

    final resultadosPorLote = List<List<Map<String, dynamic>>>.filled(
      chunks.length,
      const [],
    );

    // Primeiro lote valida a fonte (view ou fallback antes de paralelizar)
    resultadosPorLote[0] = await buscarLote(chunks[0]);

    for (var i = 1; i < chunks.length; i += concorrencia) {
      final fimJanela = (i + concorrencia > chunks.length)
          ? chunks.length
          : i + concorrencia;
      final futures = <Future<void>>[];
      for (var j = i; j < fimJanela; j++) {
        final idx = j;
        futures.add(
          buscarLote(chunks[idx]).then((linhas) {
            resultadosPorLote[idx] = linhas;
          }),
        );
      }
      await Future.wait(futures);
    }

    final ordens = <Ordem>[];
    final ordensVistas = <String>{};
    for (final lote in resultadosPorLote) {
      for (final item in lote) {
        final ordem = Ordem.fromMap(item);
        if (ordensVistas.add(ordem.id)) {
          ordens.add(ordem);
        }
      }
    }
    return ordens;
  }

  // Buscar ordens vinculadas a uma tarefa
  Future<List<Ordem>> getOrdensPorTarefa(
    String taskId, {
    bool propagarErro = false,
  }) async {
    try {
      const pageSize = 1000;
      var offset = 0;
      final ordemIds = <String>[];
      final vistos = <String>{};

      while (offset <= 20000) {
        final page = await _supabase
            .from('tasks_ordens')
            .select('ordem_id')
            .eq('task_id', taskId)
            .order('ordem_id', ascending: true)
            .range(offset, offset + pageSize - 1) as List;

        for (final item in page) {
          if (item is! Map) continue;
          final id = item['ordem_id']?.toString().trim() ?? '';
          if (id.isNotEmpty && vistos.add(id)) {
            ordemIds.add(id);
          }
        }
        if (page.length < pageSize) break;
        offset += pageSize;
      }

      if (ordemIds.isEmpty) {
        return [];
      }

      return await carregarOrdensPorIdsEmLotes(
        ordemIds: ordemIds,
        chunkSize: chunkSize,
        buscarNaView: (chunk) async {
          dynamic query = _supabase.from('ordens_com_local').select();
          if (chunk.length == 1) {
            query = query.eq('id', chunk[0]);
          } else {
            query = query.inFilter('id', chunk);
          }
          final response = await query;
          return _normalizarLinhasMapa(response);
        },
        buscarNaTabelaBase: (chunk) async {
          dynamic query = _supabase.from('ordens').select();
          if (chunk.length == 1) {
            query = query.eq('id', chunk[0]);
          } else {
            query = query.inFilter('id', chunk);
          }
          final response = await query;
          return _normalizarLinhasMapa(response);
        },
      );
    } catch (e) {
      print('❌ Erro ao buscar ordens da tarefa: $e');
      if (propagarErro) rethrow;
      return [];
    }
  }

  /// Consulta todos os vínculos antes de oferecer tarefas para seleção.
  Future<Set<String>> getTarefasPorOrdens(List<String> ordemIds) async {
    const tamanhoLote = 50;
    const tamanhoPagina = 100;
    final tarefas = <String>{};

    for (var inicio = 0; inicio < ordemIds.length; inicio += tamanhoLote) {
      final lote = ordemIds.skip(inicio).take(tamanhoLote).toList();
      for (var offset = 0; ; offset += tamanhoPagina) {
        final pagina = await _supabase
            .from('tasks_ordens')
            .select('task_id')
            .inFilter('ordem_id', lote)
            .order('task_id', ascending: true)
            .order('ordem_id', ascending: true)
            .range(offset, offset + tamanhoPagina - 1)
            .timeout(const Duration(seconds: 30));

        tarefas.addAll(pagina.map((vinculo) => vinculo['task_id'] as String));
        if (pagina.length < tamanhoPagina) break;
      }
    }
    return tarefas;
  }

  // Buscar ordens programadas (vinculadas a tarefas) com informações das tarefas
  Future<List<Map<String, dynamic>>> getOrdensProgramadas() async {
    try {
      final resultado = <Map<String, dynamic>>[];
      const pageSize = 1000;
      var offset = 0;

      while (offset <= 20000) {
        final response = await _supabase
            .from('tasks_ordens')
            .select('''
              id,
              created_at,
              ordens(*),
              tasks(
                id,
                tarefa,
                status,
                data_inicio,
                data_fim,
                regional,
                divisao,
                local,
                tipo,
                ordem
              )
            ''')
            .order('created_at', ascending: false)
            .range(offset, offset + pageSize - 1);

        final pageList = response as List;
        for (final raw in pageList) {
          final item = raw as Map<String, dynamic>;
          final ordemMap = item['ordens'];
          if (ordemMap is! Map<String, dynamic>) continue;
          resultado.add({
            'vinculo_id': item['id'] as String,
            'vinculado_em': item['created_at'] != null
                ? DateTime.parse(item['created_at'] as String)
                : null,
            'ordem': Ordem.fromMap(ordemMap),
            'tarefa': item['tasks'] as Map<String, dynamic>?,
          });
        }

        if (pageList.length < pageSize) break;
        offset += pageSize;
      }

      return resultado;
    } catch (e) {
      print('❌ Erro ao buscar ordens programadas: $e');
      return [];
    }
  }
}

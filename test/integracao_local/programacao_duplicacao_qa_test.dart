import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/task_view_dialog.dart';

void main() {
  test('Duplicação preserva a tarefa original e deixa as novas observações vazias', () {
    const observacao = 'Observação exclusiva da tarefa original A.';
    final inicio = DateTime(2026, 12, 2, 8);
    final fim = DateTime(2026, 12, 3, 17);
    final tarefa = Task(
      id: 'laboratorio-tarefa-original',
      tarefa: 'Inspeção fictícia A',
      status: 'PROG',
      regional: 'Regional fictícia',
      divisao: 'Divisão fictícia',
      tipo: 'INS',
      coordenador: 'Coordenação de teste',
      dataInicio: inicio,
      dataFim: fim,
      observacoes: observacao,
      ganttSegments: [
        GanttSegment(dataInicio: inicio, dataFim: fim, label: 'A1', tipo: 'OUT'),
      ],
    );

    final duplicada = TaskViewDialog.prepararTarefaDuplicada(tarefa);

    expect(tarefa.observacoes, observacao);
    expect(duplicada.id, isNot(tarefa.id));
    expect(duplicada.tarefa, tarefa.tarefa);
    expect(duplicada.ganttSegments.single.label, 'A1');
    expect(duplicada.observacoes?.trim() ?? '', isEmpty);
  });
}

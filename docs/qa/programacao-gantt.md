# Programação e Gantt · roteiro da QA de desenvolvimento

O build local usa a Programação do branch experimental e um banco SQLite com registros fictícios. Cada valor de `sessao` separa os dados de teste. Abra a mesma sessão em duas abas para simular concorrência. O botão **Reiniciar dados de teste** restaura apenas a sessão aberta pelo coordenador fictício. Os links usam `localhost` no Mac em que o servidor está rodando.

## Gravação e recarga

1. Abra como **coordenador fictício** e duplique a Inspeção A pelo menu da linha. Confira o destaque da cópia e a caixa marcada ao entrar em **Selecionar**. Em Editar, confirme que Observações está vazio na cópia e continua preenchido na original.
2. Na cópia, pressione o centro de A3 (09–10/12) até abrir o menu. Use **Excluir Período** e confirme. A barra deve desaparecer sem **Atualizar dados**. Uma recarga deve manter A1 e A2 na cópia, e três períodos na original. Em uma sessão diferente, deixe só um período na tarefa e confira que a última exclusão é bloqueada.
3. Em **Criar Tarefa → Datas**, confira Dias, Meses e Anos. Selecione 30/12/2026–03/01/2027, preencha os campos fictícios obrigatórios e salve. Recarregue e reabra a tarefa. Em **Editar → Datas**, altere apenas um período e confira os demais após recarga. Se o novo período estiver fora do filtro, ajuste o calendário do cabeçalho para localizá-lo.
4. Selecione duas barras com Shift+clique e arraste pelo centro. A borda é usada para redimensionar uma barra. Confira o deslocamento antes de salvar, depois as datas e durações após recarga. Repita cancelando e verifique que as datas persistidas ficaram como estavam.

## Permissões simuladas

Abra primeiro a sessão como coordenador. Em outra aba, use o mesmo `sessao` e troque `perfil=coordenador` por `perfil=consulta`. Use o build de permissões para estes ensaios.

- Em **consulta**, mantenha pressionado o centro de A3. O menu deve oferecer **Ver Detalhes**, com início em 09/12, fim em 10/12 e duração de dois dias na sessão recém-criada. Duplicar, editar e excluir o período devem estar indisponíveis. Em caso de sobreposição, o indicador da barra deve permitir alternar o item visível e acessar os detalhes de ambos.
- Ainda em **consulta**, tente mover pelo centro e redimensionar pela borda. O período deve ficar no lugar, sem prévia nem confirmação de gravação. Shift+clique em mais de uma barra também não deve abrir uma faixa que convide a mover.
- Em **coordenador**, repita na mesma sessão. Redimensione A3 para 09–11/12 pela borda direita, salve e recarregue. Depois mova pelo centro dois dias para a esquerda. O resultado da sua tentativa deve permanecer em 07–09/12 após recarga. Os demais períodos devem conservar as datas.

O servidor QA rejeita gravações do perfil consulta. Os dois perfis são fixtures locais escolhidos pela URL. A verificação de autenticação e políticas de acesso no Supabase continua pendente.

## Concorrência e aviso em 1280 px

1. Use uma sessão nova como coordenador em duas abas. A 1280 px de largura, selecione A2 (05–06/12), A3 (09–10/12) e B2 (07–08/12) na primeira aba. Arraste pelo centro até a faixa indicar **+3 dias**. Deixe pendente.
2. Na segunda aba, redimensione a borda de A2 para terminar em 07/12 e salve.
3. Na primeira aba, **Salvar** deve informar uma tarefa salva e uma com falha. A faixa persistente deve quebrar o texto sem cobrir os controles do Gantt, orientar a reseleção e permitir **Dispensar**. As barras da tarefa em conflito devem exigir seleção nova.
4. Recarregue e confira A2 em 05–07, A3 em 09–10 e B2 em 10–11/12. Reselecione somente A2 e A3 e aplique mais três dias. Após recarga, A2 deve estar em 08–10, A3 em 12–13 e B2 continuar em 10–11/12.

## Regra do resumo geral

A exclusão no Gantt grava a lista de segmentos atualizada e preserva as datas gerais que o detalhe usa para calcular os dias. Na cópia de A, retirar A3 deixou 02–03 e 05–06/12, enquanto o resumo continuou em 02–10/12, nove dias. O formulário e o deslocamento conjunto recalculam os extremos. A decisão sobre a janela geral e os limites dos segmentos continua pendente. O recorte preserva a regra atual.

# 09 — Mapa de Navegação e Hierarquia de Interfaces

```mermaid
flowchart TD
    Entry["AuthWrapper (main.dart)"] -->|Não autenticado| Login["LoginScreen (UI-AUTH-001)"]
    Entry -->|Mobile < 768px| MobHome["HomeShortcutsScreen (UI-AUTH-003)"]
    Entry -->|Desktop/Tablet| Shell["MainScreen (Sidebar + HeaderBar + Drawer)"]
    MobHome --> Shell
    Entry -.->|"kDebugMode: /debug/design-system"| DS["DesignSystemGallery (UI-TFDS-002)"]
    Entry -.->|"Flag desativada (false)"| MobV2["TFMobileShell V2 (UI-MOB-001)"]

    Shell --> Ativ["0. Atividades (Tabela+Gantt / Planner / Calendário / Feed / Dashboard / Impressão / Apoios)"]
    Shell --> Eq["1. Equipe (TeamScheduleView)"]
    Shell --> Fr["2. Frota (FleetScheduleView)"]
    Shell --> Notas["16. Notas SAP (Tabela / Cards / Planej. Macro / Calendário / Dashboard / Análise Técnica)"]
    Shell --> Ord["17. Ordens SAP (Tabela / Cards / Mês a Mês / Calendário / Dashboard)"]
    Shell --> AT["18. ATs (Tabela / Cards / Calendário / Dashboard / Modal 2 col)"]
    Shell --> SI["19. SIs (Tabela / Cards / Calendário / Dashboard / Modal)"]
    Shell --> Horas["20. Horas (Metas / Tabela IW47)"]
    Shell --> IW41["27. Confirmação de Ordens IW41 (Confirmações / SAP)"]
    Shell --> Alb["23. Álbuns de Imagens"]
    Shell --> MB["26. Melhorias e Bugs (Lista / Roadmap)"]

    Shell -->|HeaderBar| Chat["15. Chat (Comunidades / Grupos / ChatScreen / Feedback)"]
    Shell -->|HeaderBar| Notif["Notificações (Painel + Preferências)"]
    Shell -->|HeaderBar canEditTasks| Conf["14. Configurações (Tema / Densidade / 20 Cadastros)"]
    Shell -->|HeaderBar| Perfil["Meu Perfil (PerfilUsuarioView)"]

    Shell -->|Condicional GTD/Email| Sup["22. Supressão de Vegetação"]
    Shell -->|Condicional GTD/Email| GTD["25. GTD (8 Abas)"]
    Shell -->|Somente isRoot| RootMods["4..13, 21, 24 — Telas Root (Dashboard Geral, Docs, LT, etc.)"]
    Shell -.->|Comentados na Sidebar| Ocultos["3. Demandas · 28. Assistentes IA · 29. Projetos"]
```

## Notas Estruturais de Navegação
- **Única rota nomeada:** `/debug/design-system` (`kDebugMode`). Toda a navegação operacional ocorre via índice da `Sidebar` (`_getViewBySidebarIndex` em `lib/main.dart`) + `Navigator.push` para subtelas (cadastros de `ConfiguracaoView`, `PerfilUsuarioView`, detalhes de Documentos/Álbuns/Projetos).
- **Módulos ocultos mas presentes no switch de `main.dart`:** `3` (`DemandasView`), `28` (`AiAssistantsListScreen`), `29` (`ProjetosHomeScreen`).
- **Acesso ao modo `Apoios` (`CentralApoiosView`):** disponível no footbar mobile e via notificações, mas ainda ausente do seletor de modos do `HeaderBar` desktop.

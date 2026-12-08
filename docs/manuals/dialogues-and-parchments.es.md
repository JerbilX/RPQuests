# Diálogos y Pergaminos

> Inyección nativa de diálogos en NPCs (con alternativa vampírica `Feed` de Etapa 4) y visor de pergaminos `LORE_READER` con 11 estilos.

[English](dialogues-and-parchments.md) | **Español** | [Volver al README](../../README.es.md)

---

## Diálogos con NPCs y Pergaminos Desbloqueables

- **Captura de NPCs:** Abre diálogo (`E`) con hasta 4 NPCs nativos de ESO y pulsa **+ Último NPC** para capturarlos en la pestaña **Diálogos** de la misión.
- **Configuración por NPC:**
  - Marca opcionalmente cada diálogo como **Obligatorio** (`[Req]`).
  - Redacta una opción de respuesta del jugador y la réplica del NPC.
  - Adjunta opcionalmente un pergamino desbloqueable (título + cuerpo entregado al hablar).
  - Habilita opcionalmente la alternativa de **Vampire Feed** (con su **Mensaje de descubrimiento (Feed)**).
  - Personaliza el **Mensaje de anuncio** por NPC (por defecto `Diálogo (<NPC>)`, o vacía el campo para ocultar el texto del banner conservando el sonido).
- **Inyección In-Game y Avisos de Vampiro:**
  - Cuando el jugador hable con esos NPCs, tu línea personalizada se inyectará de forma nativa sin modificar las opciones originales del juego.
  - Ante un rechazo por Vampiro Etapa 4, RPQuest muestra un aviso contextual priorizando **Mesmerize** en NPCs con oficio o **Feed** en NPCs vulnerables con la alternativa habilitada, resolviendo el diálogo y mostrando la pista como mensaje estilo punto de descubrimiento al alimentarse.
- **Progreso y Autocompletado:** El estado persiste entre recargas. La información obtenida aparece en la sección desplegable **INFORMACIÓN RECOPILADA** sin revelar el total ni los diálogos restantes, y las misiones solo de diálogo se completan automáticamente al ejecutarlos todos.

---

## Lector de Pergaminos (`LORE_READER`)

- Activa el modo pergamino en la pestaña **Presentación** y elige entre 11 estilos nativos de ESO:
  - `Pergamino`, `Carta`, `Nota`, `Papel amarillento`, `Papel ensangrentado`, `Tablilla de piedra`, `Pergamino élfico`, `Piel animal`, `Tablilla metálica`, `Papel de calco`, `Placa metálica`.
- Los jugadores pueden abrir el briefing de la misión o cualquier pergamino de diálogo desbloqueado con **Leer pergamino** o el atajo **Abrir / Alternar pergaminos de misión**.

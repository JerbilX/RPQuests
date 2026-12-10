# Diálogos y Pergaminos

> Inyección nativa de diálogos en NPCs (con alternativa vampírica `Feed` de Etapa 4) y visor de pergaminos `LORE_READER` con 11 estilos.

[English](dialogues-and-parchments.md) | **Español** | [Volver al README](../../README.es.md)

---

## Diálogos con NPCs y Pergaminos Desbloqueables

- **Captura de NPCs:** Abre diálogo (`E`) con hasta 4 NPCs nativos de ESO y pulsa **+ Último NPC** para capturarlos en la pestaña **Diálogos** de la misión.
- **Configuración por NPC:**
  - Marca opcionalmente cada diálogo como **Obligatorio** (`[Req]`).
  - Redacta una opción de respuesta del jugador y la réplica del NPC.
  - Adjunta opcionalmente un pergamino desbloqueable desde **Entregar pergamino** (título + cuerpo entregados al hablar; los puntos de descubrimiento también admiten notas desbloqueables mediante **Pergamino oculto**).
  - Habilita opcionalmente la alternativa de **Vampire Feed** (con su **Mensaje de descubrimiento (Feed)**).
  - Personaliza el **Mensaje de anuncio** por NPC (por defecto `Diálogo (<NPC>)`, o vacía el campo para ocultar el texto del banner conservando el sonido).
- **Inyección In-Game y Avisos de Vampiro:**
  - Cuando el jugador hable con esos NPCs, tu línea personalizada se inyectará de forma nativa sin modificar las opciones originales del juego.
  - Ante un rechazo por Vampiro Etapa 4, RPQuest muestra un aviso contextual priorizando **Mesmerize** en NPCs con oficio o **Feed** en NPCs vulnerables con la alternativa habilitada, resolviendo el diálogo y mostrando la pista como mensaje estilo punto de descubrimiento al alimentarse.
- **Progreso y Autocompletado:** El estado persiste entre recargas. La información obtenida aparece en la sección desplegable **INFORMACIÓN RECOPILADA** sin revelar el total ni los diálogos restantes (etiquetada por origen como `[Diálogo]`, `[Alimentarse]` o `[Hipnotizar]`), y las misiones solo de diálogo se completan automáticamente al ejecutar todos los diálogos obligatorios (o todos si ninguno es obligatorio).

---

## Lector de Pergaminos (`LORE_READER`)

- Activa el modo pergamino en la pestaña **Presentación** y elige entre 11 estilos nativos de ESO:
  - `Pergamino`, `Carta`, `Nota`, `Papel amarillento`, `Papel ensangrentado`, `Tablilla de piedra`, `Pergamino élfico`, `Piel de animal`, `Tablilla de metal`, `Papel de calco`, `Placa metálica`.
- **Pergamino Estructurado:** `LORE_READER` organiza el briefing en secciones con separadores: descripción de la misión, metadatos (`De:` / `Ubicación:`), casillas de objetivos (`[X]` / `[ ]` para objetivos, descubrimientos y diálogos obligatorios), líneas de **INFORMACIÓN RECOPILADA** (`[Diálogo]`, `[Alimentarse]`, `[Hipnotizar]`) y una sección **MISIÓN COMPLETADA** al finalizar la misión.
- **Acceso y Apertura Automática:** **Leer pergamino** se oculta en **Pendientes** hasta aceptar la misión (aceptar abre `LORE_READER` automáticamente si no estás en combate, interacción o diálogo). Los jugadores pueden reabrir el briefing o cualquier pergamino desbloqueado de diálogo/descubrimiento desde **PERGAMINOS DESBLOQUEADOS** o con el atajo **Abrir / Ciclar Pergaminos de Misión**.

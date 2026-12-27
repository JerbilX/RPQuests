---
status: accepted
date: 2026-12-26
decision-makers: [JerbilX, Antigravity]
supersedes: []
superseded-by: []
amends:
  - docs/adr/0014-areas-por-objetivo-mensajes-eliminacion-y-visibilidad-mapa.md
---

# 0026 - Flujo Ordenado Multi-Mapa (`v12`), Coordenadas Opcionales en Diálogos y Resolución de Mapa por Paso

## Contexto y Planteamiento del Problema
`ADR-0014` introdujo áreas de búsqueda individuales por objetivo manteniendo la restricción de **un único mapa por misión** (`quest.mapId` / `quest.zoneId` / `quest.mapName` fijados en la primera captura). A medida que los Masters diseñan misiones narrativas multi-etapa que combinan puntos de descubrimiento (`discoveries`), diálogos con NPCs (`dialogues`) y objetivos de combate o duelo (`targets`) a través de varias zonas, surgieron tres limitaciones estructurales:

1. **Ubicación raíz congelada por orden de autoría:** Si un autor construye los pasos en desorden (por ejemplo, captura primero un punto final y luego agrega el punto inicial en otra zona), `quest.mapId`, `quest.zoneId` y `quest.mapName` permanecen congelados en la primera captura histórica, y capturar un `target` en otro mapa descartaba los `targets` previos.
2. **Ausencia de orden transversal entre colecciones:** `discoveries`, `dialogues` y `targets` viven en arreglos separados sin una secuencia unificada que exprese el recorrido previsto de la misión ni permita reordenar pasos heterogéneos en el editor.
3. **Diálogos sin coordenadas de mapa y `[M]` con riesgo de spoiler:** Los diálogos solo persistían `zoneId` (y `poiIndex` opcional), sin `mapId`/`x`/`y`, y `WorldMapArea` priorizaba siempre `quest.mapId` global al pulsar `[M]`, pudiendo abrir el mapa de una etapa futura aunque existiera un paso previo pendiente en otra zona.

## Impulsores de la Decisión (Decision Drivers)
* **Misiones Multi-Mapa con Orden Explícito:** Permitir que `discoveries`, `dialogues` y `targets` coexistan en distintos mapas dentro de una misma misión bajo una secuencia unificada `flow` reordenable por el Master.
* **Garantía Anti-Spoiler (`ADR-0006`):** En modo jugador, pulsar `[M]` nunca debe abrir el mapa de un paso futuro mientras exista un paso previo pendiente con ubicación resoluble, ni exponer pines ocultos de descubrimiento cuando `showDiscoveryAreas == false`.
* **Evolución Limpia e Idempotente (`ADR-0013`):** Incrementar el esquema a `v12` con migración automática `v11 -> v12` sin pérdida de datos y manteniendo válidos los diálogos legados que solo disponen de `zoneId`.
* **Compatibilidad de Transporte (`RPQ3`):** Serializar `flow` y las coordenadas opcionales de diálogos dentro del presupuesto compacto de correo (`ShareCodec` / `BinaryCodec`) conservando lectura retrocompatible de payloads `v11` y anteriores.

## Opciones Consideradas
* **Opción 1: Reemplazar los tres arreglos (`discoveries`, `dialogues`, `targets`) por una única lista polimórfica de pasos.**
  * *Pro:* Orden implícito en una sola colección.
  * *Contra:* Cambio *breaking* masivo sobre trackers (`CombatTracker`, `DiscoveryTracker`, `DialogueInjector`, `CoopTracker`), `QuestLifecycle` y formato base de `RPQ3`, con alto riesgo de regresión sin beneficio funcional adicional.
* **Opción 2: Mantener las colecciones tipadas y agregar un índice ordenado `flow` (`v12`), coordenadas opcionales `mapId`/`x`/`y` en diálogos y resolución de mapa guiada por el primer paso pendiente (Elegida).**
  * *Pro:* Preserva intactos los trackers y reglas de victoria (`ADR-0025`), aísla el orden transversal en `flow`, permite migración `v11 -> v12` 100% determinista y extiende `RPQ3` mediante flags de extensión retrocompatibles.
  * *Contra:* `QuestDraftStore` debe mantener sincronizados los índices de `flow` ante altas, bajas y reordenamientos de cada colección.

## Decisión Adoptada
Opción elegida: **"Opción 2: Mantener las colecciones tipadas y agregar un índice ordenado `flow` (`v12`), coordenadas opcionales `mapId`/`x`/`y` en diálogos y resolución de mapa guiada por el primer paso pendiente"**, enmendando la restricción de mapa único por misión de `ADR-0014` (manteniendo vigentes el resto de las decisiones de `ADR-0014` sobre áreas por objetivo, preferencias locales `show*Areas` y mensajes de eliminación):

1. **Esquema `v12` y Arreglo Unificado `flow` (`Constants`, `QuestRecord`, `QuestMigration`):**
   * `Addon.Constants.QUEST_SCHEMA.CURRENT_VERSION` pasa de `11` a `12`.
   * Cada registro de misión y borrador incorpora `flow = { { kind = "discovery" | "dialogue" | "target", index = n }, ... }`.
   * **Invariante de consistencia:** `flow` contiene exactamente una referencia válida (`1 <= index <= #<colección>`) por cada elemento existente en `discoveries`, `dialogues` y `targets`, sin referencias huérfanas ni duplicadas.
   * **Migración `v11 -> v12` (`QuestMigration.SCHEMA_MIGRATORS[11]`):** Determinista e idempotente. Filtra entradas inválidas o duplicadas de `quest.flow` (si existiera) y anexa cualquier entidad faltante en orden canónico estable: `discoveries` (`1..#discoveries`), seguido de `dialogues` (`1..#dialogues`), seguido de `targets` (`1..#targets`).
2. **Coordenadas Opcionales en Diálogos (`DialogueInjector`, `QuestRuntime`, `QuestDraftStore`):**
   * Al iniciar conversación con un NPC (`OnChatterBegin`), se capturan opcionalmente `mapId` (`> 0`) y coordenadas normalizadas `x`, `y` (`[0, 1]`) del mapa actual del jugador junto a `zoneId` y `poiIndex`.
   * Los diálogos nuevos almacenan `mapId`, `x`, `y` opcionales; los diálogos legados sin `mapId`/`x`/`y` continúan siendo 100% válidos y usan `zoneId` como ubicación de respaldo.
3. **Sincronización de `flow` y Multi-Mapa en `QuestDraftStore`:**
   * Agregar una entidad anexa su `{ kind, index }` al final de `flow`; eliminar una entidad poda su entrada en `flow` y decrementa los `index` superiores del mismo `kind`; limpiar una colección poda todas las entradas de ese `kind`; reordenar dentro de una colección mantiene la consistencia de referencias, y `MoveDraftFlowStep(repo, flowIndex, delta, silent)` reordena pasos directamente en `flow`.
   * Capturar objetivos en mapas distintos conserva los objetivos existentes y registra `mapId` / `zoneId` / `mapName` por objetivo, eliminando el vaciado automático de `draft.targets` al cambiar de mapa.
   * Los campos raíz `mapId`, `zoneId` y `mapName` se recalculan como campos derivados a partir del primer paso en `flow` con ubicación conocida.
4. **Serialización Compacta `RPQ3` (`BinaryCodec`, `ShareCodec`):**
   * `PackQuestBinary` / `UnpackQuestBinary` utilizan los bits libres de `extFlags2` (`32`: coordenadas opcionales `mapId`/`x`/`y` de diálogos; `64`: secuencia `flow`; `128`: byte encadenado `extFlags3` con overrides cartográficos `mapId`/`mapZoneId`/`mapName` por objetivo cuando difieren de la raíz), manteniendo decodificación retrocompatible de códigos `v11` y previos (que sintetizan `flow` al pasar por `QuestMigration:MigrateQuestRecord`).
5. **Resolución de Mapa `[M]` por Paso y Pestaña `Flow` (`WorldMapArea`, `JournalDetailPane`, Editor):**
   * **Modo Jugador:** `[M]` resuelve el **primer paso pendiente en `flow` con ubicación conocida** (`mapId` directo, proyección de mundo o resolución de mapa por `zoneId` en diálogos/entidades sin `mapId`), avanzando automáticamente al completarse cada paso y respetando `ADR-0006` (sin revelar mapas futuros ni pines ocultos).
   * **Modo Editor:** Una pestaña unificada `Flow` lista todos los pasos según `flow`, permite reordenarlos (`Subir`/`Bajar`) y previsualizar en `[M]` el paso seleccionado (o el paso `#1` por defecto).

### Consecuencias
* **Positivas:**
  * Elimina el bloqueo de mapa congelado al editar misiones en desorden y habilita campañas narrativas multi-zona sin spoilers cartográficos.
  * Cero impacto destructivo sobre misiones `v1..v11` guardadas o compartidas por correo gracias al migrador idempotente `v11 -> v12`.
* **Negativas / Trade-offs:**
  * Toda mutación sobre `discoveries`, `dialogues` o `targets` en `QuestDraftStore` debe pasar por el normalizador/sincronizador de `flow` para preservar la invariante sin huérfanos ni duplicados, respaldado por tests unitarios dedicados.

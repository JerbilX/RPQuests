---
status: accepted
date: 2026-12-04
decision-makers: [JerbilX, Antigravity]
supersedes: []
superseded-by: []
amends:
  - docs/adr/0013-protocolo-versionado-de-esquema-y-migraciones-de-misiones.md
  - docs/adr/0016-limites-texto-y-entidades-presupuesto-correo.md
  - docs/adr/0021-visor-pergamino-lore-reader-y-esquema-v8.md
---

# 0022 - Pergaminos Desbloqueables en Diálogos de NPC (`LORE_READER`) y Esquema v9

## Contexto y Planteamiento del Problema
`ADR-0021` introdujo el soporte opcional de lectura de la misión completa en `LORE_READER` reutilizando `title` y `description`. Sin embargo, un diálogo inyectado en un NPC (`DialogueInjector.lua`) también puede representar la entrega física de una nota, carta o pista en pergamino cuando el jugador conversa con dicho NPC.

Este pergamino por diálogo tiene contenido propio (título, cuerpo y estilo `BOOK_MEDIUM_*`), debe permanecer oculto hasta que el jugador elija la opción de diálogo correspondiente, abrirse automáticamente en ese instante y quedar desbloqueado en el Diario (`JournalDetailPane`) para re-lectura posterior.

## Impulsores de la Decisión (Decision Drivers)
* **Reutilización de Catálogo y Visor (`ADR-0021`):** Reutilizar `Constants.PARCHMENT_MEDIUMS` (`BOOK_MEDIUM_*`) y `LORE_READER:Show(title, body, medium, true)` sin duplicar catálogos.
* **Esquema Versionado (`ADR-0013`):** Migrar determinísticamente misiones `v8 -> v9` inicializando los campos de pergamino por diálogo con valores seguros.
* **Presupuesto de Correo (`ADR-0016`):** Acotar las longitudes máximas por nota (`DIALOGUE_PARCHMENT_TITLE`, `DIALOGUE_PARCHMENT_BODY`) y omitir bytes en `RPQ3` cuando un diálogo no tenga pergamino habilitado.
* **Apertura Segura desde Interacción NPC:** Al elegir la opción de diálogo, `IsInteracting()` es verdadero porque el jugador está hablando con el NPC; por ello, la apertura automática desde diálogo debe respetar los guardas de combate (`IsUnitInCombat("player")`) y diálogos modales (`ZO_Dialogs_IsShowingDialog()`), sin bloquearse por `IsInteracting()`.

## Decisión Adoptada
1. **Esquema v9 (`CURRENT_SCHEMA_VERSION = 9`) y Estado por Diálogo:**
   * Cada entrada en `quest.dialogues` incorpora:
     * Configuración de autor: `parchmentEnabled` (bool, default `false`), `parchmentTitle` (string), `parchmentBody` (string) y `parchmentMedium` (ID de `PARCHMENT_MEDIUMS`, default `"scroll"`).
     * Estado de ejecución: `parchmentUnlocked` (bool, default `false`), activado al ejecutar el diálogo en `QuestRuntime:MarkDialogueTriggered` y reiniciado en `QuestLifecycle:ResetQuest`.
   * `QuestMigration.SCHEMA_MIGRATORS[8]` normaliza misiones `v8 -> v9` asegurando estos campos en cada entrada de `quest.dialogues`.
2. **Límites de Texto y Presupuesto de Correo (`ADR-0016`):**
   * `Constants.TEXT_LIMITS` define `DIALOGUE_PARCHMENT_TITLE = 60` y `DIALOGUE_PARCHMENT_BODY = 200`.
   * En `ShareCodec` (`RPQ3`), `extFlags2` reserva el bit `4` (`hasDlgParchments`). Si ningún diálogo tiene `parchmentEnabled == true`, se emiten `0` bytes adicionales. Si está activo, se escribe un bitset de `parchmentEnabled` sobre `dialogues` y, únicamente para los diálogos activos, su `wireId` (`1` byte), `parchmentTitle` y `parchmentBody`.
   * Una misión `4/10/4` en peor caso incompresible con `1` nota de pergamino al 100% (`60 + 200`) + `MAIL_ROLE_MESSAGE` (`300`) cabe en `<= 6` correos (`<= 4,104` caracteres). Para misiones con múltiples notas largas incompresibles, el contador dinámico de `JournalMailSendPane` (`MAIL_CHAR_COUNTER_OVER`) advierte y bloquea el envío antes de superar `6` partes.
3. **Flujo Runtime y Re-lectura en Diario:**
   * **Actualización 2026-12-30 (Issue #562):** Al elegir la opción de diálogo inyectada con `parchmentEnabled == true`, `DialogueInjector` muestra `responseText`, desbloquea `dialogue.parchmentUnlocked = true` vía `MarkDialogueTriggered` y **no** abre `LORE_READER` automáticamente para permitir leer primero la respuesta del NPC. En su lugar, actualiza dinámicamente `ZO_Interaction` para mostrar una opción separada de lectura (`DIALOGUE_READ_PARCHMENT_OPTION`, p. ej. `Leer: <título>`) respetando `MAX_CHATTER_OPTIONS`; al seleccionarla, llama a `Announcements:ShowDialogueParchment(quest, dialogue, { autoOpen = true, allowDuringInteraction = true })`. Si no hay espacio disponible antes de `CHATTER_GOODBYE`, el pergamino permanece accesible en el Diario sin error.
   * `JournalDetailPane` muestra una sección de pergaminos desbloqueados con botones individuales para re-leer cualquier nota cuya bandera `parchmentUnlocked == true`.
   * El flujo de apertura automática de pergaminos en puntos de descubrimiento (`DiscoveryTracker`) no cambia.

### Consecuencias
* **Positivas:**
  * Cero sobrecosto en `RPQ3` para misiones sin pergaminos por diálogo.
  * Compatibilidad total con `v1..v8` y con el visor nativo `LORE_READER`.
* **Negativas / Trade-offs:**
  * Misiones con 4 notas de pergamino simultáneas al 100% de entropía aleatoria pueden requerir compresión natural del texto o acortar contenido para mantenerse en `<= 6` correos.

---
status: accepted
date: 2026-12-09
decision-makers: [JerbilX, Antigravity]
supersedes: []
superseded-by: []
amends:
  - docs/adr/0013-protocolo-versionado-de-esquema-y-migraciones-de-misiones.md
  - docs/adr/0016-limites-texto-y-entidades-presupuesto-correo.md
  - docs/adr/0021-visor-pergamino-lore-reader-y-esquema-v8.md
  - docs/adr/0022-pergaminos-desbloqueables-en-dialogos-npc.md
---

# 0024 - Pergaminos Desbloqueables en Puntos de Descubrimiento y Esquema v11

## Contexto y Planteamiento del Problema
`ADR-0022` introdujo pergaminos desbloqueables por diálogo en `quest.dialogues`. En diseño de misiones RP también resulta habitual encontrar una nota o pergamino al alcanzar una ubicación física (`quest.discoveries`), sin necesidad de un NPC intermediario.

## Impulsores de la Decisión (Decision Drivers)
* **Paridad con ADR-0022:** Reutilizar el mismo modelo de campos (`parchmentEnabled`, `parchmentMedium`, `parchmentTitle`, `parchmentBody`, `parchmentUnlocked`), límites de texto (`DIALOGUE_PARCHMENT_TITLE = 60`, `DIALOGUE_PARCHMENT_BODY = 200`), catálogo `Constants.PARCHMENT_MEDIUMS` y visor `LORE_READER`.
* **Esquema Versionado (`ADR-0013`):** Migrar determinísticamente `v10 -> v11` inicializando los campos de pergamino en cada entrada de `quest.discoveries`.
* **Presupuesto de Correo (`ADR-0016`):** Cero sobrecosto en `RPQ3` cuando ningún punto de descubrimiento tiene pergamino habilitado, usando el bit `16` de `extFlags2` (`hasDiscParchments`).

## Decisión Adoptada
1. **Esquema v11 (`CURRENT_VERSION = 11`):**
   * Cada entrada en `quest.discoveries` incorpora `parchmentEnabled` (bool, default `false`), `parchmentMedium` (ID de `PARCHMENT_MEDIUMS`, default `"scroll"`), `parchmentTitle` (string), `parchmentBody` (string) y `parchmentUnlocked` (bool, default `false`).
   * `QuestMigration.SCHEMA_MIGRATORS[10]` normaliza `v10 -> v11` sobre `quest.discoveries`.
   * `QuestRuntime:MarkDiscoveryTriggered` marca `point.parchmentUnlocked = true` la primera vez que se descubre un punto con `parchmentEnabled == true`; `QuestLifecycle:ResetQuest` y `QuestExchange:ShareCoopQuest` lo reinician a `false`.
2. **Códec `RPQ3`:**
   * `extFlags2` reserva el bit `16` (`hasDiscParchments`). Si está activo y `#discoveries > 0`, se escribe un bitset de `parchmentEnabled` y, para cada punto activo, `wireId` (`1` byte), `parchmentTitle` y `parchmentBody`.
3. **Runtime, Ciclo y UI:**
   * `DiscoveryTracker:EvaluatePlayerPosition` abre `LORE_READER` automáticamente (`autoOpen = true`) al descubrir por primera vez un punto con `parchmentEnabled == true`.
   * `Announcements:GetAvailableParchments` y `CycleQuestParchments` incluyen pergaminos desbloqueados de `discoveries`, y `JournalDetailPane` los lista junto a los de diálogos para re-lectura.
   * El Editor (`JournalEditorSections` / `JournalEditorPane`) incorpora un sub-acordeón de pergamino en la sección de Puntos de Descubrimiento.

### Consecuencias
* **Positivas:** Cero bytes adicionales en `RPQ3` para misiones sin pergaminos en descubrimientos y experiencia unificada con los pergaminos de diálogo.
* **Negativas / Trade-offs:** Puntos con textos largos consumen presupuesto de correo (`<= 6` partes), mitigado por el contador dinámico de `JournalMailSendPane`.

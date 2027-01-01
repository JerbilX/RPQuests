---
status: accepted
date: 2027-01-01
decision-makers: [JerbilX, Antigravity]
supersedes: []
superseded-by: []
amends:
  - docs/adr/0007-dialogos-inyectados-en-npcs-nativos.md
---

# 0030 - Diálogos Secuenciales y Elecciones Canónicas Irreversibles por NPC

## Contexto y Planteamiento del Problema
Hasta ahora, `RPQuest` solo permitía una única entrada de diálogo por NPC en cada misión:
- `QuestDraftStore:AddDraftDialogue` rechazaba duplicados por `npcName` + `zoneId` (`ALERT_DIALOGUE_DUPLICATE`).
- `DialogueInjector` registraba el estado visto/leído usando `questId:npcName:lower()` en lugar de una clave por entrada/nodo.

Se requiere soportar múltiples pasos de diálogo en un mismo NPC con dos comportamientos:
1. **Secuencial:** una sola línea visible a la vez; tras responderla, el NPC avanza a la siguiente línea configurada.
2. **Elección canónica irreversible (2 opciones):** el NPC presenta ambas opciones simultáneas; al elegir una, la decisión persiste en el estado activo de la misión y la otra rama no vuelve a ofrecerse.

Las dependencias cruzadas entre distintos NPCs (#224) quedan explícitamente fuera de alcance. De acuerdo con `ADR-0028` (misiones efímeras), no se exige retrocompatibilidad con misiones de versiones anteriores.

## Impulsores de la Decisión (Decision Drivers)
* **Mínimo Impacto y Reutilización:** Conservar `quest.dialogues` como arreglo plano para reutilizar sin cambios estructurales `QuestFlow`, `Parchments`, `VampireFeed`, `Mesmerize`, `Announcements` y `ShareCodec`.
* **Aislamiento por NPC:** Todas las secuencias y elecciones canónicas se resuelven dentro del mismo `(npcName, zoneId)`.
* **Presupuesto Dinámico de Correo:** Codificar `choiceGroup` de forma dispersa (flag + bitset + strings) en `extFlags3` para no agregar bytes a misiones sin elecciones.

## Decisión Adoptada
1. **Extensión del Esquema de Diálogos (`quest.dialogues[i]`):**
   * Se permite múltiples entradas para el mismo NPC en `quest.dialogues` (se elimina el rechazo por duplicado).
   * Nuevo campo opcional persistente/serializable: `choiceGroup` (`string` o `nil`).
     * Si es `nil` o vacío: paso **secuencial** del NPC.
     * Si no es vacío: opción perteneciente a una **elección canónica irreversible** de hasta 2 entradas para el mismo `(npcName, zoneId, choiceGroup)`.
   * Nuevo campo de estado activo (no serializable, limpiado al reiniciar): `lockedOut` (`boolean`).
2. **Resolución en Tiempo de Ejecución (`QuestRuntime` y `DialogueInjector`):**
   * `FindDialoguesForActiveQuest` selecciona el primer paso pendiente (`executed ~= true` y `lockedOut ~= true`) del NPC:
     * Si no tiene `choiceGroup`, devuelve solo ese paso.
     * Si tiene `choiceGroup`, devuelve hasta 2 opciones pendientes del mismo NPC y grupo.
     * Si no quedan pasos pendientes, devuelve el último paso ejecutado.
   * `MarkDialogueTriggered` marca `executed = true` en la opción elegida y, si tiene `choiceGroup`, marca `lockedOut = true` en las demás opciones del mismo NPC y grupo.
   * `DialogueInjector` usa `questId:dialogueIndex` como clave de estado visto y refresca las opciones de chatter (`UpdateChatterOptions`) al avanzar paso, bloquear una rama o desbloquear pergamino.
3. **Finalización y Reinicio (`QuestLifecycle`):**
   * Un paso con `lockedOut == true` se considera resuelto a efectos de objetivos obligatorios (`IsDialogueCompleted`).
   * `ResetQuest` limpia `lockedOut = false` junto con `executed`, `executedMethod`, `parchmentUnlocked` y `vampireAltUnlocked`.
4. **Codificación (`ShareCodecExtensions`):**
   * Se asigna el bit `2` de `extFlags3` (`hasDlgChoiceGroups`). Cuando está activo, se escribe un bitset de longitud `#dialogues` seguido de los strings `choiceGroup` presentes.

## Consecuencias
* **Positivas:**
  * Permite narrativas secuenciales y bifurcaciones irreversibles arbitrarias (ej. paso 1 → elección 2A/2B → paso 3) en un mismo NPC con cambios mínimos.
  * Cero sobrecosto en el payload `RPQ3` cuando no se usan elecciones canónicas.
* **Negativas / Trade-offs:**
  * Las opciones `choiceGroup` solo aplican al mismo NPC; condiciones entre distintos NPCs quedan diferidas a #224.

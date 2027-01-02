---
status: accepted
date: 2027-01-01
decision-makers: [JerbilX, Antigravity]
supersedes: []
superseded-by: []
amends:
  - docs/adr/0022-pergaminos-desbloqueables-en-dialogos-npc.md
  - docs/adr/0023-alternativa-vampirica-dialogos-feed-rastro-y-esquema-v10.md
  - docs/adr/0030-dialogos-secuenciales-y-elecciones-canonicas-por-npc.md
---

# 0031 - Consolidación de Elecciones Irreversibles, Vampire Feed y Pergaminos por NPC

## Contexto y Planteamiento del Problema
Tras introducir elecciones canónicas irreversibles (`choiceGroup`, `ADR-0030`), coexistieron tres mecánicas sobre las entradas planas de `quest.dialogues`:
- `Deliver Parchment` (`ADR-0022`): `parchmentEnabled`, `parchmentTitle`, `parchmentBody`, `parchmentMedium`, `parchmentUnlocked`.
- `Vampire Feed` (`ADR-0023`): `vampireAltEnabled`, `vampireAltText`, `vampireAltUnlocked`.
- `Irreversible choice` / secuencias multi-paso (`ADR-0030`): `choiceGroup`, `lockedOut`.

La inspección del código actual evidencia cuatro desalineaciones concretas:
1. **`FindPendingVampireFeedDialogue` (`src/QuestRuntime.lua`):** devuelve el *primer* paso pendiente con `vampireAltEnabled == true`, no el *último* paso de una secuencia.
2. **`MarkDialogueTriggered` (`src/QuestRuntime.lua`):** al resolver por `viaVampireAlt == true`, bloquea (`lockedOut = true`) solo a la hermana del mismo `choiceGroup`, pero no a los pasos intermedios anteriores del mismo NPC.
3. **Desbloqueo de pergamino en Feed (`src/QuestRuntime.lua`):** usa `if viaVampireAlt then ... elseif dialogue.parchmentEnabled == true then dialogue.parchmentUnlocked = true end`, dejando `parchmentUnlocked` en `false` cuando se resuelve por *Vampire Feed*.
4. **Editor de Diálogos (`src/JournalEditorPane.lua`, `src/JournalEditorSections.lua`):** `RefreshDialogueDropdown` colapsa ambas opciones (`idxA` y `idxB`) de un `choiceGroup` en un único paso con `tab.selectedDialogueIndex = idxA`. Como resultado, la sub-pestaña `Deliver Parchment` **no permite editar ni configurar el pergamino de la opción `B`**, y no distingue visualmente qué controles aplican al *paso* y cuáles a la *opción*.

Las dependencias cruzadas entre distintos NPCs (#224) quedan explícitamente fuera de alcance.

## Reglas de Diseño Definidas por el Arquitecto
1. **`Deliver Parchment`:** se mantiene independiente por opción (`A` y `B` pueden entregar o no pergamino propio).
2. **Exclusión mutua `Vampire Feed` / `Irreversible choice` (enmienda #601):** a nivel de misión, `Vampire Feed` y las elecciones irreversibles son mutuamente excluyentes. Si la misión tiene al menos un diálogo con `choiceGroup` activo (no vacío), el editor deshabilita `Vampire Feed` y el runtime no resuelve diálogos por *Feed*; si la misión tiene al menos un diálogo con `vampireAltEnabled == true`, el editor deshabilita `Irreversible choice`. Los datos ya cargados en un borrador mixto no se borran. La regla anterior de sorteo aleatorio entre las opciones de un `choiceGroup` queda retirada (reemplazada por #601).
3. **Caso borde multi-paso con `Vampire Feed`:** si el NPC tiene pasos posteriores y el *Feed* está habilitado, el *Feed* resuelve dando el **último paso** (resolución). Si ese último paso es una elección irreversible, no es elegible para *Feed* por la exclusión mutua anterior.

## Contratos de Diseño Propuestos

### 1. Alcance de `vampireAltEnabled` / `vampireAltText`: Nivel de Paso (anclado en `idxA`)
* **Modelo de datos:** se conserva sin cambios en `quest.dialogues[i]` (`vampireAltEnabled`, `vampireAltText`).
* **Autoría en el Editor:** para un `choiceGroup`, la configuración de *Vampire Feed* es **a nivel de paso** y el editor siempre lee/escribe sobre la entrada ancla `idxA` (consistente con la vista actual colapsada).
* **Resolución en Runtime:** una misión con al menos un `choiceGroup` activo no es elegible para *Feed*: `FindPendingVampireFeedDialogue` devuelve `nil`. Para el resto de los pasos, el texto mostrado usa `entry.vampireAltText` o cae a `response` según `ADR-0023`.
* **Por qué esta opción:** evita duplicar el formulario de *Vampire Feed* para `A` y `B`, impide estados ambiguos donde solo una rama admite *Feed*, y **no requiere cambios en `ShareCodecExtensions.lua` (`RPQ3`)**.

### 2. Resolución Multi-Paso y Selección Aleatoria por `Vampire Feed`
* `QuestRuntime:FindPendingVampireFeedDialogue` primero descarta la misión si contiene algún `choiceGroup` activo (exclusión mutua). Si no, agrupa todas las entradas pendientes (`executed ~= true` y `lockedOut ~= true`) del mismo `(npcName, zoneId)` preservando su orden en `quest.dialogues`.
* El candidato a resolver es el **último paso pendiente** del NPC:
  * Si la última entrada pendiente es un paso secuencial (sin `choiceGroup`), solo es elegible si tiene `vampireAltEnabled == true`.
  * Las entradas con `choiceGroup` no son elegibles para *Feed* (exclusión mutua a nivel de misión).
  * Si el último paso pendiente **no** tiene `vampireAltEnabled == true`, el *Feed* no resuelve pasos anteriores (evita saltar la resolución si el autor no la habilitó para *Feed*).
* Al ejecutarse `QuestRuntime:MarkDialogueTriggered(repo, questId, dialogueIndex, { viaVampireAlt = true, method = "feed" })`:
  * La entrada elegida queda con `executed = true`, `executedMethod = "feed"` y `vampireAltUnlocked = true` (si `vampireAltEnabled == true` en esa entrada o en el grupo).
  * Si pertenece a un `choiceGroup`, la opción no elegida queda `lockedOut = true`.
  * **Pasos intermedios:** toda entrada pendiente anterior del mismo `(npcName, zoneId)` (ya sea secuencial o parte de un `choiceGroup` previo) se marca con `lockedOut = true` (manteniendo `executed = false`).
  * Como `QuestLifecycle:IsDialogueCompleted` ya evalúa `dlg.executed == true or dlg.lockedOut == true`, los pasos intermedios omitidos **no bloquean `AreAllObjectivesCompleted`** ni agregan pistas no vistas a *Information Gathered*.
  * `QuestLifecycle:ResetQuest` ya limpia `lockedOut = false` junto con `executed`, `executedMethod`, `parchmentUnlocked` y `vampireAltUnlocked`.

### 3. Interacción de `Vampire Feed` con `parchmentUnlocked`
* **Estado actual:** `MarkDialogueTriggered` solo marca `parchmentUnlocked = true` cuando `viaVampireAlt ~= true` (es decir, conversación normal o `method = "mesmerize"`).
* **Decisión aprobada:** **sí desbloquea** — cuando `Vampire Feed` resuelve un diálogo con `parchmentEnabled == true`, también se marca `parchmentUnlocked = true` (desacoplando el `elseif` de `viaVampireAlt` en `QuestRuntime:MarkDialogueTriggered`).
  * *Justificación:* mantiene coherencia con la mecánica de obtención del objeto/pista de la rama elegida (recuperar la nota del objetivo) y hace que la configuración de `Deliver Parchment` sea efectiva independientemente del método de resolución.

### 4. Ajuste de UI en el Editor de Diálogos (coordinado con #566)
Sin cambiar el dropdown global de pasos (`RefreshDialogueDropdown`), aclarar visualmente el alcance en las tres sub-pestañas:
* **`Dialogue` (Paso + Opción):** mantiene `Required` e `Irreversible choice` (alcance *paso*), bloques `Option A` / `Option B` cuando `choiceGroup` está activo, y `Announcement` (alcance *paso*).
* **`Vampire Feed` (Alcance: Paso):** añadir una nota breve visible de alcance y exclusión mutua (en multi-paso resuelve el último paso; `Vampire Feed` y las elecciones irreversibles son mutuamente excluyentes por misión, por lo que el toggle se deshabilita con un aviso localizado si la misión tiene algún `choiceGroup` activo). Los controles continúan ligados a `idxA`.
* **`Deliver Parchment` (Alcance: Opción):** cuando `choiceGroup` está activo, mostrar un selector compacto `[ Option A | Option B ]` en la cabecera de la sub-pestaña que alterna el índice destino (`idxA` o `idxB`) para `parchmentEnabled`, `parchmentMedium`, `parchmentTitle` y `parchmentBody`, indicando visualmente si cada opción tiene un pergamino activo.

### 5. Impacto en `ShareCodecExtensions.lua` (`RPQ3`)
* **Sin cambios en el formato binario ni en `CURRENT_SCHEMA_VERSION`.**
* Los bloques opcionales existentes siguen siendo suficientes:
  * `extFlags2` bit `4` (`hasDlgParchments`) — ya es por entrada (`A` y `B` independientes).
  * `extFlags2` bit `8` (`hasDlgVampireAlts`) — solo se serializa para `idxA` cuando el editor lo mantiene a nivel de paso (`0` bytes duplicados).
  * `extFlags3` bit `2` (`hasDlgChoiceGroups`) — sin cambios.

## Issues de Implementación Atómicas Derivadas
**Nota (#601):** la regla de sorteo aleatorio sobre `choiceGroup` queda retirada y reemplazada por la exclusión mutua a nivel de misión entre `Vampire Feed` y las elecciones irreversibles. El alcance restante de la issue 1 se mantiene sin la selección aleatoria de ramas `choiceGroup`.

Una vez aprobado este ADR, se proponen las siguientes issues independientes:
1. **`feat(dialogue): resolve vampire feed on last step and parchment unlock` (Runtime + Tests):** actualizar `FindPendingVampireFeedDialogue` y `MarkDialogueTriggered` en `src/QuestRuntime.lua`, desacoplar `parchmentUnlocked` de `viaVampireAlt`, y cubrir: paso único, desbloqueo de pergamino en *Feed*, multi-paso saltando al último paso y `lockedOut` en pasos intermedios sin bloquear `AreAllObjectivesCompleted`.
2. **`feat(ui): add Option A/B selector for dialogue parchments and scope labels` (Editor UI + Locales):** agregar selector `[ Option A | Option B ]` en la sub-pestaña `Deliver Parchment` de `src/JournalEditorSections.lua` / `src/JournalEditorPane.lua`, etiquetas claras de alcance (*step* vs *option*), y coordinación visual con la épica #566.
3. **Verificación de `ShareCodecExtensions.lua` (solo si aplica):** no se requiere issue dedicada salvo que el Arquitecto opte por normalización explícita al serializar `vampireAlt*` o cambios de esquema.

## Consecuencias
* **Positivas:**
  * Elimina la imposibilidad actual de configurar un pergamino en la opción `B` de una elección irreversible.
  * Unifica el comportamiento de *Vampire Feed* en secuencias multi-paso sin modificar `RPQ3` ni la versión de esquema, y evita configuraciones ambiguas entre *Feed* y elecciones irreversibles mediante exclusión mutua a nivel de misión.
  * Reutiliza `lockedOut = true` y `QuestLifecycle:IsDialogueCompleted` sin añadir nuevos campos de estado.
* **Negativas / Trade-offs:**
  * Si el autor marca *Feed* en un paso intermedio pero no en el último paso, el *Feed* no resolverá el NPC hasta que el paso final tenga *Feed* habilitado (se mitiga con la nota de alcance en el editor).

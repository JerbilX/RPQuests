---
status: accepted
date: 2026-12-04
decision-makers: [JerbilX, Antigravity]
supersedes: []
superseded-by: []
amends:
  - docs/adr/0013-protocolo-versionado-de-esquema-y-migraciones-de-misiones.md
  - docs/adr/0016-limites-texto-y-entidades-presupuesto-correo.md
---

# 0021 - Visor de Pergamino Nativo (`LORE_READER`), Catálogo `BOOK_MEDIUM_*` y Esquema v8

## Contexto y Planteamiento del Problema
`RPQuest` permite redactar y compartir misiones de rol con título y descripción narrativa. Para reforzar la inmersión sin romper la vista estándar del Diario, se requiere soportar opcionalmente la lectura de la misión en el visor nativo de libros/pergaminos de ESO (`LORE_READER:Show(title, body, medium, showTitle)`), permitiendo elegir el estilo visual (`BOOK_MEDIUM_*`) desde el editor, abrirlo automáticamente al aceptar/recibir (salvo en combate o con otra ventana modal/interacción abierta) y reabrirlo manualmente desde el panel de detalle.

Este cambio debe respetar:
1. El protocolo de versionado y migración de esquema de `ADR-0013` (`CURRENT_VERSION` y `QuestMigration`).
2. El presupuesto estricto de texto y correo de 6 partes (`<= 4,104` caracteres en peor caso `4/10/4`) establecido en `ADR-0016`.

## Impulsores de la Decisión (Decision Drivers)
* **Presupuesto de Correo Intacto (`ADR-0016`):** No duplicar el cuerpo narrativo con un segundo campo de texto largo que pueda desbordar el límite de 6 correos multiparte.
* **Esquema Versionado Limpio (`ADR-0013`):** Toda misión antigua (`v1..v7`) debe migrar de forma determinista y sin pérdida de datos al esquema `v8`.
* **No Interrupción en Juego:** La apertura automática al aceptar/recibir no debe interrumpir combate (`IsUnitInCombat("player")`) ni modales/interacciones activas (`IsInteracting()`, `ZO_Dialogs_IsShowingDialog()`), manteniendo siempre disponible la apertura manual desde `JournalDetailPane`.

## Opciones Consideradas
* **Opción 1: Añadir un campo de texto separado `parchmentText` en el esquema y códec.**
  * *Pro:* Permite un texto distinto del de la descripción del Diario.
  * *Contra:* Duplica el presupuesto de texto en `ShareCodec`, comprometiendo el límite de 6 correos en peor caso de `ADR-0016` y añadiendo fricción en el editor.
* **Opción 2: Reutilizar `title` y `description` existentes + `parchmentEnabled` (bool) y `parchmentMedium` (ID de catálogo) en esquema v8 y 1 byte en `RPQ3` (Elegida).**
  * *Pro:* Cero sobrecosto de texto (`TITLE = 80`, `DESCRIPTION = 250` ya garantizados por `ADR-0016`), solo 1 bit en `extFlags2` + 1 byte `wireId` en `ShareCodec` cuando está habilitado, y 0 bytes cuando está deshabilitado.
  * *Contra:* El texto del pergamino coincide con la descripción de la misión en el Diario.

## Decisión Adoptada
Opción elegida: **"Opción 2: Reutilizar `title` y `description` + `parchmentEnabled` y `parchmentMedium` en esquema v8"**, con las siguientes especificaciones:

1. **Catálogo `Constants.PARCHMENT_MEDIUMS`:**
   * Centralizado en `src/Constants.lua` con `id` canónico (string), `wireId` compacto (`1..11`), `localeKey` y constante nativa `BOOK_MEDIUM_*`:
     `scroll` (`BOOK_MEDIUM_SCROLL`), `letter` (`BOOK_MEDIUM_LETTER`), `note` (`BOOK_MEDIUM_NOTE`), `yellowed_paper` (`BOOK_MEDIUM_YELLOWED_PAPER`), `bloody_yellowed_paper` (`BOOK_MEDIUM_BLOODY_YELLOWED_PAPER`), `stone_tablet` (`BOOK_MEDIUM_STONE_TABLET`), `elven_scroll` (`BOOK_MEDIUM_ELVEN_SCROLL`), `animal_skin` (`BOOK_MEDIUM_ANIMAL_SKIN`), `metal_tablet` (`BOOK_MEDIUM_METAL_TABLET`), `rubbing_paper` (`BOOK_MEDIUM_RUBBING_PAPER`), `metal` (`BOOK_MEDIUM_METAL`).
2. **Esquema v8 (`CURRENT_VERSION = 8`) y Migración (`ADR-0013`):**
   * `QuestRecord` y `QuestDraftStore` incorporan `parchmentEnabled` (`false` por defecto) y `parchmentMedium` (`"scroll"` por defecto).
   * `QuestMigration.SCHEMA_MIGRATORS[7]` normaliza misiones `v7 -> v8` asignando `parchmentEnabled = (quest.parchmentEnabled == true)` y un `parchmentMedium` válido del catálogo.
3. **Serialización Compacta en `ShareCodec` (`RPQ3`):**
   * `extFlags2` reserva el bit `2` (`parchmentEnabled`). Si está activo, se escribe 1 byte (`BinaryCodec:WriteByte`) con el `wireId` del estilo; si está desactivado, no se emiten bytes adicionales.
4. **Apertura Automática Segura y Botón Manual:**
   * `Announcements:ShowQuestParchment(quest, options)` invoca `LORE_READER:Show(quest.title, quest.description, medium, true)` cuando `quest.parchmentEnabled == true`.
   * En modo `autoOpen = true` (al aceptar o recibir por correo), omite la apertura si `IsUnitInCombat("player")`, `IsInteracting()` o `ZO_Dialogs_IsShowingDialog()` son verdaderos.
   * `JournalDetailPane` expone un botón dedicado (`btnReadParchment`) visible siempre que la misión tenga `parchmentEnabled == true`, permitiendo abrir/re-leer el pergamino en cualquier momento.

### Consecuencias
* **Positivas:**
  * Preserva el cumplimiento estricto de los 6 correos en peor caso (`<= 4,104` caracteres) de `ADR-0016`.
  * Mantiene intacta la vista normal del Diario y no interrumpe combate ni interacciones activas.
* **Negativas / Trade-offs:**
  * El contenido del pergamino comparte el límite de `TEXT_LIMITS.DESCRIPTION` (`250` caracteres) con la descripción de la misión en el Diario.

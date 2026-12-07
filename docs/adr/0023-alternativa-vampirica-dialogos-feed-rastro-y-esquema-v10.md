---
status: accepted
date: 2026-12-07
decision-makers: [JerbilX, Antigravity]
supersedes: []
superseded-by: []
amends:
  - docs/adr/0007-dialogos-inyectados-en-npcs-nativos.md
  - docs/adr/0008-codec-compacto-rpq3-lzss-base85.md
  - docs/adr/0013-protocolo-versionado-de-esquema-y-migraciones-de-misiones.md
  - docs/adr/0016-limites-texto-y-entidades-presupuesto-correo.md
  - docs/adr/0022-pergaminos-desbloqueables-en-dialogos-npc.md
---

# 0023 - Alternativa Vampírica en Diálogos (Mesmerize, Feed) y Esquema v10

## Contexto y Planteamiento del Problema
En *The Elder Scrolls Online*, cuando el jugador se encuentra en **Vampiro Etapa 4**, los NPCs rechazan la interacción de diálogo antes de abrir la ventana de conversación (`EVENT_CHATTER_BEGIN`), disparando `EVENT_CLIENT_INTERACT_RESULT` con `CLIENT_INTERACT_RESULT_FEARFUL_VAMPIRE` o `CLIENT_INTERACT_RESULT_SHUNNED_FEARFUL_VAMPIRE`. Aunque `Issue #416` introdujo un aviso reactivo inicial, el jugador seguía bloqueado cuando el NPC no admitía *Mesmerize* (ciudadanos comunes vulnerables).

Además, EsoUI no expone una función nativa `CanUnitBeMesmerized(unitTag)` ni un `ActionResult` exclusivo para *Vampire Feed* (que desde *Update 26 / Greymoor* ejecuta letalmente al NPC mediante una sinergia de sigilo). Se requiere definir un modelo de datos retrocompatible (`v10` y `RPQ3`), una regla determinista de clasificación para las variantes de rechazo (Mesmerize > Feed > Fallback, sin añadir fricción de puntos espaciales por diálogo al Master) y contratos claros entre `DialogueInjector`, `CombatTracker`, `Announcements` y `JournalDetailPane`.

## Impulsores de la Decisión (Decision Drivers)
* **Compatibilidad con APIs Oficiales de EsoUI:** Clasificar NPCs y detectar *Vampire Feed* usando únicamente funciones públicas documentadas (`IsUnitAttackable`, `GetUnitCaption`, `GetUnitReaction`, `IsUnitLivestock`, `IsUnitJusticeGuard`, `IsUnitInvulnerableGuard`, `EVENT_SYNERGY_ABILITY_CHANGED`, `GetCurrentSynergyInfo`, `GetSynergyInfoAtIndex`, `GetAbilityIcon`) de forma independiente del idioma del cliente.
* **Retrocompatibilidad en Esquema y `RPQ3` (`ADR-0008`, `ADR-0013`, `ADR-0016`):** Emitir `0` bytes extra en `RPQ3` cuando ningún diálogo habilite la alternativa vampírica, manteniendo intacto el presupuesto de 6 correos multiparte y la lectura de códigos existentes.
* **Baja Fricción para el Master y Registro Directo en el Diario:** Evitar captura espacial extra por NPC; el *Feed* emite un mensaje estilo *Discovery Point* (banner pequeño + chat) y registra la pista obtenida directamente en la sección **Information Gathered** del Diario.

## Opciones Consideradas
* **Opción 1: Mantener un punto espacial por diálogo (*Vampire Trace*) + apertura de pergamino `LORE_READER` al hacer *Feed*.**
  * *Pro:* Cubre NPCs invulnerables sin oficio con un punto de mapa dedicado.
  * *Contra:* Introduce alta fricción al crear misiones y mezcla la mecánica ágil de *Feed* con un pergamino modal.
* **Opción 2: Extender cada entrada de `quest.dialogues` en esquema v10 (`vampireAltEnabled`, `vampireAltText`, `vampireAltUnlocked`) con bloque opcional `extFlags2` bit `8` en `RPQ3` y prioridad contextual Mesmerize > Feed > Fallback (Elegida).**
  * *Pro:* Mantiene encapsulada la alternativa junto a cada NPC de diálogo, cuesta `0` bytes cuando está desactivada, y entrega la pista obtenida por *Feed* como mensaje estilo *Discovery Point* registrado en **Information Gathered**.
  * *Contra:* Incrementa `CURRENT_VERSION` a `10` y requiere coordinación entre `DialogueInjector`, `CombatTracker` y `Announcements`.

## Decisión Adoptada
Opción elegida: **"Opción 2: Extender cada entrada de `quest.dialogues` en esquema v10 con bloque opcional `extFlags2` bit `8` en `RPQ3` y prioridad contextual Mesmerize > Feed > Fallback"**, con las siguientes especificaciones:

1. **Esquema v10 (`QUEST_SCHEMA.CURRENT_VERSION = 10`) y Migración (`ADR-0013`):**
   * Cada diálogo en `quest.dialogues` incorpora:
     * Configuración de autor: `vampireAltEnabled` (`bool`, default `false`) y `vampireAltText` (`string`, límite `TEXT_LIMITS.DIALOGUE_VAMPIRE_ALT_TEXT = 200`).
     * Estado de ejecución: `vampireAltUnlocked` (`bool`, default `false`), reiniciado en `QuestLifecycle:ResetQuest`.
   * `QuestMigration.SCHEMA_MIGRATORS[9]` migra determinísticamente registros `v9 -> v10`.
2. **Empaquetado Binario Compacto (`ShareCodec` `RPQ3`):**
   * En `ShareCodec`, `extFlags2` reserva el bit `8` (`hasDlgVampireAlts`). Si ningún diálogo tiene `vampireAltEnabled == true`, se emiten `0` bytes adicionales. Si está activo, se escribe el bitset de `vampireAltEnabled` y, para cada diálogo habilitado, `vampireAltText`.
3. **Prioridad de Variantes ante Rechazo Vampírico (`DialogueInjector` / `Announcements`):**
   * Al recibir `CLIENT_INTERACT_RESULT_FEARFUL_VAMPIRE` o `CLIENT_INTERACT_RESULT_SHUNNED_FEARFUL_VAMPIRE` sobre un diálogo pendiente, se inspecciona `"reticleover"` cuando coincide con `interactTargetName`:
     1. **Prioridad 1 — Mesmerize:** NPC invulnerable (`not IsUnitAttackable`) no guardia con oficio (`GetUnitCaption("reticleover") ~= ""`).
     2. **Prioridad 2 — Vampire Feed:** NPC vulnerable/alimentable (`IsUnitAttackable`, no jugador/aliado/guardia/ganado) cuando `dialogue.vampireAltEnabled == true`.
     3. **Fallback:** Aviso general `CSA_CATEGORY_LARGE_TEXT` cuando el NPC no admite *Mesmerize* ni *Feed* aplicable.
4. **Resolución por *Vampire Feed* y Registro en el Diario:**
   * `CombatTracker` detecta *Vampire Feed* de forma independiente del idioma combinando el icono de `GetAbilityIcon(abilityId)` (`vampire` + `feed`) en `EVENT_COMBAT_EVENT` (`ACTION_RESULT_DIED` / `ACTION_RESULT_DIED_XP`) con el seguimiento de sinergia activa en `EVENT_SYNERGY_ABILITY_CHANGED` (`GetCurrentSynergyInfo` / `GetSynergyInfoAtIndex`), excluyendo muertes por armas comunes o *Blade of Woe*.
   * Al resolverse el diálogo mediante `MarkDialogueTriggered(questId, dialogueIndex, { viaVampireAlt = true })`, se marca `vampireAltUnlocked = true`, se emite un mensaje estilo *Discovery Point* (`emitDiscoveryStyleMessage` con `vampireAltText` o `response` como respaldo) y la información queda registrada en la sección **Information Gathered** del Diario.

### Consecuencias
* **Positivas:**
  * Elimina bloqueos de progresión en Vampiro Etapa 4 sobre ciudadanos vulnerables sin añadir fricción espacial al autor.
  * Cero sobrecosto de bytes en `RPQ3` cuando la alternativa vampírica no se utiliza.
* **Negativas / Trade-offs:**
  * La clasificación de *Mesmerize* se apoya en `not IsUnitAttackable` + `GetUnitCaption ~= ""` ante la ausencia de un predicado nativo en EsoUI.

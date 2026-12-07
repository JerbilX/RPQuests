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

# 0023 - Alternativa Vampírica en Diálogos (Mesmerize, Feed, Rastro Vampírico) y Esquema v10

## Contexto y Planteamiento del Problema
En *The Elder Scrolls Online*, cuando el jugador se encuentra en **Vampiro Etapa 4**, los NPCs rechazan la interacción de diálogo antes de abrir la ventana de conversación (`EVENT_CHATTER_BEGIN`), disparando `EVENT_CLIENT_INTERACT_RESULT` con `CLIENT_INTERACT_RESULT_FEARFUL_VAMPIRE` o `CLIENT_INTERACT_RESULT_SHUNNED_FEARFUL_VAMPIRE`. Aunque `Issue #416` introdujo un aviso reactivo inicial, el jugador seguía bloqueado en misiones de diálogo (incluido `Addon Showcase I` en `TutorialQuest`) cuando el NPC no admitía *Mesmerize* (ciudadanos comunes vulnerables) o era un NPC invulnerable sin oficio hipnotizable.

Además, EsoUI no expone una función nativa `CanUnitBeMesmerized(unitTag)` ni un `ActionResult` exclusivo para *Vampire Feed* (que desde *Update 26 / Greymoor* ejecuta letalmente al NPC mediante una sinergia de sigilo). Se requiere definir un modelo de datos retrocompatible (`v10` y `RPQ3`), una regla determinista de clasificación para las variantes de rechazo y contratos claros entre `DialogueInjector`, `CombatTracker`, `DiscoveryTracker`, `Announcements` y `WorldMapArea`.

## Impulsores de la Decisión (Decision Drivers)
* **Compatibilidad con APIs Oficiales de EsoUI:** Clasificar NPCs y detectar *Vampire Feed* usando únicamente funciones públicas documentadas (`IsUnitAttackable`, `GetUnitCaption`, `GetUnitReaction`, `IsUnitLivestock`, `IsUnitJusticeGuard`, `IsUnitInvulnerableGuard`, `EVENT_SYNERGY_ABILITY_CHANGED`, `GetCurrentSynergyInfo`, `GetSynergyInfoAtIndex`, `GetAbilityIcon`) de forma independiente del idioma del cliente.
* **Retrocompatibilidad en Esquema y `RPQ3` (`ADR-0008`, `ADR-0013`, `ADR-0016`):** Emitir `0` bytes extra en `RPQ3` cuando ningún diálogo habilite la alternativa vampírica, manteniendo intacto el presupuesto de 6 correos multiparte y la lectura de códigos existentes.
* **No Revelación Prematura del Rastro Vampírico:** El punto espacial opcional (*Rastro vampírico* / *Vampire Trace*) solo debe activarse en `DiscoveryTracker` y mostrarse al jugador en `WorldMapArea` después de producirse el rechazo vampírico sobre ese NPC.

## Opciones Consideradas
* **Opción 1: Activar el Rastro vampírico desde el inicio de la misión como un punto de descubrimiento ordinario.**
  * *Pro:* Reutiliza `quest.discoveries` sin estado adicional por diálogo.
  * *Contra:* Permite resolver accidentalmente el diálogo antes de intentar hablar con el NPC (incluso sin ser Vampiro Etapa 4) y mezcla puntos de descubrimiento narrativos con fallbacks de diálogo.
* **Opción 2: Extender cada entrada de `quest.dialogues` en esquema v10 (`vampireAltEnabled`, `vampireAltText`, `vampireAltPoint` + estado runtime) con bloque opcional `extFlags2` bit `8` en `RPQ3` y prioridad contextual Mesmerize > Feed > Rastro vampírico (Elegida).**
  * *Pro:* Mantiene encapsulada la alternativa junto a cada NPC de diálogo, cuesta `0` bytes cuando está desactivada, activa el *Rastro vampírico* exclusivamente tras el rechazo en Etapa 4 y desbloquea el texto alternativo en `LORE_READER` y en el Diario.
  * *Contra:* Incrementa `CURRENT_VERSION` a `10` y requiere coordinación entre `DialogueInjector`, `CombatTracker` y `DiscoveryTracker`.

## Decisión Adoptada
Opción elegida: **"Opción 2: Extender cada entrada de `quest.dialogues` en esquema v10 con bloque opcional `extFlags2` bit `8` en `RPQ3` y prioridad contextual Mesmerize > Feed > Rastro vampírico"**, con las siguientes especificaciones:

1. **Esquema v10 (`QUEST_SCHEMA.CURRENT_VERSION = 10`) y Migración (`ADR-0013`):**
   * Cada diálogo en `quest.dialogues` incorpora:
     * Configuración de autor: `vampireAltEnabled` (`bool`, default `false`), `vampireAltText` (`string`, límite `TEXT_LIMITS.DIALOGUE_VAMPIRE_ALT_TEXT = 200`) y `vampireAltPoint` (`table|nil` con `{ zoneId, worldX, worldY, worldZ, mapId, x, y, radius, poiIndex, masterPoiCompleted }`, radio por defecto `DISCOVERY_RADIUS.TINY = 800`).
     * Estado de ejecución: `vampireTraceActive` (`bool`, default `false`) y `vampireAltUnlocked` (`bool`, default `false`), reiniciados en `QuestLifecycle:ResetQuest`.
   * `QuestMigration.SCHEMA_MIGRATORS[9]` migra determinísticamente registros `v9 -> v10`.
2. **Empaquetado Binario Compacto (`BinaryCodec` y `ShareCodec` `RPQ3`):**
   * `BinaryCodec` centraliza `WriteWorldPoint` y `ReadWorldPoint` para puntos espaciales (reutilizado por `discoveries` y `vampireAltPoint`).
   * En `ShareCodec`, `extFlags2` reserva el bit `8` (`hasDlgVampireAlts`). Si ningún diálogo tiene `vampireAltEnabled == true`, se emiten `0` bytes adicionales. Si está activo, se escribe el bitset de `vampireAltEnabled` y, para cada diálogo habilitado, `vampireAltText`, un byte de flags de punto/POI y opcionalmente el `WorldPoint` + `poiIndex`.
3. **Prioridad de Variantes ante Rechazo Vampírico (`DialogueInjector` / `Announcements`):**
   * Al recibir `CLIENT_INTERACT_RESULT_FEARFUL_VAMPIRE` o `CLIENT_INTERACT_RESULT_SHUNNED_FEARFUL_VAMPIRE` sobre un diálogo pendiente, se inspecciona `"reticleover"` cuando coincide con `interactTargetName`:
     1. **Prioridad 1 — Mesmerize:** NPC invulnerable (`not IsUnitAttackable`) no guardia con oficio (`GetUnitCaption("reticleover") ~= ""`), priorizando siempre el aviso de *Mesmerize* incluso si tiene *Rastro vampírico* configurado.
     2. **Prioridad 2 — Vampire Feed:** NPC vulnerable/alimentable (`IsUnitAttackable`, no jugador/aliado/guardia/ganado) cuando `dialogue.vampireAltEnabled == true`.
     3. **Prioridad 3 — Rastro vampírico (*Vampire Trace*):** Cuando no aplican las anteriores y el diálogo tiene `vampireAltEnabled == true` con `vampireAltPoint` válido; activa `dialogue.vampireTraceActive = true` y emite anuncio estilo discovery point (banner pequeño + chat).
     4. **Fallback:** Aviso general `CSA_CATEGORY_LARGE_TEXT` cuando el NPC no admite *Mesmerize* y el diálogo no tiene alternativa aplicable.
4. **Resolución por *Vampire Feed*, *Rastro Vampírico* y `TutorialQuest`:**
   * `CombatTracker` detecta *Vampire Feed* de forma independiente del idioma combinando el icono de `GetAbilityIcon(abilityId)` (`vampire` + `feed`) en `EVENT_COMBAT_EVENT` (`ACTION_RESULT_DIED` / `ACTION_RESULT_DIED_XP`) con el seguimiento de sinergia activa en `EVENT_SYNERGY_ABILITY_CHANGED` (`GetCurrentSynergyInfo` / `GetSynergyInfoAtIndex`), excluyendo muertes por armas comunes o *Blade of Woe*.
   * `DiscoveryTracker` evalúa `vampireAltPoint` únicamente mientras `dialogue.vampireTraceActive == true` y `dialogue.executed ~= true`.
   * Ambas vías resuelven el diálogo mediante `MarkDialogueTriggered(questId, dialogueIndex, { viaVampireAlt = true })`, desbloquean `vampireAltUnlocked = true` para re-lectura en el Diario/ciclo de pergaminos y abren `LORE_READER` con `vampireAltText`.
   * `TutorialQuest` (`Addon Showcase I`) habilita `vampireAltEnabled = true` y `vampireAltText` localizado en sus dos diálogos (Lanobert y Rodolphe).

### Consecuencias
* **Positivas:**
  * Elimina bloqueos de progresión en Vampiro Etapa 4 tanto en ciudadanos vulnerables como en NPCs invulnerables, incluido el tutorial integrado.
  * Cero sobrecosto de bytes en `RPQ3` cuando la alternativa vampírica no se utiliza.
* **Negativas / Trade-offs:**
  * La clasificación de *Mesmerize* se apoya en `not IsUnitAttackable` + `GetUnitCaption ~= ""` ante la ausencia de un predicado nativo en EsoUI.

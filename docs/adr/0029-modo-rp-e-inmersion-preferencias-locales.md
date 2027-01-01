---
status: accepted
date: 2027-01-01
decision-makers: [JerbilX, Antigravity]
supersedes: []
superseded-by: []
---

# 0029 - Modo RP e Inmersión por Defecto en Zona de Misión Activa

## Contexto y Planteamiento del Problema
Durante misiones de RP en `RPQuest`, los jugadores requieren opciones de inmersión adicionales sin imponer cambios destructivos ni bloquear la interfaz nativa:
1. Ocultar los fragmentos estándar del HUD del juego de forma legal y reversible (`fragment:SetHiddenForReason("RPQuest_RpMode", true)`), manteniendo visibles las notificaciones/pergaminos propios de `RPQuest` (`LORE_READER`, `CENTER_SCREEN_ANNOUNCE`, countdown cooperativo) y la interacción (`E`).
2. Ocultar la identidad de todos los NPCs (nameplates, barras de vida, nivel, marco `reticleover`, texto contextual de retícula y título de ventana de diálogo) para evitar *spoilers* en objetivos de búsqueda o eliminación.

Las preferencias de inmersión pertenecen exclusivamente al jugador local (`SavedVariables.settings`). El Master no emite recomendaciones (`recommendRpMode` / `recommendHideNpcIdentity` eliminados): el jugador decide libremente si las apaga o mantiene encendidas. Dado `ADR-0028`, las misiones en desarrollo son efímeras y no se requieren migraciones de retrocompatibilidad.

## Impulsores de la Decisión (Decision Drivers)
* **Preferencias Locales Activas por Defecto:** `rpModeEnabled` y `hideNpcIdentity` viven exclusivamente en `SavedVariables.settings` con valor por defecto `true` y nunca se serializan en `ShareCodec`.
* **Acotadas a Misión Activa y Sus Zonas:** Los efectos solo se aplican cuando existe una misión activa de `RPQuest` y el jugador se encuentra en alguno de los mapas/zonas de esa misión (`quest.mapId`, `quest.zoneId` y los mapas/zonas de sus `targets`, `discoveries` y `dialogues`). Si una misión activa no define ningún mapa ni zona, los efectos aplican mientras esté activa.
* **Restauración Garantizada Sin Mutar Preferencias:** Al salir de la zona de la misión, finalizar, abandonar la misión, recargar la UI o cerrar sesión, el juego vuelve al estado vanilla tal como lo tenía configurado el jugador, **sin** modificar `rpModeEnabled` ni `hideNpcIdentity` en `SavedVariables.settings`.
* **Sin Spoilers Inversos:** El ocultamiento de identidad NPC aplica a todos los NPCs mientras el efecto esté activo, no solo al objetivo de la misión.
* **Evolución Simple (`ADR-0028`):** No se agregan migraciones retrocompatibles ni capas defensivas para payloads antiguos ni se mantienen recomendaciones del Master (`recommendRpMode`, `recommendHideNpcIdentity`).

## Decisión Adoptada
1. **Módulo `src/ImmersionManager.lua`:** Centraliza el ciclo de vida de ambos modos de inmersión, la evaluación de ámbito (`GetActiveQuest()` + `IsPlayerInQuestZone(quest)`), el ocultamiento reversible de fragmentos HUD (`SetHiddenForReason("RPQuest_RpMode", ...)`), el snapshot/restauración de `SETTING_TYPE_NAMEPLATES`, y la suscripción a eventos de cambio de zona, salida/recarga y cambios de misión activa.
2. **Preferencias Locales en `SavedVariables.settings`:**
   * `rpModeEnabled = true` (nunca serializado en `ShareCodec`), con toggle en `JournalDetailPane` y keybind opcional `RPQUEST_TOGGLE_RP_MODE` en `Bindings.xml`.
   * `hideNpcIdentity = true` (nunca serializado en `ShareCodec`), con toggle en `JournalDetailPane`.
3. **Sin Recomendaciones del Master:** Se eliminan `recommendRpMode` y `recommendHideNpcIdentity` de `QuestRecord`, `QuestDraftStore`, `ShareCodec`, `ShareCodecExtensions`, `JournalEditorSections`, `JournalEditorPane`, `JournalDetailSections` y traducciones (`lang/*`).
4. **Feedback Visible Sin APIs Privadas:** No se utiliza `TopLevelWindow:SetDrawWhenGuiHidden` (método `private` prohibido para addons que dispara `SCRIPT VIOLATION`) ni `SetGuiHidden("ingame", ...)`. Al ocultar únicamente fragmentos estándar de `hudscene.lua`, los avisos y pergaminos de `RPQuest` permanecen visibles de forma nativa.
5. **Puntos Nativos para Ocultar Identidad NPC (alcance #573):**
   * `SETTING_TYPE_NAMEPLATES` (`NAMEPLATE_TYPE_ENEMY_NPC_*`, `NEUTRAL_NPC_*`, `FRIENDLY_NPC_*`).
   * Marco `UnitFrames:GetFrame("reticleover")` (nombre, barra de vida y nivel).
   * Texto contextual de retícula (`interactContext`).
   * `titleControl` en la ventana de diálogo nativa (keyboard y gamepad).

## Consecuencias
* **Positivas:**
  * Experiencia de inmersión activa por defecto durante misiones, pero sin interferir fuera de una misión activa o en zonas ajenas.
  * Las preferencias del jugador se conservan intactas tras finalizar, abandonar o cerrar sesión.
  * Modelo de misión y códec más simples al eliminar recomendaciones del Master.
  * Bajo acoplamiento: los hooks, la evaluación de zona y las restauraciones quedan encapsulados en un único módulo de inmersión.
* **Negativas / Trade-offs:**
  * Solo aplica al cliente local con `RPQuest` instalado.
  * Addons de terceros de *unit frames* que lean `GetUnitName("reticleover")` directamente quedan fuera de alcance.
  * `TopLevelWindow:SetDrawWhenGuiHidden` fue eliminado tras verificarse en vivo que dispara `SCRIPT VIOLATION` en el cliente de ESO; los fragmentos de HUD ocultados con `SetHiddenForReason("RPQuest_RpMode", ...)` deben verificarse en vivo (`/reloadui`).
  * `EVENT_PLAYER_DEACTIVATED` también se dispara durante pantallas de carga / cambios de zona; restaurar la GUI y los overrides de NPC ante este evento evita dejar la interfaz alterada tras transiciones, y `EVENT_PLAYER_ACTIVATED` / `EVENT_ZONE_CHANGED` re-evalúan y reaplican si corresponde.

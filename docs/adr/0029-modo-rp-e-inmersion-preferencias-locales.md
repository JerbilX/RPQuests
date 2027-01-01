---
status: accepted
date: 2027-01-01
decision-makers: [JerbilX, Antigravity]
supersedes: []
superseded-by: []
---

# 0029 - Modo RP e Inmersión con Recomendación del Master y Preferencias Locales

## Contexto y Planteamiento del Problema
Durante misiones de RP en `RPQuest`, los jugadores y Masters requieren opciones de inmersión adicionales sin imponer cambios destructivos ni bloquear la interfaz nativa:
1. Ocultar la GUI nativa completa del juego (`SetGuiHidden("ingame", true)`) manteniendo visibles únicamente los avisos y pergaminos propios de `RPQuest` (`TopLevelWindow:SetDrawWhenGuiHidden(true)`).
2. Ocultar la identidad de todos los NPCs (nameplates, barras de vida, nivel, marco `reticleover`, texto contextual de retícula y título de ventana de diálogo) para evitar *spoilers* en objetivos de búsqueda o eliminación.

Siguiendo `ADR-0014` (`recommendHideMapAreas` vs. preferencias locales en `SavedVariables.settings`), el creador de la misión puede emitir recomendaciones opcionales, pero el jugador conserva siempre la potestad local. Dado `ADR-0028`, las misiones en desarrollo son efímeras y no se requieren migraciones de retrocompatibilidad.

## Impulsores de la Decisión (Decision Drivers)
* **Separación Master vs. Jugador (`ADR-0014`):** Las recomendaciones (`recommendRpMode`, `recommendHideNpcIdentity`) viajan en el `QuestRecord` / `ShareCodec`; las preferencias locales (`rpModeEnabled`, `hideNpcIdentity`) viven exclusivamente en `SavedVariables.settings` con valor por defecto `false` y nunca se serializan.
* **Restauración Garantizada:** Cualquier ocultamiento de la GUI nativa o alteración de `SETTING_TYPE_NAMEPLATES` debe guardar el estado previo y restaurarlo al desactivar el modo, finalizar o abandonar la misión activa, cerrar sesión o recargar la UI.
* **Sin Spoilers Inversos:** El ocultamiento de identidad NPC aplica a todos los NPCs, no solo al objetivo de la misión.
* **Evolución Simple (`ADR-0028`):** No se agregan migraciones retrocompatibles ni capas defensivas para payloads antiguos.

## Decisión Adoptada
1. **Módulo `src/ImmersionManager.lua` (o equivalente cohesivo):** Centraliza el ciclo de vida de ambos modos de inmersión, el snapshot/restauración de `SetGuiHidden("ingame", ...)` y `SETTING_TYPE_NAMEPLATES`, y la suscripción a eventos de salida/recarga y fin de misión.
2. **Recomendaciones en `QuestRecord` / `ShareCodec` / Editor:**
   * `recommendRpMode` (bool opcional, `false` por defecto).
   * `recommendHideNpcIdentity` (bool opcional, `false` por defecto).
3. **Preferencias Locales en `SavedVariables.settings`:**
   * `rpModeEnabled = false` (nunca serializado en `ShareCodec`), con toggle en `JournalDetailPane` y keybind opcional `RPQUEST_TOGGLE_RP_MODE` en `Bindings.xml`.
   * `hideNpcIdentity = false` (nunca serializado en `ShareCodec`), con toggle en `JournalDetailPane`.
4. **Feedback Visible con GUI Oculta:** Los overlays/pergaminos de `Announcements` configuran `SetDrawWhenGuiHidden(true)` cuando el método está disponible.
5. **Puntos Nativos para Ocultar Identidad NPC (alcance #573):**
   * `SETTING_TYPE_NAMEPLATES` (`NAMEPLATE_TYPE_ENEMY_NPC_*`, `NEUTRAL_NPC_*`, `FRIENDLY_NPC_*`).
   * Marco `UnitFrames:GetFrame("reticleover")` (nombre, barra de vida y nivel).
   * Texto contextual de retícula (`interactContext`).
   * `titleControl` en la ventana de diálogo nativa (keyboard y gamepad).

## Consecuencias
* **Positivas:**
  * Experiencia de inmersión opcional, reversible y segura frente a salidas/recargas.
  * Consistencia total con `ADR-0014` y `ADR-0028`.
  * Bajo acoplamiento: los hooks y restauraciones quedan encapsulados en un único módulo de inmersión.
* **Negativas / Trade-offs:**
  * Solo aplica al cliente local con `RPQuest` instalado.
  * Addons de terceros de *unit frames* que lean `GetUnitName("reticleover")` directamente quedan fuera de alcance.
  * `TopLevelWindow:SetDrawWhenGuiHidden` figura como `private` en la referencia API de EsoUI; su comportamiento exacto debe verificarse en pruebas en vivo (`/reloadui`).
  * `EVENT_PLAYER_DEACTIVATED` también se dispara durante pantallas de carga / cambios de zona; restaurar la GUI y limpiar `rpModeEnabled` ante este evento prioriza evitar dejar la interfaz oculta accidentalmente tras transiciones o recargas.

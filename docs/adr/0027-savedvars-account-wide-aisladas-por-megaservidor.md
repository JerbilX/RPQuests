---
status: accepted
date: 2026-12-29
decision-makers: [JerbilX, Antigravity]
supersedes: []
superseded-by: []
amends:
  - docs/adr/0012-savedvars-account-wide-y-migracion-por-personaje.md
---

# 0027 - SavedVariables Account-Wide Aisladas por Megaservidor (`profile = GetWorldName()`)

## Contexto y Planteamiento del Problema
`ADR-0012` fijó `ZO_SavedVars:NewAccountWide(svName, svVersion, nil, defaults)` con `profile = nil`, por lo que `ZO_SavedVars` persiste todo bajo `_G[svName]["Default"][@DisplayName]["$AccountWide"]`.

El cliente live comparte el mismo archivo de `SavedVariables` entre megaservidores (`NA Megaserver`, `EU Megaserver`; el `PTS` usa su propia carpeta de cliente, por lo que `GetWorldName()` solo lo aísla de forma adicional), mientras que los personajes y la bandeja de correo de cada megaservidor son independientes. En consecuencia, NA, EU y PTS comparten y pisan `activeQuestId`, progreso de misiones recibidas, `completed`, `ingestedMailIds`, `deliveries` y `worldProfiles` de una misma cuenta. La revisión automática de Baertram en ESOUI (2026-12-28, `RPQuest-2.2.0.zip`, `RPQuest.lua:20`) lo señaló como *"SV overwrites accross servers"* (Issue #541).

## Impulsores de la Decisión (Decision Drivers)
* **Alineación con el ámbito real del correo:** el correo es account-wide *dentro* de un megaservidor; los datos de misiones deben tener ese mismo alcance.
* **Cero pérdida de datos:** usuarios existentes no deben perder misiones ni progreso al actualizar.
* **Mecanismo nativo:** usar el parámetro `profile` estándar de `ZO_SavedVars` sin manipular su estructura interna en lecturas/escrituras normales.

## Opciones Consideradas
* **Opción 1: Mantener `profile = "Default"`.**
  * *Contra:* mantiene la corrupción cruzada entre megaservidores.
* **Opción 2: Namespace manual por mundo dentro del bucket `$AccountWide`.**
  * *Contra:* obliga a reencaminar todo acceso de `QuestRepository` y duplica lo que `profile` ya resuelve.
* **Opción 3: `profile = GetWorldName()` con migración única no destructiva desde `"Default"` (Elegida).**
  * *Pro:* aislamiento nativo por megaservidor con un cambio de una línea en la inicialización.
  * *Contra:* los datos legacy se copian a cada megaservidor en su primer inicio de sesión tras actualizar (ver Consecuencias).

## Decisión Adoptada
Opción elegida: **"Opción 3"**.

1. **Inicialización:** `ZO_SavedVars:NewAccountWide(svName, svVersion, nil, defaults, GetWorldName())` en `RPQuest.lua`.
2. **Migración legacy (`QuestMigration:MigrateLegacyDefaultProfile`):**
   * Se ejecuta antes de `MigrateCharacterSavedVars` y solo si `savedVars.migratedLegacyDefaultProfile` no está marcado; el flag se marca en la primera ejecución por megaservidor (exista o no data legacy).
   * Copia profundamente todas las claves de `_G[svName]["Default"][@DisplayName]["$AccountWide"]` (excepto `version`) al bucket del megaservidor activo, solo si la versión legacy es `>= svVersion` (replicando el borrado por versión de `ZO_SavedVars`).
   * No modifica ni borra el bucket `"Default"`, que queda como respaldo.
   * Rechaza de forma explícita (`error`) un `profile` vacío o igual a `"Default"`.
3. **Migración por personaje (`ADR-0012`):** se mantiene leyendo los buckets `["Default"][@DisplayName][characterId]`; los personajes ya registrados en `migratedCharacterIds` (copiado desde el bucket legacy) no se vuelven a migrar.

*(El resto de `ADR-0012` — persistencia account-wide, reglas de fusión por personaje y `activeQuestId` compartido entre alts del mismo megaservidor — permanece vigente).*

### Consecuencias
* **Positivas:**
  * NA, EU y PTS mantienen progreso, correos ingeridos, entregas y perfiles de mundo independientes.
  * Migración automática, idempotente y sin pérdida de datos.
* **Negativas / Trade-offs:**
  * Como el origen real de los datos legacy por megaservidor es desconocido, cada megaservidor recibe una copia completa del bucket `"Default"` en su primer inicio de sesión; misiones legacy de otro servidor pueden aparecer duplicadas y deben eliminarse manualmente.
  * El bucket `"Default"` permanece en el archivo de `SavedVariables` como respaldo (crecimiento de tamaño acotado y único).

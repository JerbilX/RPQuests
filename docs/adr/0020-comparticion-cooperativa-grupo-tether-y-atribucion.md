---
status: accepted
date: 2026-12-01
decision-makers: [JerbilX, Antigravity]
supersedes: ["0010-comparticion-grupo-y-objetivos-compartidos.md"]
superseded-by: []
amends:
  - docs/adr/0011-flujo-solo-correo-1-a-1-y-eliminacion-codigos-manuales.md
  - docs/adr/0015-separacion-ciclo-de-vida-y-estado-de-resolucion.md
---

# 0020 - Compartición Cooperativa en Grupo, Monitoreo de Proximidad (Tether) y Atribución al Completar

## Contexto y Planteamiento del Problema
Bajo `ADR-0011`, las misiones creadas por un Master se envían 1-a-1 por correo in-game a un jugador destinatario (`Jugador A`). Sin embargo, ciertos contratos de roleplay están pensados para resolverse en equipo: el autor desea habilitar explícitamente (`allowCoop = true`, deshabilitado por defecto) que el receptor original (`Jugador A`) comparta la misión recibida con su grupo estándar de ESO (`2` a `4` jugadores, es decir, `1` a `3` compañeros dentro de `60 m`) sin permitir cadenas de re-compartición ni saturar el buzón del Master con reportes duplicados.

Mientras el grupo permanece conectado, la experiencia cooperativa exige mantener la cohesión física dentro del alcance real del *combat log* de ESO (`60 m`), con una ventana de gracia (`15 s`) para absorber pantallas de carga o puertas antes de declarar un fallo solidario estricto, mientras que una desconexión o salida del grupo desacopla limpiamente el progreso a modo individual. Al completar la misión, `Jugador A` debe acreditar en su reporte `RPQC1` al Master los nombres de personaje de los compañeros que completaron la misión junto a él.

## Impulsores de la Decisión (Decision Drivers)
* **Control explícito del Autor (`allowCoop = false` por defecto):** El modo cooperativo solo se habilita cuando el Master lo activa en la misión; las copias recibidas por compañeros (`isCoopCopy = true`) nunca pueden volver a compartirse ni envían correos al Master.
* **Protección Anti-Spam del Correo de ESO:** Limitar la compartición a grupos estándar de ESO (`<= 4` jugadores, máximo `3` compañeros online a `<= 60 m` al compartir) y reiniciar el progreso de objetivos a `0` al compartir (bloqueando si `wasDetected == true`) para evitar abusos de progreso previo en solitario.
* **Tether Simétrico y Tolerante a Cargas (`60 m` + `15 s`):** Evitar falsos fallos al cruzar puertas/instancias, aplicando fallo solidario estricto si tras `15 s` continuos siguen online en el mismo grupo a `> 60 m` (o en distinta zona/instancia), y pasando a avance individual si el compañero o anfitrión sale del grupo o se desconecta.
* **Extensibilidad Binaria `RPQ3` y Retrocompatibilidad `RPQC1` (`ADR-0008`, `ADR-0013`):** Preservar espacio de flags futuros en `RPQ3` introduciendo un byte de continuación `extFlags2` en el bit 7 (`128`) de `extFlags`, evolucionar el esquema a `v7` (`v6 -> v7`) y extender `RPQC1` sin invalidar firmas ni comprobantes previos.

## Opciones Consideradas
* **Opción 1: Compartición manual por `@DisplayName` individual y reportes `RPQC1` independientes de cada compañero al Master.**
  * *Pro:* Reutiliza sin cambios el panel de envío 1-a-1.
  * *Contra:* Obliga a escribir cuentas manualmente, permite compartir a distancia fuera de grupo, y genera múltiples correos `RPQC1` hacia el Master pisando `lastResult`/`resolution` de una misión que fue enviada a un único destinatario.
* **Opción 2: Compartición directa al grupo estándar en rango (`[RPQuest:Coop]`), módulo dedicado `CoopTracker` (`60 m` + `15 s`) y atribución consolidada de compañeros en el reporte `RPQC1` de `Jugador A` (Elegida).**
  * *Pro:* Cero tipeo manual, validación inmediata de grupo (`2..4`) y distancia (`<= 60 m`), copias locales silenciosas en los compañeros (`isCoopCopy`), simetría determinista del tether sin tráfico extra y atribución limpia en un único correo `RPQC1` del portador original.
  * *Contra:* Incrementa el esquema de misiones a `v7` y requiere coordinar `CoopTracker` con `CombatTracker` y `DiscoveryTracker`.

## Decisión Adoptada
Opción elegida: **"Opción 2: Compartición directa al grupo estándar en rango (`[RPQuest:Coop]`), módulo dedicado `CoopTracker` (`60 m` + `15 s`) y atribución consolidada en `RPQC1`"**, reemplazando formalmente `ADR-0010` y enmendando `ADR-0011` y `ADR-0015`:

1. **Modelo de Dominio y Esquema `v7` (`src/Constants.lua`, `src/QuestMigration.lua`, `src/QuestRecord.lua`, `src/QuestDraftStore.lua`):**
   * `QUEST_SCHEMA.CURRENT_VERSION` sube a `7` con `SCHEMA_MIGRATORS[6]` (`v6 -> v7`), inicializando de forma no destructiva `allowCoop = false` y `isCoopCopy = false`.
   * Metadatos cooperativos en misiones recibidas:
     * En `Jugador A` (anfitrión): `coopPartners = { { accountName = "@...", characterName = "...", detached = false }, ... }`.
     * En `Jugador B..D` (compañeros): `isCoopCopy = true`, `sharedByAccount = "@PlayerA"`, `sharedByCharacterName = "CharA"`, `coopDetached = false`.
2. **Serialización `RPQ3` (`extFlags2`) y Firma Canónica (`src/ShareCodec.lua`):**
   * El bit 7 (`128`) de `extFlags` actúa como indicador de continuación `hasExtFlags2`, escribiendo a continuación `extFlags2` donde el bit 0 (`1`) codifica `allowCoop == true` (`0` bytes extra cuando `allowCoop == false`, dejando los bits `1..7` libres para futuras extensiones).
   * `BuildQuestPayloadString` añade un sufijo condicional solo cuando `allowCoop == true`, conservando intactas todas las firmas `RPQC1` de misiones con `allowCoop == false`.
   * `EncodeResultCode` / `DecodeCompletion` (`RPQC1`) incorpora el séptimo campo opcional `coopPartnerNames` (`;` separado con `EscapeField`) para transportar los nombres de personaje de los compañeros acreditados.
3. **Transporte Cooperativo (`src/MailTransport.lua`, `src/MailInbox.lua`, `src/QuestExchange.lua`):**
   * Acción **"Share with Group"** en `Jugador A`: exige misión `received` activa (`allowCoop == true`, `not isCoopCopy`, `not isTutorial`, `not completed`, `not failed`, `not wasDetected`), grupo de `2..4` jugadores (`1..3` compañeros humanos online) todos en la misma zona/instancia y a `<= 60 m` (`6000` unidades). Al compartir, reinicia el progreso de objetivos locales de `A` a `0` y encola correos con asunto `[RPQuest:Coop] <Title>` (o `[RPQuest:Coop i/N] <Title>`).
   * `MailInbox` detecta `[RPQuest:Coop]` y marca la misión importada con `isCoopCopy = true`, `sharedByAccount` y `sharedByCharacterName`.
   * `MailTransport` suprime el envío automático de correos `RPQC1` (`Accepted`, `Rejected`, `Completed`, `Failed`) cuando `quest.isCoopCopy == true`.
4. **Monitoreo de Proximidad (`src/CoopTracker.lua`) y Objetivos Grupales (`src/CombatTracker.lua`, `src/DiscoveryTracker.lua`):**
   * `CoopTracker` evalúa cada `1000 ms` únicamente cuando la misión activa tiene vínculo cooperativo vigente:
     * **Salida del grupo o desconexión:** Si un compañero sale del grupo o pasa a `IsUnitOnline == false`, queda marcado como `detached = true` en `Jugador A` (sin hacer fallar a `A`, pero excluyéndolo de objetivos grupales y del crédito final `RPQC1`). En `Jugador B`, si `Jugador A` sale del grupo o se desconecta, `coopDetached = true` y `B` continúa con avance individual.
     * **Tether estricto estando online en grupo (`60 m` = `6000` unidades + `15 s` de gracia):** Si el compañero vinculado (o `A` visto desde `B`) sigue online en el grupo pero supera `60 m` o difiere de zona/instancia, se emite alerta visual y corre una ventana de `15 s`; si no regresan a `<= 60 m` antes de expirar y siguen online en el grupo, la misión transiciona a `Failed` solidariamente (`FinalizeFailedQuest`).
   * `CombatTracker` acepta `COMBAT_UNIT_TYPE_GROUP` y `DiscoveryTracker` evalúa posiciones de miembros cooperativos vinculados que estén online en el grupo a `<= 60 m`.

### Consecuencias
* **Positivas:**
  * Soporta grupos cooperativos de `2` a `4` jugadores con cero fricción de UI, protección anti-spam de correo y atribución exacta de compañeros en el Diario del Master.
  * El byte de continuación `extFlags2` preserva la escalabilidad futura del formato binario `RPQ3`.
* **Negativas / Trade-offs:**
  * Incremento de versión de esquema a `v7`; los diálogos NPC, duelos 1v1 y recompensas de justicia siguen evaluándose por jugador debido al aislamiento de eventos de EsoUI.

### Enmienda: Compartición Asincrónica por `@Cuenta`, Recepción Universal, Tether al Primer Encuentro y Temporizador HUD (Issue #448)
* **Envío asincrónico a `@Cuenta` y eliminación del requisito de rango/grupo al compartir (`src/MailTransport.lua`, `src/JournalActions.lua`, `src/JournalDetailPane.lua`):**
  * Se habilita compartir una misión cooperativa (`allowCoop == true`) tanto mediante la acción rápida al grupo actual (`SendCoopQuestToGroup`, hasta `4` jugadores humanos / `3` compañeros sin exigir misma zona, instancia ni `<= 60 m`) como ingresando manualmente de `1` a `3` `@Cuentas` (`COOP.MAX_PARTNERS`, `SendCoopQuestToAccounts`) sin exigir estar agrupado al momento de enviar los correos `[RPQuest:Coop]`.
* **Recepción válida para cualquier rol, incluido Master (`src/MailInbox.lua`, `src/QuestExchange.lua`, `src/QuestLifecycle.lua`, `src/QuestRepository.lua`):**
  * Todo correo `[RPQuest:Coop]` se importa siempre como registro independiente con `role = "received"`, `lifecycle = "received"` e `isCoopCopy = true`, permitiendo que un jugador con misiones `PREPARED`/`SENT` (incluso el propio autor de la misión original) acepte, active y complete su copia cooperativa sin colisionar con sus borradores/contratos enviados ni auto-activar misiones `PREPARED` al eliminar una misión activa.
* **Activación diferida del tether al primer encuentro en rango (`src/CoopTracker.lua`, `src/QuestExchange.lua`, `src/QuestRecord.lua`, `src/ShareCodec.lua`):**
  * Al compartir y al importar una copia cooperativa, cada vínculo nace en estado *"esperando encuentro"* (`p.encountered = false` en `coopPartners` del anfitrión; `coopEncountered = false` en la copia `isCoopCopy`).
  * Mientras un vínculo permanece esperando encuentro, `CoopTracker` no inicia la ventana de gracia de `15 s` ni marca `detached = true` / `coopDetached = true` por ausencia de grupo, desconexión, otra zona o distancia `> 60 m`.
  * En cuanto la misión está aceptada/activa y ambos participantes coinciden por primera vez online en el mismo grupo, misma zona/instancia y dentro de `<= 60 m` (`6000` unidades), el vínculo transiciona a `encountered = true` (actualizando `characterName` real desde la unidad del grupo), notifica el enlace activo y habilita el tether estándar (`60 m` + `15 s` de gracia y desacople individual al salir del grupo o desconectarse). Los compañeros que nunca llegaron a encontrarse (`encountered == false`) quedan excluidos de la atribución final en `RPQC1`.
* **Paridad de experiencia local y mensajes (`src/CoopTracker.lua`, `src/CombatTracker.lua`, `src/DiscoveryTracker.lua`, `src/Announcements.lua`):**
  * Estando vinculados en rango, cada participante ejecuta la misión localmente y recibe los mismos avisos de progreso, descubrimientos, mensajes personalizados de eliminación (evaluando `locationRequired` sobre las posiciones del jugador y compañeros vinculados, tanto en bajas `PLAYER` como `GROUP`), pistas de `Vampire Feed` en grupo y alertas de resolución.
* **Temporizador HUD visible de `15 s` fuera de rango (`src/CoopTracker.lua`, `src/Announcements.lua`):**
  * Durante la ventana de gracia de `15 s` tras superar `60 m` o cambiar de zona/instancia con el tether activo, `Announcements` renderiza un banner HUD en cuenta regresiva (`RPQuestCoopTetherCountdown`) actualizado segundo a segundo para todos los participantes afectados (anfitrión y copias coop), ocultándose automáticamente al volver a `<= 60 m`, desacoplarse o finalizar/fallar/reiniciar la misión.

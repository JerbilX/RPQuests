# RPQuest

[![Build](https://github.com/JerbilX/RPQuests/actions/workflows/ci.yml/badge.svg)](https://github.com/JerbilX/RPQuests/actions/workflows/ci.yml)
![Version](https://img.shields.io/badge/version-1.14.5-blue)
![ESO API](https://img.shields.io/badge/ESO%20API-101051%20%7C%20101052-orange)
![Dependencies](https://img.shields.io/badge/dependencies-none-brightgreen)
![Languages](https://img.shields.io/badge/i18n-EN%20%7C%20DE%20%7C%20ES%20%7C%20FR%20%7C%20JP%20%7C%20RU%20%7C%20ZH-informational)
[![License: GPL v3](https://img.shields.io/badge/license-GPLv3-blue)](LICENSE)
[![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/Q7W02BAKN7)

[English](README.md) | **Español**

Addon nativo y **sin dependencias externas** (`Zero-Dependency`) para **The Elder Scrolls Online** (`APIVersion: 101051 101052`) que permite crear, jugar, completar y compartir **misiones personalizadas de rol (Roleplay / Custom Quests)** directamente dentro de la interfaz oficial del juego.

---

## Guía Rápida

1. **Crear una Misión:** Abre el Diario de Misiones (`J`), entra en la pestaña **RPQuests** y pulsa **+ Nueva**. Añade título e historia, apunta a NPCs con tu atajo de captura (o agrega puntos de descubrimiento ocultos y diálogos con NPCs) y guarda o pruébala localmente con **Probar**.
2. **Enviar al Jugador:** Ingresa la `@Cuenta` destinataria en el editor y pulsa **Enviar Misión** para enviarla directamente por correo in-game (requiere mismo megaserver y mismo idioma de cliente).
3. **Jugar y Reporte Automático:** El destinatario acepta o rechaza la misión desde **Pendientes**. El seguimiento, los avisos y las marcas opcionales del mapa funcionan automáticamente, y los resultados se envían por correo al Quest Master al completar o fallar.

---

## Características Principales

- **Integración Nativa en el Diario (`J`):** Agrega una pestaña dedicada **RPQuests** con secciones organizadas para **Misiones**, **Pendientes**, **Preparando**, **Enviadas** y **Completadas**.
- **Objetivos de NPC, Duelo y Descubrimiento:** Captura NPCs o jugadores para duelo bajo tu retícula, o marca puntos ocultos de exploración con orden secuencial opcional y mensajes personalizados.
- **Inyección Nativa de Diálogos en NPCs:** Vincula líneas de diálogo, pergaminos desbloqueables, alternativas para Vampiro Etapa 4 (**Feed** o **Rastro vampírico** cercano) y respuestas personalizadas a hasta 4 NPCs de ESO sin alterar sus opciones originales.
- **Lector de Pergaminos e Iconos Personalizados:** Presenta misiones como pergaminos opcionales (11 estilos nativos) en el Lore Reader de ESO, exige sigilo (**No detectado**) y etiqueta misiones con temáticas nativas (**Mano Negra**, **Buscar** o **Robar**).
- **Áreas en el Mapa Sin Spoilers y Brillo en Brújula:** Activa por misión las áreas de búsqueda, ubicación y descubrimiento en el Mapa Mundial, además de un brillo ámbar en la brújula dentro del área activa.
- **Correo In-Game 1-a-1 Automático y Co-op:** Envía misiones y recibe reportes en vivo de aceptación, completado, fallo y rechazo por correo, con compartición cooperativa opcional de 2–4 jugadores.
- **Tutorial Integrado y Cero Dependencias:** Incluye un tutorial progresivo de 3 partes en Daggerfall, modo local **Probar**, persistencia account-wide y 7 idiomas oficiales sin librerías externas.

---

## Instalación

1. Descarga la última versión publicada (o clona este repositorio).
2. Extrae la carpeta `RPQuest` dentro de tu directorio de AddOns de ESO:
   - **Windows:** `Documentos\Elder Scrolls Online\live\AddOns\RPQuest\`
   - **macOS:** `~/Documents/Elder Scrolls Online/live/AddOns/RPQuest/`
   - **Linux (Steam/Proton):** `<SteamLibrary>/steamapps/compatdata/306130/pfx/drive_c/users/steamuser/Documents/Elder Scrolls Online/live/AddOns/RPQuest/`
3. Verifica que `RPQuest.txt` quede directamente dentro de `AddOns/RPQuest/RPQuest.txt`.
4. Inicia ESO y activa **RPQuest** en el menú de **Add-Ons**. No requiere librerías adicionales.

---

## Guía de Uso

### 1. Roles: Quest Master vs. Jugador
- **Quest Master (Creador):** Redacta misiones personalizadas en **Preparando**, captura objetivos NPC o puntos de descubrimiento en el mundo, las prueba localmente con **Probar**, configura reglas opcionales o diálogos y envía contratos por correo in-game. Una vez enviados, sigue su estado en vivo y los resultados finales en **Enviadas**.
- **Jugador (Destinatario):** Recibe ofertas de misión en **Pendientes**, revisa la descripción y elige **Aceptar** o **Rechazar**. Las misiones activas se siguen automáticamente en el mundo y los resultados se envían por correo de vuelta al Quest Master sin copiar ni pegar nada.

### 2. Secciones del Diario (Acordeón Exclusivo)
La pestaña **RPQuests** dentro del Diario de Misiones (`J`) usa un acordeón exclusivo: al expandir una sección, las demás se colapsan para mantener la lista ordenada (una sección activa permanece siempre expandida mientras existan misiones, y la última sección abierta y misión seleccionada se conservan entre sesiones):
- **Misiones:** Siempre visible en la parte superior de la lista (mostrando un mensaje claro cuando aún no recibiste misiones). Muestra tus misiones aceptadas y activas (incluyendo misiones `Fallidas` que pueden reiniciarse con **Reiniciar**). Selecciona una misión para ver **DETALLES DE LA MISIÓN** y **TAREAS**, alternar las casillas aplicables de **MARCAS DEL MAPA** (**Áreas de búsqueda** / **Ubicación** / **Descubrimiento**), activar/desactivar el seguimiento, ir al mapa (**Mostrar en mapa**), **Abandonar** o completarla manualmente con **Completar** (en misiones *free-form* puras sin objetivos/descubrimientos/diálogos o cuando los objetivos obligatorios estén cumplidos; omitir un descubrimiento o diálogo **Obligatorio** al resolver falla la misión).
- **Pendientes:** Ofertas entrantes esperando que las **Aceptes** o **Rechaces** (oculta cuando está vacía).
- **Preparando:** Borradores de misiones sin enviar que estás creando o editando como Quest Master (oculta cuando está vacía). También puedes copiar cualquier misión de **Preparando** o **Enviadas** hacia **Preparando** para crear un nuevo borrador editable, probarla localmente (**Probar**) o actualizar esquemas antiguos (**Migrar**).
- **Enviadas:** Contratos que ya enviaste por correo a jugadores (oculta cuando está vacía), mostrando `De:` / `Para:`, su ciclo de vida y resolución en vivo (`Enviada`, `Aceptada`, `Rechazada`, `Completada`, `Fallida`) y los resultados automáticos al finalizar o fallar (como `No detectado` frente a `Detectado` y objetivos opcionales).
- **Completadas:** Archivo de las misiones que ya terminaste (oculta cuando está vacía), incluyendo el resultado final de sigilo y objetivos opcionales.

### 3. Bloques de Construcción de Misiones
- **Objetivos (Eliminación de NPCs y Duelos con Jugadores):** Apunta a cualquier NPC vivo o a otro jugador y pulsa tu atajo **Seleccionar Objetivo bajo Retícula (NPC)**. Los jugadores se registran como objetivos de duelo (`EVENT_DUEL_FINISHED`, contabilizando victorias locales y rendiciones del oponente e ignorando derrotas). Capturar varias veces un mismo nombre se acumula (ej. `Imp x3`); distintos objetivos se gestionan desde el selector desplegable de objetivos (con botones para eliminar el objetivo seleccionado o todos). Para cada objetivo puedes definir **Tamaño del área en el mapa** (`Diminuta` / `Pequeña` / `Mediana` / `Grande` / `Enorme`), marcar la casilla **Objetivo opcional** (permitiendo completar la misión cuando todos los obligatorios estén listos), configurar **Ubicación** (**Capturar Ubic.**, radio `Diminuta` / `Pequeña` / `Mediana` / `Grande` / `Enorme` (`8m` / `23m` / `39m` / `54m` / `70m`) y casilla **Requerida** —desmarcada es opcional/en cualquier lugar, marcada falla la misión si se elimina fuera del radio), y escribir mensajes opcionales **Al eliminar objetivo** y **Al cumplir ubicación**.
- **Puntos de Descubrimiento Ocultos:** Párate en un punto de exploración y pulsa el botón de icono **+** (**Agregar punto**) en la pestaña **Descubrimientos** del editor. Puedes configurar el radio de detección (`Diminuta` / `Pequeña` / `Mediana` / `Grande` / `Enorme` — `8m`, `23m`, `39m`, `54m` o `70m`), marcar puntos como **Obligatorio** (`[Req]`), reordenarlos con los botones de flecha arriba/abajo, activar **Orden secuencial (desbloquear puntos uno a uno)** para que los puntos bloqueados queden ocultos e inactivos hasta descubrir el anterior, y debes escribir un **Mensaje del Punto de Descubrimiento** antes de guardar, probar o enviar. Los puntos permanecen ocultos en el mapa y la brújula por defecto para el jugador para evitar spoilers (los creadores ven las áreas de descubrimiento en púrpura automáticamente y los jugadores pueden activar **Descubrimiento** en **MARCAS DEL MAPA**).
- **Sigilo (`No detectado`) y Mensaje al Completar:** Usa el selector **Condición de Sigilo** en el editor (`Desactivado`, `Opcional` u `Obligatorio`) para registrar el sigilo como objetivo secundario o hacer que la misión falle inmediatamente al ser detectado, y añade opcionalmente un **Mensaje al completar (Opcional)**.
- **Áreas de Búsqueda, Ubicación y Descubrimiento en el Mapa Mundial (`M`):** Muestra círculos aproximados de búsqueda por objetivo usando un desplazamiento aleatorio fijo (con escalado automático en mapas de ciudad o subzona) y círculos naranja suave opcionales de ubicación capturada; los círculos desaparecen por objetivo al completar cada uno (así como al completar o desactivar la misión). Las tres capas (Áreas de búsqueda, Ubicación y Descubrimiento) están apagadas por defecto para el jugador y pueden activarse de forma independiente por misión en **MARCAS DEL MAPA** (mientras que **Mostrar marcas en el mapa: no recomendado** aparece en **DETALLES DE LA MISIÓN** si el Master marcó **Recomendar al jugador no mostrar marcas en el mapa**); **Mostrar en mapa** (**M**) permanece disponible siempre que haya mapa/área definida.
- **Diálogos con NPCs y Pergaminos Desbloqueables:** Abre diálogo (`E`) con hasta 4 NPCs nativos de ESO y pulsa **+ Último NPC** para capturarlos en la pestaña **Diálogos** de la misión, marca opcionalmente cada diálogo como **Obligatorio** (`[Req]`), redacta una opción de respuesta del jugador y la réplica del NPC, adjunta opcionalmente un pergamino desbloqueable (título + cuerpo entregado al hablar), habilita opcionalmente la **Alternativa vampírica** (texto de pergamino dedicado y un **Rastro vampírico** cercano opcional para Vampiro Etapa 4) y personaliza el **Mensaje de anuncio** por NPC (por defecto `Diálogo (<NPC>)`, o vacía el campo para ocultar el texto del banner conservando el sonido). Cuando el jugador hable con esos NPCs, tu línea personalizada se inyectará de forma nativa sin modificar las opciones originales del juego (y ante un rechazo por Vampiro Etapa 4 mostrará un aviso contextual priorizando **Mesmerize** en NPCs con oficio, **Feed** en NPCs vulnerables con alternativa habilitada o activando el **Rastro vampírico** cercano, resolviendo el diálogo y abriendo el pergamino alternativo en `LORE_READER`); el estado persiste entre recargas, los NPCs ya hablados y sus respuestas aparecen en la sección desplegable **DIÁLOGOS HABLADOS** sin revelar el total ni los diálogos restantes, y las misiones solo de diálogo se completan automáticamente al ejecutarlos todos.
- **Lector de Pergaminos (`LORE_READER`):** Activa el modo pergamino en la pestaña **Presentación** y elige entre 11 estilos nativos de ESO (`Pergamino`, `Carta`, `Nota`, `Papel amarillento`, `Papel ensangrentado`, `Tablilla de piedra`, `Pergamino élfico`, `Piel animal`, `Tablilla metálica`, `Papel de calco`, `Placa metálica`). Los jugadores pueden abrir el briefing de la misión o cualquier pergamino de diálogo desbloqueado con **Leer pergamino** o el atajo **Abrir / Alternar pergaminos de misión**.
- **Compartición Cooperativa en Grupo:** Activa **Permitir compartir en grupo cooperativo** en la pestaña **Reglas y Jugabilidad** para que el jugador pueda pulsar **Compartir con grupo** y compartir una misión activa con 2–4 miembros del grupo. Los miembros permanecen vinculados dentro de un radio de 60m (con 15 segundos de gracia al separarse); al salir o desconectarse la misión continúa de forma individual.

### 4. Flujo por Correo In-Game (Automático)
- **Envío:** Ingresa la `@Cuenta` destinataria (y opcionalmente **Para (Personaje)**) en el editor, guarda y pulsa **Enviar Misión** en el detalle de la misión. Cuando `@Cuenta` ya está configurada en el editor, pulsar **Enviar Misión** envía directamente; si no hay destinatario, se abre el panel de envío por correo con un campo de **Mensaje de Roleplay opcional** y contador en vivo de partes (1–6 partes mediante `RPQP`). Ambos jugadores deben estar en el mismo megaserver (ej. PC-NA o PC-EU) y usar el mismo idioma de cliente, y ESO impide enviarse correos a la propia cuenta.
- **Aviso de Llegada y Apertura Automática:** Cuando llega un correo de misión, RPQuest lo importa automáticamente y muestra un aviso en pantalla alertando al jugador de que tiene una nueva misión en **Pendientes** (o lo rechaza con alerta de error si el idioma no coincide con el cliente). Por defecto, **Abrir automáticamente el diario RPQuests al recibir una misión nueva** está activado para abrir la pestaña **RPQuests** y seleccionar la misión recién recibida (se omite si estás en combate), y puede desactivarse en la parte inferior del panel de la lista de misiones.
- **Aceptar y Rechazar:** Pulsar **Aceptar** activa la misión y los diálogos de NPC (las marcas del mapa permanecen desactivadas por defecto hasta activarlas en el detalle), y notifica al Quest Master. Pulsar **Rechazar** declina la oferta y avisa al Quest Master.
- **Reporte de Finalización y Fallo:** Cuando el jugador completa todos los objetivos (o completa manualmente una misión *free-form* o con solo objetivos opcionales pendientes) o falla una condición obligatoria (como sigilo, ubicación o un descubrimiento/diálogo **Obligatorio** omitido al resolver), RPQuest envía automáticamente el reporte (`RPQC1`) al Quest Master y actualiza la resolución del contrato en **Enviadas**.
- **Sincronización de Perfil de Mundo y Validación de Compatibilidad:** Pulsa **Compartir Perfil de Mundo** en la parte superior de la lista de misiones para enviar tu snapshot compacto (`RPQW1`) de DLCs de `@Cuenta` y POIs descubiertos del `Personaje` a un `@Master`; los reportes de aceptación y finalización también adjuntan el perfil actualizado silenciosamente si cabe en el límite de 700 caracteres. El editor del Quest Master muestra un indicador en vivo no bloqueante (verde: compatible, amarillo: sin ficha o phasing distinto, rojo: sin acceso al DLC) y alertas al capturar, mientras que el diario del jugador valida localmente las misiones Pendientes/Activas para advertir si falta un DLC o si el personaje está en otro phasing (sugiriendo cambiar de personaje).

---

## Controles (`Ajustes -> Controles -> RPQuest - Misiones Personalizadas`)

| Acción | Descripción |
| :--- | :--- |
| **Seleccionar Objetivo bajo Retícula (NPC)** | Registra el NPC vivo apuntado con la retícula en el borrador de la misión. |
| **Abrir / Cerrar Pestaña de Misiones Custom** | Abre o cierra el Diario directamente en la pestaña de **RPQuests**. |
| **Abrir / Alternar Pergaminos de Misión** | Abre o alterna entre los pergaminos de misión desbloqueados en el Lector de Lore de ESO. |

---

## Requisitos y Compatibilidad

- **Versión del Juego:** The Elder Scrolls Online (`APIVersion: 101051 101052`)
- **Librerías Externas:** Ninguna (`Zero-Dependency`)
- **SavedVariables:** `RPQuest_SavedVariables` (por cuenta / account-wide)
- **Idiomas Soportados:** Inglés (`en`), Alemán (`de`), Español (`es`), Francés (`fr`), Japonés (`jp`), Ruso (`ru`), Chino Simplificado (`zh`)

---

## Estructura del Proyecto y Desarrollo

```text
RPQuest/
├── RPQuest.txt                  # Manifiesto oficial para ESO
├── RPQuest.lua                  # Punto de entrada y ciclo EVENT_ADD_ON_LOADED
├── Bindings.xml                 # Definición de atajos de teclado nativos
├── readme.txt                   # Readme de texto plano para el paquete ESOUI
├── LICENSE                      # Licencia GNU General Public License v3.0
├── lang/
│   ├── en.lua                   # Diccionario en Inglés (Base / Fallback)
│   ├── de.lua                   # Diccionario en Alemán
│   ├── es.lua                   # Diccionario en Castellano
│   ├── fr.lua                   # Diccionario en Francés
│   ├── jp.lua                   # Diccionario en Japonés
│   ├── ru.lua                   # Diccionario en Ruso
│   └── zh.lua                   # Diccionario en Chino Simplificado
├── src/
│   ├── Constants.lua            # Constantes, radios y metadatos
│   ├── Locale.lua               # Selector de idioma del cliente e i18n
│   ├── BinaryCodec.lua          # Primitivas binarias Base85, Base64Url, LZSS y Varint
│   ├── ShareCodec.lua           # Serialización de misiones/resultados/perfil RPQ3, RPQC1 y RPQW1
│   ├── WorldProfile.lua         # Escáner y códec de bitmask de DLCs por cuenta y POIs por personaje
│   ├── MailInbox.lua            # Escaneo de bandeja, reensamblado RPQP e ingesta de correos
│   ├── MailTransport.lua        # Envío y recepción de misiones y reportes por correo in-game
│   ├── QuestDraftStore.lua      # Estado de borrador de creación y normalización de objetivos
│   ├── QuestMigration.lua       # Migración no destructiva de SavedVars y esquemas de misiones
│   ├── QuestRecord.lua          # Normalización de identidades, formato y clonado de registros
│   ├── QuestLifecycle.lua       # Ciclo de vida, resolución y reglas de completado de objetivos
│   ├── QuestExchange.lua        # Importación/exportación ShareCodec, entregas y perfiles de mundo
│   ├── QuestRuntime.lua         # Progreso en vivo (combate/descubrimiento/diálogo) y consultas de área
│   ├── QuestRepository.lua      # SavedVars account-wide, CRUD, ajustes y fachada del repositorio
│   ├── TutorialQuest.lua        # Paquete tutorial progresivo de 3 misiones en Daggerfall
│   ├── Announcements.lua        # Mensajes CENTER_SCREEN_ANNOUNCE y alertas
│   ├── TargetCapture.lua        # Captura de NPC bajo retícula y puntos de descubrimiento
│   ├── CoopTracker.lua          # Tether de proximidad cooperativo (60m + 15s gracia) y grupo
│   ├── CombatTracker.lua        # Seguimiento de bajas y sigilo (EVENT_COMBAT_EVENT)
│   ├── DiscoveryTracker.lua     # Sondeo de proximidad a puntos de descubrimiento ocultos
│   ├── DialogueInjector.lua     # Inyección de diálogos en NPCs nativos
│   ├── WorldMapArea.lua         # Áreas de búsqueda y zoom-out verde esmeralda, círculos de ubicación naranja y descubrimiento púrpura en ZO_WorldMap
│   ├── CompassAreaGlow.lua      # Brillo dorado/ámbar en el borde de la brújula dentro de áreas activas
│   ├── JournalWidgets.lua       # Helpers de widgets UI y formato reutilizables para JournalTab
│   ├── JournalModeBar.lua       # Integración en barra de modos y escena del Diario nativo
│   ├── JournalAccordion.lua     # Controles, filas y animaciones del acordeón izquierdo
│   ├── JournalQuestList.lua     # Lista izquierda de misiones, scroll nativo y estado UI
│   ├── JournalActions.lua       # Acciones de ciclo de vida, listener y sincronización de borrador
│   ├── JournalDetailPane.lua    # Panel de detalle de misión y actualización de acciones
│   ├── JournalEditorSections.lua# Constructores de secciones por pestañas y campos del editor
│   ├── JournalEditorPane.lua    # Panel editor de 6 pestañas con iconos: layout y actualización
│   ├── JournalMailSendPane.lua  # Panel de envío por correo in-game y progreso de transporte
│   └── JournalTab.lua           # Fachada y coordinador de refresco de la pestaña en el Diario
├── scripts/
│   ├── bump-version.sh          # Incremento sincronizado de versión SemVer
│   ├── check.sh                 # Punto de entrada completo de verificación (tests, luacheck, ESOUI)
│   ├── check-esoui.sh           # Validación de cumplimiento ESOUI y términos retirados
│   ├── install-hooks.sh         # Instalador local de git hooks post-merge
│   ├── hooks/                   # Scripts de git hooks (auto-bump y empaquetado dev)
│   └── package.sh               # Empaquetado ZIP limpio
├── docs/
│   ├── esoui-description.bbcode # Descripción BBCode para la página de ESOUI
│   ├── release-checklist.md     # Checklist obligatorio de pre-release y promoción
│   ├── roadmap-references.md    # Notas de referencia de UX y funcionalidades
│   └── adr/                     # Registros de Decisiones de Arquitectura (MADR)
└── tests/
    ├── run.lua                  # Ejecutor de pruebas unitarias herméticas (LuaJIT)
    ├── mocks/                   # Mocks de EsoUI
    └── suites/                  # Suites modulares de pruebas unitarias
```

### Ejecutar Pruebas Unitarias
```bash
luajit tests/run.lua
./scripts/check-esoui.sh
```

---

## Transparencia de IA y Créditos

- **Autor:** [JerbilX](https://github.com/JerbilX)
- **Uso de IA (AI Disclosure):** Durante el desarrollo se utilizaron asistentes de programación con IA para apoyar la redacción de código Lua, refactorización, localización, documentación y pruebas unitarias. Todo el diseño funcional, decisiones de arquitectura, pruebas dentro del juego y revisión final fueron dirigidos y verificados por el autor.
- **Soporte:** [![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/Q7W02BAKN7)

---

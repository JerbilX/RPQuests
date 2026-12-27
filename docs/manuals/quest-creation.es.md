# Creación de Misiones

> Diseño de misiones personalizadas con objetivos de eliminación de NPCs y duelos con jugadores, condiciones de ubicación, puntos de descubrimiento ocultos y un flujo ordenado multi-mapa con resolución de mapa `[M]` anti-spoiler.

[English](quest-creation.md) | **Español** | [Volver al README](../../README.es.md)

---

## Objetivos (Eliminación de NPCs y Duelos con Jugadores)

- Apunta a cualquier NPC vivo o a otro jugador y pulsa tu atajo **Seleccionar Objetivo bajo Retícula (NPC)**.
- **Duelos con Jugadores:** Los jugadores se registran como objetivos de duelo (`EVENT_DUEL_FINISHED`), contabilizando victorias locales y rendiciones del oponente e ignorando derrotas.
- **Acumulación y Gestión:** Capturar varias veces un mismo nombre se acumula (ej. `Imp x3`); distintos objetivos se gestionan desde el selector desplegable de objetivos (con botones para eliminar el objetivo seleccionado o todos).
- **Configuración por Objetivo:**
  - **Tamaño del área en el mapa:** `Diminuta` / `Pequeña` / `Mediana` / `Grande` / `Enorme`.
  - **Objetivo opcional:** Permite completar la misión cuando todos los obligatorios estén listos.
  - **Ubicación:** Usa **Capturar Ubic.** con radio `Diminuta` / `Pequeña` / `Mediana` / `Grande` / `Enorme` (`8m` / `23m` / `39m` / `54m` / `70m`) y casilla **Requerida** —desmarcada es opcional/en cualquier lugar, marcada falla la misión si se elimina fuera del radio.
  - **Mensajes Personalizados:** Escribe mensajes opcionales **Al eliminar objetivo** y **Al cumplir ubicación**.

---

## Puntos de Descubrimiento Ocultos

- Párate en un punto de exploración y pulsa el botón de icono **+** (**Agregar punto**) en la pestaña **Descubrimientos** del editor.
- **Radio de Detección:** Configúralo en `Diminuta` / `Pequeña` / `Mediana` / `Grande` / `Enorme` (`8m`, `23m`, `39m`, `54m` o `70m`).
- **Obligatorio y Orden:** Marca puntos como **Obligatorio** (`[Req]`), reordénalos con los botones de flecha arriba/abajo y activa **Orden secuencial (desbloquear puntos uno a uno)** para que los puntos bloqueados queden ocultos e inactivos hasta descubrir el anterior.
- **Mensaje de Descubrimiento:** Debes escribir un **Mensaje del Punto de Descubrimiento** antes de guardar, probar o enviar.
- **Pergamino Oculto (Opcional):** Despliega el sub-acordeón **Pergamino oculto** en un punto de descubrimiento, marca **Desbloquear pergamino al descubrir**, elige un estilo de pergamino e introduce **Título del pergamino** y **Texto del pergamino**. Al llegar al punto por primera vez se abre automáticamente `LORE_READER` y la nota queda disponible en **PERGAMINOS DESBLOQUEADOS** para releerla.
- **Visibilidad Sin Spoilers:** Los puntos permanecen ocultos en el mapa y la brújula por defecto para el jugador para evitar spoilers (los creadores ven las áreas de descubrimiento en púrpura automáticamente y los jugadores pueden activar **Descubrimiento** en **MARCAS DEL MAPA**).

---

## Flujo de la Misión y Autoría Multi-Mapa

- **Pestaña Flujo Unificada:** El editor de misiones incluye una pestaña **Flujo** (entre **Diálogos** y **Reglas y Juego**) que lista todos los pasos en orden de ejecución con las columnas `#`, `Tipo`, `Mapa / Zona` y `Resumen`. Cada fila muestra el tipo de paso (`Descubrimiento`, `Diálogo` u `Objetivo`), su mapa/zona (con los respaldos `Sin ubicación` o `Zona #<id>`), su resumen (mensaje de descubrimiento, NPC + pista u objetivo) y el indicador `[Obligatorio]` en los pasos requeridos.
- **Reordenación y Vista Previa:** Selecciona una fila y usa los botones **Subir** / **Bajar** para mover el paso dentro del flujo (la selección sigue al paso movido). **Vista previa en mapa [M]** —o el atajo `[M]` con la pestaña **Flujo** activa— abre el mapa del paso seleccionado (`#1` por defecto) y desplaza la vista a su ubicación de vista previa cuando está disponible, sin salir del editor ni modificar el borrador.
- **Autoría Multi-Mapa:** Los descubrimientos y diálogos registran el mapa/zona donde fueron capturados; los diálogos agregados con **+ Último NPC** guardan coordenadas de mapa opcionales (`mapId`, `x`, `y`) junto a su zona (los diálogos heredados que solo tienen zona siguen siendo válidos y se resuelven por zona). Capturar objetivos en otro mapa conserva los objetivos capturados previamente, cada paso mantiene sus propios metadatos de mapa/zona y la ubicación derivada de la misión sigue al primer paso del flujo con ubicación conocida, actualizándose de inmediato al reordenar el flujo.

---

## Resolución de `[M]` (Mostrar en Mapa) y Anti-Spoiler

- **Modo Jugador (Multi-Mapa):** En una misión aceptada o activa, **Mostrar en Mapa** (`[M]`) abre el mapa del primer paso pendiente en `flow` con ubicación conocida (resuelta desde su propio mapa, proyección de mundo o zona) y avanza automáticamente al mapa del siguiente paso pendiente a medida que se completan los pasos, sin revelar mapas de etapas futuras mientras exista un paso pendiente previo con ubicación resoluble. Cuando todos los pasos están completos, vuelve al primer paso del flujo con ubicación conocida.
- **Descubrimientos Ocultos y Anti-Spoiler:** Respetando `ADR-0006` y `ADR-0026`, cuando las áreas de descubrimiento están ocultas (`showDiscoveryAreas = false`, el valor por defecto para jugadores) `[M]` no centra/desplaza la vista a las coordenadas de puntos de descubrimiento ocultos ni revela pines ocultos de descubrimiento, aunque abra el mapa del paso de descubrimiento pendiente. Los jugadores pueden activar explícitamente **Descubrimiento** en **MARCAS DEL MAPA** para mostrar áreas de descubrimiento pendientes; los creadores siempre ven las áreas de descubrimiento en púrpura y las vistas previas del editor en `[M]`, y `[M]` en modo jugador no crea pings de objetivo.

---

## Temáticas y Mensaje al Completar

- **Iconos y Temáticas de Misión:** Etiqueta misiones con temáticas nativas (**Mano Negra**, **Buscar** o **Robar**).
- **Mensaje al completar (Opcional):** Añade un mensaje personalizado que se muestra al finalizar la misión.

# Diario y Roles

> Integración en el Diario de Misiones (`J`), 6 secciones con acordeón exclusivo (`Showcase`, `Misiones`, `Pendientes`, `Preparando`, `Enviadas`, `Completadas`) y roles de Quest Master frente a Jugador.

[English](journal-and-roles.md) | **Español** | [Volver al README](../../README.es.md)

---

## Guía Rápida

1. **Crear una Misión:** Abre el Diario de Misiones (`J`), entra en la pestaña **RPQuests** y pulsa **+ Nueva**. Añade título e historia, apunta a NPCs con tu atajo de captura (o agrega puntos de descubrimiento ocultos y diálogos con NPCs) y guarda o pruébala localmente con **Probar**.
2. **Enviar al Jugador:** Ingresa la `@Cuenta` destinataria en el editor y pulsa **Enviar Misión** para enviarla directamente por correo in-game (requiere mismo megaserver y mismo idioma de cliente).
3. **Jugar y Reporte Automático:** El destinatario acepta o rechaza la misión desde **Pendientes**. El seguimiento, los avisos y las marcas opcionales del mapa funcionan automáticamente, y los resultados se envían por correo al Quest Master al completar o fallar.

---

## Roles: Quest Master vs. Jugador

- **Quest Master (Creador):** Redacta misiones personalizadas en **Preparando**, captura objetivos NPC o puntos de descubrimiento en el mundo, las prueba localmente con **Probar**, configura reglas opcionales o diálogos y envía contratos por correo in-game. Una vez enviados, sigue su estado en vivo y los resultados finales en **Enviadas**.
- **Jugador (Destinatario):** Recibe ofertas de misión en **Pendientes**, revisa la descripción y elige **Aceptar** o **Rechazar**. Las misiones activas se siguen automáticamente en el mundo y los resultados se envían por correo de vuelta al Quest Master sin copiar ni pegar nada.

---

## Secciones del Diario (Acordeón Exclusivo)

La pestaña **RPQuests** dentro del Diario de Misiones (`J`) usa un acordeón exclusivo: al expandir una sección, las demás se colapsan para mantener la lista ordenada (una sección activa permanece siempre expandida mientras existan misiones, y la última sección abierta y misión seleccionada se conservan entre sesiones):

- **Showcase:** Siempre visible en la parte superior de la lista. Contiene el pack de 3 misiones Showcase en Daggerfall para **Aceptar** cada misión de forma individual (sin botón **Rechazar**; al aceptar se abre automáticamente el pergamino en `LORE_READER` si no estás en combate, interacción o diálogo). Las misiones Showcase permanecen en esta sección y ofrecen **Activar**, **Reiniciar** (para reiniciar su progreso), **Copiar** (para clonarlas en **Preparando**), **Leer pergamino** y **Editar** (guardar cambios directos muestra el aviso **Misión Showcase Modificada** ofreciendo **Guardar como Copia** en **Preparando** o **Guardar**, ya que las ediciones directas se sobrescriben en la próxima actualización de Showcase).
- **Misiones:** Siempre visible (mostrando un mensaje claro cuando aún no recibiste misiones). Muestra tus misiones aceptadas y activas (incluyendo misiones `Fallidas` que pueden reiniciarse con **Reiniciar**). Selecciona una misión para ver **DETALLES DE LA MISIÓN** y **OBJETIVOS**, alternar las casillas aplicables de **MARCAS DEL MAPA** (**Áreas de búsqueda** / **Ubicación** / **Descubrimiento**), activar/desactivar el seguimiento, ir al mapa (**Mostrar en mapa**), **Abandonar** o completarla manualmente con **Completar** (exclusivo para misiones *free-form* puras `0/0/0` sin objetivos, descubrimientos ni diálogos). Toda misión con objetivos se autocompleta automáticamente: si tiene objetivos obligatorios (objetivos no opcionales, descubrimientos **Obligatorios** o diálogos **Obligatorios**), completar todos los obligatorios completa la misión automáticamente (ignorando los opcionales pendientes); si todos son opcionales, exige completar todos los objetivos presentes. Los descubrimientos o diálogos **Obligatorios** ya no fallan la misión si siguen pendientes: simplemente impiden el autocompletado hasta cumplirse (el fallo en runtime solo ocurre por detección con sigilo obligatorio, eliminar un objetivo fuera de una ubicación **Requerida** o abandono cooperativo).
- **Pendientes:** Ofertas entrantes esperando que las **Aceptes** o **Rechaces** (oculta cuando está vacía).
- **Preparando:** Borradores de misiones sin enviar que estás creando o editando como Quest Master (oculta cuando está vacía). También puedes copiar cualquier misión de **Preparando**, **Enviadas** o **Completadas** hacia **Preparando** para crear un nuevo borrador editable, probarla localmente (**Probar**) o actualizar esquemas antiguos (**Migrar**).
- **Enviadas:** Contratos que ya enviaste por correo a jugadores (oculta cuando está vacía), mostrando `De:` / `Para:`, su ciclo de vida y resolución en vivo (`Enviada`, `Aceptada`, `Rechazada`, `Completada`, `Fallida`) y los resultados automáticos al finalizar o fallar (como `No detectado` frente a `Detectado` y objetivos opcionales).
- **Completadas:** Archivo de las misiones que ya terminaste (oculta cuando está vacía), incluyendo el resultado final de sigilo y objetivos opcionales. Puedes usar **Copiar** para clonar una misión completada en **Preparando** como un nuevo borrador editable (con el progreso reiniciado y los datos de remitente/destinatario limpiados para que quede a nombre de tu personaje).

---

## Pack Showcase Integrado

- Incluye un pack progresivo de 3 misiones Showcase en Daggerfall (`TutorialQuest` v2.0.0) en la sección **Showcase** y el modo local **Probar** para practicar la creación, pergaminos, seguimiento y resolución de misiones sin necesitar otro jugador. Usa **Reiniciar** en cualquier misión Showcase para volver a jugarla desde cero.

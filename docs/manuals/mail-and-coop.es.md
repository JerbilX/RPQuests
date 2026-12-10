# Correo y Co-op

> Flujo automático por correo in-game (`RPQP`, `RPQC1`), compartición cooperativa en grupo de 2–4 jugadores (tether de 60m) y sincronización de perfil de mundo (`RPQW1`).

[English](mail-and-coop.md) | **Español** | [Volver al README](../../README.es.md)

---

## Flujo por Correo In-Game (Automático)

- **Envío:** Ingresa la `@Cuenta` destinataria (y opcionalmente **Para (Personaje)**) en el editor, guarda y pulsa **Enviar Misión** en el detalle de la misión. Cuando `@Cuenta` ya está configurada en el editor, pulsar **Enviar Misión** envía directamente; si no hay destinatario, se abre el panel de envío por correo con un campo de **Mensaje de Roleplay opcional** y contador en vivo de partes (1–6 partes mediante `RPQP`). Ambos jugadores deben estar en el mismo megaserver (ej. PC-NA o PC-EU) y usar el mismo idioma de cliente, y ESO impide enviarse correos a la propia cuenta.
- **Aviso de Llegada y Apertura Automática:** Cuando llega un correo de misión, RPQuest lo importa automáticamente y muestra un aviso en pantalla alertando al jugador de que tiene una nueva misión en **Pendientes** (o lo rechaza con alerta de error si el idioma no coincide con el cliente). Por defecto, **Abrir automáticamente el diario RPQuests al recibir una misión nueva** está activado para abrir la pestaña **RPQuests** y seleccionar la misión recién recibida (se omite si estás en combate), y puede desactivarse en la parte inferior del panel de la lista de misiones.
- **Aceptar y Rechazar:** Pulsar **Aceptar** activa la misión y los diálogos de NPC (las marcas del mapa permanecen desactivadas por defecto hasta activarlas en el detalle), y notifica al Quest Master. Pulsar **Rechazar** declina la oferta y avisa al Quest Master.
- **Reporte de Finalización y Fallo:** Cuando el jugador cumple todos los objetivos obligatorios (o todos los objetivos si ninguno es obligatorio, o completa manualmente una misión *free-form* pura `0/0/0`) o falla una condición activa en runtime (detección con sigilo obligatorio, eliminar un objetivo fuera de una ubicación **Requerida** o abandono cooperativo; los descubrimientos o diálogos **Obligatorios** pendientes ya no fallan la misión sino que impiden el autocompletado hasta cumplirse), RPQuest envía automáticamente el reporte (`RPQC1`) al Quest Master y actualiza la resolución del contrato en **Enviadas**.

---

## Sincronización de Perfil de Mundo y Compatibilidad

- Pulsa **Compartir Perfil de Mundo** en la parte superior de la lista de misiones para enviar tu snapshot compacto (`RPQW1`) de DLCs de `@Cuenta` y POIs descubiertos del `Personaje` a un `@Master`; los reportes de aceptación y finalización también adjuntan el perfil actualizado silenciosamente si cabe en el límite de 700 caracteres.
- El editor del Quest Master muestra un indicador en vivo no bloqueante (`verde`: compatible, `amarillo`: sin ficha o phasing distinto, `rojo`: sin acceso al DLC) y alertas al capturar.
- El diario del jugador valida localmente las misiones Pendientes/Activas para advertir si falta un DLC o si el personaje está en otro phasing (sugiriendo cambiar de personaje).

---

## Compartición Cooperativa

- Activa **Permitir compartición cooperativa en grupo** en la pestaña **Reglas y Jugabilidad** para que el destinatario pueda compartir una misión activa con **Compartir con Grupo** (grupo actual de 2–4 jugadores sin requisito de distancia previa) o **Compartir a @Cuenta** (hasta 3 `@Cuentas` de forma asincrónica, incluso antes de agruparse). Cualquier jugador —incluido un Quest Master con misiones en `Preparando` o `Enviadas`— puede recibir, aceptar y jugar una copia `[RPQuest:Coop]`.
- **Vínculo al Primer Encuentro y Cuenta Regresiva de 15s:** El vínculo arranca esperando el primer encuentro (sin penalización mientras llega el correo o viajan). En cuanto ambos aceptan la misión y coinciden a `<= 60m` en la misma zona/instancia, se activa el tether de 60m, todos viven localmente los mismos eventos y mensajes de la misión, y alejarse a `> 60m` muestra en pantalla un temporizador en cuenta regresiva de 15 segundos (salir del grupo o desconectarse pasa limpiamente a continuación individual).

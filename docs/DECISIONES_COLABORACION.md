# Comparación, inversión, colaboración y entorno

Versión actual: [descargar Android 3.4.1](https://github.com/bmateo637coder/SI2proy/releases/download/mobile-3.4.1-43/Raices-3.4.1.apk) · [versión y SHA-256](https://github.com/bmateo637coder/SI2proy/releases/tag/mobile-3.4.1-43). Incluye selección por operación, validaciones y correcciones de las cuatro herramientas.

Las cuatro herramientas tienen pantallas Angular y Flutter nativas. En la web se encuentran en el menú principal; en Android, en «Todo» usando el buscador del centro de trabajo.

| Herramienta | Web | Android |
| --- | --- | --- |
| Comparador inteligente | `/dashboard/comparar` | `/comparar` |
| Rentabilidad de inversión | `/dashboard/rentabilidad` | `/rentabilidad` |
| Bolsa entre inmobiliarias | `/dashboard/bolsa` | `/bolsa` |
| Entorno del inmueble | `/dashboard/entorno` | `/entorno` |

## Comparador

Elige primero **Operación para comparar**: Venta, Alquiler o Anticrético. La lista muestra solo inmuebles disponibles de esa operación; cambiarla limpia la selección anterior. El botón se habilita con dos inmuebles y se pueden seleccionar como máximo cuatro. Así se evita el mensaje «Selecciona inmuebles de la misma operación» al utilizar la pantalla.

Selecciona entre dos y cuatro inmuebles de la misma operación. Cambia la importancia de precio, superficie, ubicación y características de 0 a 10. Indica zona, habitaciones, garaje y amueblado que prefieres. El asistente multicriterio ordena las alternativas, explica cada criterio y muestra la ficha comparativa. El precio se puntúa relativo al rango seleccionado, la superficie respecto al mayor valor, la ubicación por coincidencia textual de zona/dirección y las características por proporción de requisitos satisfechos. Un dato ausente o un criterio sin requisito no aporta puntos; nunca se inventan características. Un empate se desempata por precio e identificador y se informa al usuario. No depende de una clave generativa externa y permite repetir la decisión sin conexión.

## Rentabilidad

Todos los importes se expresan en USD. Inversión = precio + gastos de compra + reforma. Ingreso cobrado = alquiler mensual × (12 − meses vacíos). Gastos = gastos anuales + mantenimiento anual + administración sobre el ingreso cobrado. Flujo neto = ingreso − gastos; rentabilidad neta = flujo / inversión × 100. Recuperación simple = inversión / flujo, únicamente si el flujo es positivo. Se calcula también la ocupación mínima que cubre gastos. Son escenarios sin financiación ni revalorización; no crean contratos, pagos, ventas ni liquidaciones.

Cada usuario guarda sus propios escenarios en el alcance seleccionado. Puede editar, duplicar como variante, eliminar y comparar inversión, vacancia, rentabilidad y recuperación. Las versiones detectan cambios concurrentes.

## Bolsa

Para probarla como superadministrador: publica una solicitud desde una inmobiliaria concreta, cambia a otra para ofrecer un inmueble, vuelve a la solicitante para aceptar y finalmente a la oferente para confirmar. La opción **Todas las inmobiliarias** permite consultar la bolsa completa. Las propiedades con propuestas activas para una solicitud se excluyen del selector para evitar duplicados.

Solo el personal de las inmobiliarias accede a la bolsa. Las solicitudes son publicaciones voluntarias visibles a otras empresas; no incluyen vínculos a fichas privadas de clientes. Una empresa concreta publica operación, presupuesto, zona, habitaciones y descripción. Otra ofrece exclusivamente un inmueble propio disponible que cumpla esos criterios. El sistema calcula el reparto complementario de la comisión (suma 100 %).

La solicitante acepta las condiciones y la oferente confirma el acuerdo. Solo entonces pasa a «Acordada». Se revalida la disponibilidad y la fotografía de las condiciones del inmueble en ambas acciones. Cambios de precio o características requieren una propuesta nueva. Cerrar una solicitud rechaza propuestas pendientes. Retirar y rechazar están disponibles para las partes correspondientes antes de acordar. Un acuerdo definitivo conserva sus términos e historial, y no liquida dinero. El superadministrador selecciona una inmobiliaria para operar; en «Todas» consulta solicitudes y propuestas de todas las empresas. Cada empresa solo consulta las propuestas en las que participa.

### Revisión de la bolsa web del 5 de diciembre de 2026

La pantalla **Bolsa de solicitudes** separa publicaciones y propuestas en dos pestañas. Incluye indicadores de actividad, filtros por texto, operación, estado e inmobiliaria, tarjetas con requisitos y empresa identificada, instrucciones de colaboración y estados que explican quién debe actuar. Los formularios se abren al crear o responder, validan campos obligatorios y muestran el reparto de comisión antes de enviar.

Desde una inmobiliaria concreta, la propietaria de una solicitud abierta puede editar su título y descripción. La edición conserva operación, presupuesto, zona, habitaciones y propuestas existentes; exige versión vigente y permisos, y admite sincronización idempotente. Los acuerdos definitivos no se reescriben. En «Todas las inmobiliarias» se consultan las publicaciones y los acuerdos, con indicaciones para seleccionar una empresa antes de operar.

Se actualizaron los títulos de ocho solicitudes abiertas de demostración mediante `scripts/clarify_marketplace_titles.py`, conservando sus requisitos y estados. El script guarda los textos anteriores en un archivo privado dentro de `backend/.venv`, solo actúa con `--apply` y no repite cambios ya aplicados. Los títulos técnicos históricos conocidos se presentan con nombres legibles; los títulos personalizados se conservan.

Las propuestas pendientes informan si las condiciones del inmueble cambiaron desde su envío. En ese caso se impide aceptar o confirmar términos obsoletos. La oferente puede retirar la propuesta y preparar otra con las condiciones actuales; debe enviarla y obtener nuevamente la aceptación. El historial anterior permanece disponible. Esta revisión detectó dos propuestas de demostración desactualizadas por las coordenadas añadidas a los inmuebles.

La [suite completa](https://github.com/bmateo637coder/SI2proy/actions/runs/47569287044) del código `dc604cb` aprobó API con PostgreSQL, compilación Angular, pruebas web y Flutter. Incluye 115 pruebas backend, 17 unitarias web, 25 recorridos Playwright y 37 pruebas Flutter. Las regresiones comprueban edición autorizada, conservación de requisitos, conflictos, reintentos sin duplicados y propuestas con condiciones desactualizadas. El [despliegue de API y web](https://github.com/bmateo637coder/SI2proy/actions/runs/47569305140) terminó correctamente.

Sobre la web publicada se verificaron filtros, validación de campos vacíos, publicación, edición y colaboración completa entre Raíces y Horizonte, además de retirar y reenviar una propuesta de demostración desactualizada. El recorrido no registró ventas ni pagos. Se revisó la presentación a 1440 y 375 píxeles, sin desbordamiento horizontal, errores JavaScript, solicitudes de red fallidas ni avisos de error durante la prueba. Esta entrega modifica la web y su API compartida; el APK publicado conserva su versión anterior.

## Entorno

Actualización web del 5 de diciembre de 2026: las 37 propiedades tienen coordenadas y entornos descargados (11 en Raíces, 13 en Horizonte y 13 en Cúspide). Se completaron las 13 ubicaciones ausentes con puntos aproximados del centro de Santa Cruz. Se identifican mediante la característica **Ubicación de demostración** y un aviso en Entorno; no corresponden a una geocodificación de la dirección real. Las coordenadas anteriores se conservaron. La pantalla muestra las coordenadas y un enlace al mapa del inmueble.

La carga se realiza manualmente con `scripts/populate_demo_locations.py`, mediante la API autenticada y `--apply`, guardando el estado previo en un archivo privado dentro de `backend/.venv`. Solo completa puntos ausentes o inválidos y descarga los entornos que faltan. La comprobación posterior verificó las 37 ubicaciones y descargas, la conservación de títulos, direcciones, importes, estados, propietarios, agentes, sucursales, fotos y otras características de los 13 inmuebles actualizados, y cero puntos pendientes de ubicación al repetir la vista previa. La revisión del navegador recorrió las 37 propiedades en «Todas» y también cada inmobiliaria, con enlace al mapa y entorno disponible, sin errores JavaScript ni desbordamiento a 375 píxeles. [Pruebas de esta revisión](https://github.com/bmateo637coder/SI2proy/actions/runs/47564181462).

Se consulta [Overpass QL](https://wiki.openstreetmap.org/wiki/Overpass_API/Overpass_QL) de OpenStreetMap para hospitales, universidades, supermercados y transporte dentro de 5 km. Se usan las instancias con cobertura mundial de Private.coffee y VK Maps, incluidas en la [lista pública de proveedores](https://wiki.openstreetmap.org/wiki/Overpass_API#Public_Overpass_API_instances). Se intenta una alternativa cuando falla la primera, con espera acotada. No se guardan respuestas parciales ni páginas HTML de error como si fueran una consulta vacía correcta. Una caída del proveedor conserva la última descarga válida y muestra un mensaje para reintentar. Cada consulta limita la respuesta a 500 elementos; no es un inventario exhaustivo de la zona.

Los resultados se guardan en SQL con fuente, proveedor, coordenadas y fecha; consultas recientes de la misma ubicación reutilizan la descarga durante 24 horas. No se solicitan datos de ubicación del teléfono. Una ficha sin coordenadas explica cómo completarlas, sin inventar ubicaciones. Si cambian las coordenadas del inmueble se excluye la descarga de la ubicación anterior.

Si fallan ambas instancias y el inmueble aún no tiene una descarga propia, se pueden reutilizar puntos públicos de OpenStreetMap descargados para ubicaciones cercanas en los últimos 30 días. Se recalculan las distancias, se eliminan duplicados y servicios fuera de 5 km, y se muestra explícitamente «cobertura parcial» con la fecha de la fuente más antigua utilizada. No se incluyen identificadores, direcciones ni otros datos privados de los inmuebles de origen. Esta copia parcial permite consultar datos reales mientras se recupera el proveedor y no bloquea nuevos intentos de actualización durante 24 horas.

Cada cliente guarda importancia de 0 a 10 por categoría y radio de 200 a 5000 metros. El ajuste considera el servicio más próximo por categoría y su distancia relativa dentro del radio. Se muestran nombres, categorías, distancias y enlaces al mapa. Las distancias son en línea recta, no tiempos de viaje. OpenStreetMap puede tener cobertura incompleta: no encontrar un servicio no confirma que no exista. Las consultas nuevas al proveedor requieren Internet; las descargas anteriores y los cálculos quedan disponibles sin conexión.

## Copia local y sincronización

La descarga automática añade inmuebles autorizados, entornos ya consultados, escenarios propios, preferencias y bolsa autorizada. IndexedDB en web y SQLite en Android conservan la copia por usuario, permisos y alcance. La primera descarga necesita conexión. Comparar y simular se calculan localmente. Escenarios, preferencias, publicaciones, propuestas y acciones de colaboración se guardan en la cola durable con UUID. Un cambio pendiente no se presenta como acuerdo confirmado. El servidor vuelve a validar permisos, referencias, condiciones y versiones dentro de la misma transacción que guarda el recibo, evitando duplicados en reintentos. Los conflictos se revisan desde Sincronización de servicios.

## Datos y validaciones

La migración crea tablas nuevas de forma aditiva sin reemplazar datos anteriores. `scripts/populate_decision_demo.py` crea únicamente ejemplos `[DEMO DEC]`: tres escenarios por alcance, solicitudes y propuestas en varios estados. Las consultas del entorno usan datos reales de OpenStreetMap, no puntos de interés ficticios. La carga es repetible sin duplicar ejemplos y no modifica inmuebles, contraseñas ni movimientos financieros.

La web muestra mensajes en español junto a campos vacíos, formatos inválidos y valores fuera de rango. Los formularios nuevos Android validan campos vacíos, espacios, rangos, enteros y decimales. La API devuelve errores con el nombre del campo y rechaza texto obligatorio vacío también en entidades administrativas existentes.

## Historial de entrega Android 3.4.0 y comprobaciones del 5 de diciembre de 2026

- [Abrir la web publicada](https://bmateo637coder.github.io/SI2proy/login).
- [Descargar APK 3.4.0](https://github.com/bmateo637coder/SI2proy/releases/download/mobile-3.4.0-40/Raices-3.4.0.apk) y [consultar versión y huella](https://github.com/bmateo637coder/SI2proy/releases/tag/mobile-3.4.0-40).
- [Pruebas completas de API, Angular y Flutter](https://github.com/bmateo637coder/SI2proy/actions/runs/47550147912): 113 pruebas API, 17 unitarias web, 20 recorridos Playwright y 35 pruebas Flutter.
- [Integración Android y compilación firmada](https://github.com/bmateo637coder/SI2proy/actions/runs/47472317005): tres suites en emulador, SQLite nativo y navegación de las cuatro herramientas nuevas. La primera ejecución tuvo una interrupción de conexión del emulador; la repetición terminó correctamente sin omitir pruebas.

La comprobación adicional sobre producción inició sesión como SaaS, comparó inmuebles reales, consultó tres escenarios del alcance global, verificó un acuerdo confirmado por ambas partes y mostró servicios reales del entorno. Se repitió la consulta de escenarios sin conexión. Las pantallas se comprobaron a 1440 y 375 píxeles, sin desbordamiento del contenido ni errores JavaScript.

Se crearon 12 escenarios personales de muestra (tres por inmobiliaria y tres en «Todas»), nueve solicitudes y tres propuestas en estados Propuesta, Aceptada y Acordada. Repetir la carga no añadió duplicados. Los 37 inmuebles y 16 contratos preexistentes conservaron sus cantidades por empresa; no se registraron ventas ni pagos por estos ejemplos. Los entornos dependen de disponibilidad y cobertura del proveedor: una descarga fallida se informa y no se reemplaza con puntos ficticios.

La comprobación final encontró cuatro entornos descargados por inmobiliaria: 12 inmuebles en total, incluidos los nueve disponibles del catálogo que tienen coordenadas registradas. Todos esos nueve cuentan con servicios descargados; las respuestas finales provinieron de las consultas al proveedor, sin utilizar la alternativa parcial. Se guardó también un respaldo SQL después de verificar los datos. Los inmuebles sin ubicación requieren registrar sus coordenadas para consultar servicios cercanos.

APK: paquete `com.inmobiliaria.inmobiliaria_mobile`, versión `3.4.0`, código `2740`, 64 646 270 bytes. SHA-256 del archivo: `e464f2064ca7f085672f03b351f7f3581aca9ede0a54480e4a2ec447b8431f85`. Certificado SHA-256: `bf728aa48472f871efb796107ebeb25e3c4484a843232952bb915bf12953ecd2`, igual al de la versión anterior. Se verificó también la descarga pública sin autenticación. Instalar encima de la app anterior, abrir una vez con Internet y esperar la descarga antes de usarla offline.

La API normaliza la representación Base64 de la clave de auditoría conservando los mismos 32 bytes de cifrado. El despliegue comprobó el acceso a la bitácora con la clave existente antes de actualizar; no se rotó la clave ni se sustituyó el historial. En producción, `RAICES_AUDIT_KEY` contiene la misma clave que `BITACORA_FERNET_KEY` y `RAICES_AUDIT_SHA256` su huella de comprobación. Si se administra esa configuración, mantener las tres variables coherentes.

## Correcciones de uso en web y Android 3.4.1

El mensaje «Selecciona inmuebles de la misma operación» correspondía a la regla que compara precios dentro de Venta, Alquiler o Anticrético. La pantalla ahora garantiza esa selección y la limpia al cambiar la operación. El botón requiere al menos dos alternativas y la lista impide superar cuatro. En Android la selección ocupa una lista desplazable y el botón de comparación permanece disponible al pie de la pantalla.

Las consultas de entorno se deshabilitan si falta la ubicación y explican dónde completarla. En la bolsa se excluyen propiedades con propuestas activas para la misma solicitud; la web desplaza la vista al formulario de propuesta. Editar o crear una variante de inversión también dirige al formulario correspondiente. Los nombres de las variantes respetan el límite de 120 caracteres.

Los errores de validación y los motivos de conflicto se muestran en español sin respuestas técnicas completas ni avisos duplicados. Al detectar una versión obsoleta se vuelven a consultar los datos actuales; el editor Android evita reenviar esa misma edición. Las propuestas en conflicto permanecen disponibles para revisión en Sincronización de servicios.

La [validación del código de esta revisión](https://github.com/bmateo637coder/SI2proy/actions/runs/47561178298) completó 114 pruebas backend, compilación Angular, 17 pruebas unitarias web, 23 recorridos Playwright y 37 pruebas Flutter. Incluye regresiones para cambio de operación, ubicación ausente, propuestas duplicadas y mensajes de conflicto. La comprobación sobre la web publicada completó creación, edición y eliminación de un escenario personal, guardado de preferencias y publicación, oferta, aceptación y confirmación de una colaboración entre dos inmobiliarias, sin ventas ni pagos. También comprobó comparación, entorno real, consulta de escenarios offline y ancho de 375 píxeles, sin errores JavaScript.

La integración Android de la [ejecución 47561196756](https://github.com/bmateo637coder/SI2proy/actions/runs/47561196756) completó las tres suites del emulador con SQLite nativo. El recorrido de las nuevas herramientas comprueba cambio de operación y reinicio de selección, comparación explicada, configuración y guardado de un escenario, preferencias del entorno y publicación de una solicitud desde una inmobiliaria concreta. La espera del test sigue el resultado de la escritura nativa, que puede terminar entre fotogramas, para comprobar su confirmación efectiva.

La entrega Android 3.4.1 usa el paquete `com.inmobiliaria.inmobiliaria_mobile`, código `2843`, SDK mínimo 24 y objetivo 36; ocupa 64662654 bytes. SHA-256: `bfaebacf37533732f0a3768379a3d2da9dea0d79ce02420f6164ff0cb3649740`. Se comprobó el certificado `bf728aa48472f871efb796107ebeb25e3c4484a843232952bb915bf12953ecd2`, igual al anterior, y la descarga pública sin autenticación coincide con el artefacto firmado. Código del APK: `753d94cde668fde5118d6cca985a32e03a36dc28`. Instalar sobre la versión anterior y abrir una vez con Internet para actualizar la copia local.

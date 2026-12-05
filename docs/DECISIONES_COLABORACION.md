# Comparación, inversión, colaboración y entorno

Las cuatro herramientas tienen pantallas Angular y Flutter nativas. En la web se encuentran en el menú principal; en Android, en «Todo» usando el buscador del centro de trabajo.

| Herramienta | Web | Android |
| --- | --- | --- |
| Comparador inteligente | `/dashboard/comparar` | `/comparar` |
| Rentabilidad de inversión | `/dashboard/rentabilidad` | `/rentabilidad` |
| Bolsa entre inmobiliarias | `/dashboard/bolsa` | `/bolsa` |
| Entorno del inmueble | `/dashboard/entorno` | `/entorno` |

## Comparador

Selecciona entre dos y cuatro inmuebles de la misma operación. Cambia la importancia de precio, superficie, ubicación y características de 0 a 10. Indica zona, habitaciones, garaje y amueblado que prefieres. El asistente multicriterio ordena las alternativas, explica cada criterio y muestra la ficha comparativa. El precio se puntúa relativo al rango seleccionado, la superficie respecto al mayor valor, la ubicación por coincidencia textual de zona/dirección y las características por proporción de requisitos satisfechos. Un dato ausente o un criterio sin requisito no aporta puntos; nunca se inventan características. Un empate se desempata por precio e identificador y se informa al usuario. No depende de una clave generativa externa y permite repetir la decisión sin conexión.

## Rentabilidad

Todos los importes se expresan en USD. Inversión = precio + gastos de compra + reforma. Ingreso cobrado = alquiler mensual × (12 − meses vacíos). Gastos = gastos anuales + mantenimiento anual + administración sobre el ingreso cobrado. Flujo neto = ingreso − gastos; rentabilidad neta = flujo / inversión × 100. Recuperación simple = inversión / flujo, únicamente si el flujo es positivo. Se calcula también la ocupación mínima que cubre gastos. Son escenarios sin financiación ni revalorización; no crean contratos, pagos, ventas ni liquidaciones.

Cada usuario guarda sus propios escenarios en el alcance seleccionado. Puede editar, duplicar como variante, eliminar y comparar inversión, vacancia, rentabilidad y recuperación. Las versiones detectan cambios concurrentes.

## Bolsa

Solo el personal de las inmobiliarias accede a la bolsa. Las solicitudes son publicaciones voluntarias visibles a otras empresas; no incluyen vínculos a fichas privadas de clientes. Una empresa concreta publica operación, presupuesto, zona, habitaciones y descripción. Otra ofrece exclusivamente un inmueble propio disponible que cumpla esos criterios. El sistema calcula el reparto complementario de la comisión (suma 100 %).

La solicitante acepta las condiciones y la oferente confirma el acuerdo. Solo entonces pasa a «Acordada». Se revalida la disponibilidad y la fotografía de las condiciones del inmueble en ambas acciones. Cambios de precio o características requieren una propuesta nueva. Cerrar una solicitud rechaza propuestas pendientes. Retirar y rechazar están disponibles para las partes correspondientes antes de acordar. Un acuerdo definitivo conserva sus términos e historial, y no liquida dinero. El superadministrador selecciona una inmobiliaria para operar; en «Todas» consulta solicitudes y propuestas de todas las empresas. Cada empresa solo consulta las propuestas en las que participa.

## Entorno

Se consulta [Overpass QL](https://wiki.openstreetmap.org/wiki/Overpass_API/Overpass_QL) de OpenStreetMap para hospitales, universidades, supermercados y transporte dentro de 5 km. Los resultados se guardan en SQL con fuente, coordenadas y fecha; consultas recientes de la misma ubicación reutilizan la descarga durante 24 horas. No se solicitan datos de ubicación del teléfono. Una ficha sin coordenadas explica cómo completarlas, sin inventar ubicaciones. Si cambian las coordenadas del inmueble se excluye la descarga de la ubicación anterior.

Cada cliente guarda importancia de 0 a 10 por categoría y radio de 200 a 5000 metros. El ajuste considera el servicio más próximo por categoría y su distancia relativa dentro del radio. Se muestran nombres, categorías, distancias y enlaces al mapa. Las distancias son en línea recta, no tiempos de viaje. OpenStreetMap puede tener cobertura incompleta: no encontrar un servicio no confirma que no exista. Las consultas nuevas al proveedor requieren Internet; las descargas anteriores y los cálculos quedan disponibles sin conexión.

## Copia local y sincronización

La descarga automática añade inmuebles autorizados, entornos ya consultados, escenarios propios, preferencias y bolsa autorizada. IndexedDB en web y SQLite en Android conservan la copia por usuario, permisos y alcance. La primera descarga necesita conexión. Comparar y simular se calculan localmente. Escenarios, preferencias, publicaciones, propuestas y acciones de colaboración se guardan en la cola durable con UUID. Un cambio pendiente no se presenta como acuerdo confirmado. El servidor vuelve a validar permisos, referencias, condiciones y versiones dentro de la misma transacción que guarda el recibo, evitando duplicados en reintentos. Los conflictos se revisan desde Sincronización de servicios.

## Datos y validaciones

La migración crea tablas nuevas de forma aditiva sin reemplazar datos anteriores. `scripts/populate_decision_demo.py` crea únicamente ejemplos `[DEMO DEC]`: tres escenarios por alcance, solicitudes y propuestas en varios estados. Las consultas del entorno usan datos reales de OpenStreetMap, no puntos de interés ficticios. La carga es repetible sin duplicar ejemplos y no modifica inmuebles, contraseñas ni movimientos financieros.

La web muestra mensajes en español junto a campos vacíos, formatos inválidos y valores fuera de rango. Los formularios nuevos Android validan campos vacíos, espacios, rangos, enteros y decimales. La API devuelve errores con el nombre del campo y rechaza texto obligatorio vacío también en entidades administrativas existentes.

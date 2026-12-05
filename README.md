# SI2proy

## Evolución del segundo parcial

Se incorporaron planes y sucursales SaaS, operación offline web (PWA + IndexedDB) y móvil (SQLite), sincronización idempotente, reportes por lenguaje natural y dashboard ML. La revisión, instalación, migración aditiva, pruebas y modelos ICONIX/UML están en [docs/PARCIAL2.md](docs/PARCIAL2.md). Los resultados de las verificaciones están en [docs/VALIDACION.md](docs/VALIDACION.md).

Antes de usar las nuevas funciones, ejecutar `backend/migrate_parcial2.py` con la base elegida. Para desarrollo web con backend local: `npm run start:local`; para probar la PWA local: `npm run build:local` y `npm run preview`.

Sistema Inmobiliario "Raíces" — monorepo con las tres partes del proyecto.

## Estructura

| Carpeta    | Tecnología        | Descripción                                    |
|------------|-------------------|------------------------------------------------|
| `backend/` | Python + FastAPI  | API REST, autenticación JWT, PostgreSQL (SQLAlchemy) |
| `frontend/`| Angular           | Panel web (comercial / administración)          |
| `mobile/`  | Flutter           | App Android: SaaS, catálogo, reportes, IA y SQLite offline   |

## Backend (`backend/`)

API FastAPI modular: `main.py` (rutas y seguridad), `schemas.py` (Pydantic),
`auth.py` (JWT + bcrypt), `database/` (modelos SQLAlchemy y conexión).

### Configuración

Copiar `.env.example` a `.env`:

```
DATABASE_URL=postgresql://usuario:password@host:5432/bd
JWT_SECRET_KEY=...
BITACORA_FERNET_KEY=...
SEED_ADMIN_PASSWORD=...
DEFAULT_ADMIN_PASSWORD=...
```

### Puesta en marcha local

```bash
python -m venv .venv
.venv/Scripts/pip install -r requirements.txt
.venv/Scripts/python seed_local_demo.py     # crea esquema + datos demo
.venv/Scripts/python -m uvicorn main:app --host 0.0.0.0 --port 8000
```

> Requiere una base PostgreSQL existente. La IA usa el cliente REST de Gemini;
> configurar `GEMINI_API_KEY` para activar el proveedor. El servidor crea
> la carpeta `uploads/` automáticamente.

### Endpoints principales

| Método | Ruta                                  | Uso                          |
|--------|---------------------------------------|------------------------------|
| POST   | `/login`                              | Iniciar sesión (JWT)         |
| GET    | `/users/me`                           | Perfil del usuario           |
| PUT    | `/users/me/password`                  | Cambiar contraseña           |
| POST   | `/forgot-password`                    | Recuperar contraseña         |
| GET/POST | `/modulo_inmuebles/clientes`        | Listar / registrar clientes  |
| PUT/DELETE | `/modulo_inmuebles/clientes/{id}`  | Editar / eliminar cliente    |

## Frontend (`frontend/`)

Aplicación Angular estándar.

```bash
npm install
ng serve       # desarrollo (http://localhost:4200)
ng build       # producción → dist/
```

## Mobile (`mobile/`)

[Descargar APK Android 3.4.0](https://github.com/bmateo637coder/SI2proy/releases/download/mobile-3.4.0-40/Raices-3.4.0.apk) · [Guía de uso móvil](mobile/README.md) · [Nuevas herramientas y validación](docs/DECISIONES_COLABORACION.md) · [Validación y despliegue del sprint 4](docs/VALIDACION_SPRINT4.md).

App Flutter con selección de una o todas las inmobiliarias, reportes/IA y operaciones offline. La URL de la API se define en `lib/core/config/api_constants.dart`
y puede sobrescribirse en build/run:

```bash
flutter run --dart-define=API_BASE_URL=https://raices-backend-n1yy.onrender.com
flutter build apk --dart-define=API_BASE_URL=https://<backend-publico>/
```

## Despliegue (gratuito)

- **Frontend:** GitHub Pages (rama `gh-pages`).
- **Backend:** servicio web y PostgreSQL en Render. La base gratuita actual vence el 22 de diciembre de 2026; conservar respaldos y migrar o ampliar el plan antes de esa fecha.
- **Mobile:** APK publicado como GitHub Release.

La revisión para la presentación final, capturas y pruebas están en [REVISION_FINAL.md](docs/REVISION_FINAL.md). Las pantallas de [predicciones de ventas/demanda y conversión multimoneda](docs/PREDICCIONES_MONEDA.md) están disponibles en web y Android.

## Embudo comercial y workflow inteligente

Web: **Embudo comercial · Kanban** y **Workflow inteligente con IA** en el menú. Android: buscar «Kanban» o «workflow» en **Todo → Centro de trabajo**. Oportunidades con seguimiento, responsables, etapas e historial; planes de tareas clasificados con Gemini o reglas locales identificadas. Ambos módulos permiten consulta y cambios offline con sincronización y revisión de conflictos. [Guía y pruebas](docs/EMBUDO_WORKFLOW.md).

## Comparación, inversión, colaboración y entorno

Web: accesos en el menú principal. Android: buscar «Comparador», «Rentabilidad», «Bolsa» o «Entorno» en **Todo → Centro de trabajo**. Comparación explicada de hasta cuatro propiedades; rentabilidad con gastos, vacancia y escenarios guardados; bolsa de solicitudes con propuestas, doble confirmación y reparto de comisiones; servicios cercanos de OpenStreetMap con preferencias personales. Incluye cálculos locales, copia offline y sincronización con conflictos. [Guía de uso y comprobaciones](docs/DECISIONES_COLABORACION.md).

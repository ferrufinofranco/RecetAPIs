# RecetAPIs

RecetAPIs es un recetario colaborativo. Cualquier visitante puede consultar el catálogo y las personas registradas pueden proponer recetas o cambios. Un administrador revisa las propuestas antes de publicarlas. El versionado permite corregir una receta sin interrumpir la consulta de su versión publicada.

- [Repositorio público en GitHub](https://github.com/ferrufinofranco/RecetAPIs)
- [Sitio desplegado en Netlify](https://recetapis.netlify.app/) · La portada devolvió HTTP 401 en la consulta sin sesión del 13/11/2026.

## Arquitectura y tecnologías

```mermaid
flowchart LR
    Hosting["Netlify o Docker con Nginx"] -->|Sirve dist| SPA["SPA Vue 3 en el navegador"]
    SPA -->|SDK oficial| Auth["Supabase Auth"]
    SPA -->|Axios · REST y RPC| API["PostgREST"]
    SPA -->|SDK oficial| Storage["Supabase Storage"]
    API --> DB["PostgreSQL · RLS y funciones"]
    SPA --- SW["Workbox · precaché de la interfaz"]
```

| Capa | Responsabilidad |
| --- | --- |
| Vue 3, Vite, Vue Router y Pinia | Componentes y vistas, compilación, navegación y estado de autenticación. El proyecto combina JavaScript y TypeScript. |
| Supabase Auth y Axios | El SDK administra la sesión. Axios llama a `/rest/v1/` con la clave publicable y agrega el JWT del usuario cuando hay sesión. |
| PostgreSQL y PostgREST | Las políticas Row Level Security (RLS) determinan qué filas puede consultar cada actor. Las funciones RPC validan autoría o rol y aplican transiciones de negocio. |
| Supabase Storage | Imágenes de recetas en el bucket público `recetas-imagenes`. La visibilidad del archivo por URL es independiente de la visibilidad de la receta. |
| Vite PWA y Workbox | Manifest, íconos, service worker y actualización confirmada por el usuario. |
| Vitest, Vue Test Utils y `node:test` | Pruebas de componentes, navegación y contratos de cliente. La suite real de RLS se ejecuta aparte. |

La aplicación estática se sirve desde Netlify o Nginx. El navegador se comunica directamente con Supabase. Las consultas y escrituras están en [`src/services/`](src/services/) y el esquema, las políticas y las funciones de referencia están en [`supabase/migrations/`](supabase/migrations/). Los guards de [Vue Router](src/router/authGuard.js) controlan el acceso a las pantallas. Supabase aplica la autorización a las peticiones.

## Funcionalidades por rol

| Rol | Funcionalidades |
| --- | --- |
| Visitante | Consultar el catálogo de recetas publicadas, buscar por título, filtrar por categoría, abrir el detalle, registrarse e iniciar sesión. |
| Usuario | Crear recetas con categorías, ingredientes, pasos ordenados e imagen opcional. Consultar estados y motivos en **Mis recetas**, editar propuestas pendientes, corregir rechazos, proponer cambios sobre publicaciones y dar de baja recetas propias. Solicitar ingredientes y consultar su estado desde **Crear receta**. |
| Administrador | Usar las funciones de una cuenta autenticada y acceder a `/admin` para aprobar o rechazar propuestas, gestionar categorías e ingredientes, resolver solicitudes, gestionar recetas y consultar estadísticas. Puede dar de baja recetas y editar directamente una publicada cuando no hay propuesta pendiente. |

En administración, **General** está protegida. La baja de una categoría reasigna a General las versiones que quedarían sin categorías. Un ingrediente desactivado sigue visible en las recetas existentes. Una solicitud se puede aprobar creando un ingrediente, rechazar o asociar a un ingrediente activo existente.

## Aprobación y versionado

- `recetas` conserva la identidad y autoría. `receta_versiones` guarda el contenido y su estado. Las categorías, los ingredientes y los pasos se vinculan mediante `version_id`.
- El alta genera una versión `pendiente`. Editar una pendiente conserva su ID. Corregir una `rechazada` genera una nueva pendiente y conserva el rechazo con su motivo.
- Una propuesta sobre una receta publicada conserva la publicación vigente mientras se revisa. Al aprobarla, la versión previa pasa a `anterior` y la nueva a `publicada`. Si se rechaza, el catálogo sigue mostrando la publicación vigente. El enlace público conserva el ID de la receta.
- Una edición directa administrativa crea una nueva publicación y conserva la anterior. La baja lógica marca `eliminada_en`, descarta la propuesta pendiente si existe y retira la receta del catálogo.
- Las funciones SQL de referencia bloquean la fila de la receta para serializar cambios de versión. Índices únicos parciales limitan cada receta a una versión publicada y una pendiente.

## Instalación local

Requisitos: Node.js `^22.18.0 || >=24.12.0`, npm y acceso a un proyecto Supabase ya preparado con el esquema, las políticas, las RPC y el bucket de la aplicación. CI y Docker usan Node.js 24.19.0. Vite y Docker sirven el frontend. La preparación de Supabase corresponde al operador del proyecto.

```sh
git clone https://github.com/ferrufinofranco/RecetAPIs.git
cd RecetAPIs
npm ci
```

Creá un archivo `.env` en la raíz con los valores públicos de tu entorno. El ejemplo usa valores ficticios.

```dotenv
VITE_SUPABASE_URL=https://tu-proyecto.supabase.co
VITE_SUPABASE_PUBLISHABLE_KEY=sb_publishable_REEMPLAZAR
```

Las variables `VITE_*` quedan incluidas en el JavaScript del navegador. Reservá los secretos y las claves `service_role` para entornos de servidor. Si Supabase exige confirmación de email, la lista de redirects permitidos debe incluir la URL exacta de la app con `/login`, por ejemplo `http://localhost:5173/login`. Para probar el panel usá una cuenta administradora ya configurada. El registro crea perfiles con rol `usuario` mediante el trigger documentado.

```sh
npm run dev
```

Abrí [la aplicación local](http://localhost:5173/). En PowerShell podés usar `npm.cmd` si la ejecución de `npm.ps1` está restringida.

## Asistente RecetAPIs

Abrí **Asistente IA** desde el botón flotante. En escritorio se abre un panel lateral y en celular ocupa la pantalla. Los enlaces a `/asistente` siguen abriendo el chat desde el catálogo. La conversación vive en memoria y continúa al cerrar el panel o visitar una receta. Se borra al recargar la página, cerrar sesión o pulsar **Nueva conversación**. Envía hasta tres turnos anteriores y un mensaje nuevo de hasta 600 caracteres.

La Edge Function `asistente` comprueba el JWT con Supabase Auth y consulta el catálogo bajo RLS. Busca coincidencias por título, ingredientes y categorías, con un filtro de tiempo cuando se indican minutos. Envía hasta cinco candidatas en una llamada a GroqCloud y vuelve a comprobar la publicación de las recetas recomendadas antes de devolver las tarjetas. Los consejos y motivos son generados por el modelo. Los títulos, enlaces y datos de las tarjetas provienen del catálogo. Los textos del chat se envían a GroqCloud para generar la respuesta.

### Activación manual en Supabase

1. En el SQL Editor del proyecto autorizado, aplicá [`16_recetario_cuota_asistente.sql`](supabase/migrations/16_recetario_cuota_asistente.sql) después de las migraciones anteriores. El contador admite 20 consultas por usuario y fecha de Buenos Aires. Una consulta reservada cuenta incluso si se interrumpe o el proveedor falla.
2. Creá una clave de GroqCloud en una organización con el plan gratuito. En **Edge Functions → Secrets** del proyecto Supabase, guardá `GROQ_API_KEY` y `GROQ_MODEL=qwen/qwen3.8-27b`. Guardá la clave únicamente como secreto de la función. [Límites del plan gratuito](https://console.groq.com/docs/rate-limits) · [Secretos en Supabase](https://supabase.com/docs/guides/functions/secrets).
3. Con Supabase CLI, desde la raíz del repositorio, ejecutá lo siguiente reemplazando `TU_PROJECT_REF`. El archivo [`supabase/config.toml`](supabase/config.toml) delega la verificación de la sesión a la función, que autentica el JWT antes de reservar cuota o consultar el catálogo. [Despliegue de Edge Functions](https://supabase.com/docs/guides/functions/deploy).

   ```sh
   supabase login
   supabase functions deploy asistente --project-ref TU_PROJECT_REF --use-api
   ```

### Prueba de punta a punta

1. Configurá el frontend local con la URL y clave publicable del mismo proyecto Supabase y ejecutá `npm run dev`. Abrí `/asistente` sin sesión y verificá que se muestre la invitación a iniciar sesión.
2. Ingresá con una cuenta de prueba. Preguntá por ingredientes de alguna receta publicada que conozcas y abrí la tarjeta para verificar el detalle. Volvé al chat y preguntá «¿Qué ingredientes me faltarían?» o «Quiero algo rápido, máximo 30 minutos».
3. Preguntá por una receta dada de baja o una versión pendiente conocida. Confirmá que no aparezca su tarjeta. Probá también una consulta general, por ejemplo «¿Puedo reemplazar la manteca por aceite?».
4. Con una cuenta de prueba y cuota sin usar, comprobá que la consulta 21 del mismo día quede bloqueada. Espaciá los mensajes si el plan de GroqCloud devuelve antes un límite de proveedor. Para comprobar concurrencia, enviá dos consultas simultáneas desde pestañas distintas después de consumir 19 y verificá que solo una reserva se acepte.

## Estadísticas de Administración

La pestaña **Estadísticas** usa `DashboardView.vue`, el composable `useDashboard.js` y el cliente Axios del proyecto. Muestra cuatro indicadores, rankings de categorías e ingredientes, una distribución de estados y una tabla de autores. **Exportar PDF** abre el diálogo de impresión A4 con el filtro y los datos visibles.

| Métrica | Cálculo | Filtro por categoría |
| --- | --- | --- |
| Recetas publicadas | Recetas sin baja lógica con una versión `publicada`. El esquema permite una sola versión publicada por receta. | Sí |
| Versiones pendientes | Versiones `pendiente` de recetas sin baja, incluidas las que todavía no tienen publicación. | No |
| Autores publicados | Autores distintos de recetas publicadas vigentes. | Sí |
| Ingredientes activos | Filas de `ingredientes` con `activo = true`. | No |
| Recetas por categoría | Hasta diez categorías ordenadas por recetas distintas según la publicación vigente. Una receta puede contar en varias categorías. | Sí |
| Ingredientes más utilizados | Hasta diez ingredientes ordenados por recetas vigentes distintas que los contienen. Se incluyen los inactivos que siguen en alguna publicación. | Sí |
| Estados de moderación | Versiones `publicada`, `pendiente`, `rechazada`, `anterior` y `descartada` de recetas sin baja. Cada porcentaje usa el total de esas versiones. | No |
| Participación de autores | Hasta diez autores ordenados por recetas publicadas vigentes. Se muestra el nombre público o «Sin nombre público». | Sí |

El filtro conserva todas las etiquetas de las recetas seleccionadas. Axios envía `POST /rest/v1/rpc/estadisticas_admin` con `p_categoria_id` en `null` para todas las categorías, o con el ID seleccionado como texto decimal. La RPC agrega los datos en PostgreSQL y devuelve un solo objeto JSON, por lo que la paginación de PostgREST no trunca los resultados. Además del guard de `/admin`, la RPC comprueba el rol `admin` con `auth.uid()` y `profiles.rol`.

Aplicá [la migración 17](supabase/migrations/17_recetario_estadisticas_admin.sql) en el proyecto Supabase donde se usará el dashboard. Si la API devuelve `PGRST202`, verificá la función con `select to_regprocedure('public.estadisticas_admin(bigint)');`. Un resultado `null` indica que falta aplicar la migración. Si la función existe, actualizá la caché con `notify pgrst, 'reload schema';`.

La prueba de agregados y permisos en PostgreSQL usa [fixtures SQL](tests/integration/estadisticas.sql) y se ejecuta por separado en una base local vacía con las migraciones aplicadas.

## Pruebas y compilación

```sh
npm test
npm run build
node tools/verificar-pwa.mjs
```

`npm test` ejecuta `test:unit` (Vitest con jsdom) y `test:legacy` (`node:test`). Las pruebas habituales usan dobles para Auth y REST. En la revisión del 13/11/2026 pasaron 155 pruebas Vitest y 78 de `node:test`, el chequeo de tipos, el build y la verificación estática de la PWA.

`npm run test:rls` es una suite aparte que escribe datos de prueba en Supabase. Requiere un proyecto exclusivo de testing y tres cuentas ya preparadas. El [informe de RLS](docs/integracion/pruebas-rls.md) registra ocho casos reales aprobados el 12/11/2026 en el entorno de testing autorizado.

## PWA

```sh
npm run build
npm run preview -- --host localhost --port 4173
```

Abrí [la vista previa](http://localhost:4173/) en un navegador compatible y buscá la opción de instalar RecetAPIs. El service worker se registra con un build de producción y requiere un contexto seguro, como HTTPS o localhost. El precaché cubre la interfaz compilada. Las recetas, el inicio de sesión y los guardados dependen de la conexión a Supabase. El aviso de actualización permite posponerla y bloquea la recarga si hay cambios sin guardar. Consultá el [protocolo de verificación en navegador](docs/PWA.md).

## Docker y Nginx

El [Dockerfile](Dockerfile) compila la SPA con Node y copia `dist/` a la imagen final de Nginx. Las variables públicas se incorporan en el build. Reconstruí la imagen para cambiar de proyecto Supabase.

```powershell
$env:VITE_SUPABASE_URL = Read-Host 'URL de Supabase'
$env:VITE_SUPABASE_PUBLISHABLE_KEY = Read-Host 'Clave publicable de Supabase'
docker build --build-arg VITE_SUPABASE_URL --build-arg VITE_SUPABASE_PUBLISHABLE_KEY -t recetapis:local .
docker run --rm -p 127.0.0.1:8080:80 recetapis:local
```

Abrí [la app en Nginx](http://localhost:8080/) y recargá `/login` para comprobar el fallback de la SPA. La [configuración de Nginx](nginx/default.conf) devuelve 404 para assets inexistentes y distingue la revalidación de HTML y archivos PWA de la caché de los assets con hash.

## GitHub Actions y Netlify

- [CI](.github/workflows/ci.yml) ejecuta instalación limpia, tests, build y verificación PWA en pushes y pull requests a `main`, y bajo ejecución manual.
- El job de despliegue se habilita tras CI exitoso para un push a `main` protegida. Compila el mismo commit con las variables de producción, verifica la PWA y comprueba que el commit siga en la punta de `main` antes de subir `dist/` con Netlify CLI. Usa las variables `VITE_SUPABASE_URL`, `VITE_SUPABASE_PUBLISHABLE_KEY`, `NETLIFY_SITE_ID` y el secreto `NETLIFY_AUTH_TOKEN` del entorno `production`. [Ejecución exitosa de CI y despliegue](https://github.com/ferrufinofranco/RecetAPIs/actions/runs/43477379995)
- [`netlify.toml`](netlify.toml) define el fallback a `index.html`, conserva la prioridad de los recursos existentes y configura la revalidación de caché.
- [Docker smoke](.github/workflows/docker-smoke.yml) es manual. Construye la imagen con configuración ficticia y comprueba Nginx, el fallback, los códigos HTTP y los archivos PWA. La suite real de RLS se ejecuta por separado de ambos workflows.

## Documentación técnica

- [Auditoría de Supabase](docs/integracion/auditoria-supabase.md) e [inventario SQL de solo lectura](docs/integracion/inventario-solo-lectura.sql)
- [Protocolo de integración funcional](docs/integracion/protocolo-manual.md) e [informe de pruebas reales de RLS](docs/integracion/pruebas-rls.md)

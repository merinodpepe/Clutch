# Cómo gestionamos la base de datos de Clutch

> Estado: **PROPUESTA**, pendiente de validar por Pepe. Hasta que se apruebe, no se aplica nada en ningún proyecto de Supabase.
> Qué hay ya implementado y cómo probarlo: [README.md](README.md). Referencia de tablas, vistas, funciones y políticas: [REFERENCE.md](REFERENCE.md).

Este documento es para las personas y para los Claude que trabajan en el repo. Si vas a tocar la base de datos, léelo entero antes.

## 1. Principios

1. **El repo es la verdad, Supabase es una copia.** Todo cambio de esquema vive en `supabase/migrations/` dentro del repo. Nadie crea tablas, columnas, políticas ni funciones a mano desde el panel de Supabase (Table Editor / SQL Editor) en un entorno compartido.
2. **`core/` define, `supabase/` implementa.** Primero se cambia `core/entities.md`, `core/enums.md` o `core/permissions.md`; en el MISMO PR se escribe la migración que lo implementa y se actualiza `docs/database/README.md`.
3. **Las migraciones son inmutables.** Una migración que ya está en `main` nunca se edita ni se borra. Para corregir algo se escribe una migración nueva.
4. **Una migración, un propósito.** Nombres descriptivos: `YYYYMMDDHHMMSS_add_exam_location_to_exams.sql`.
5. **Sin datos reales fuera de producción.** Local y tests usan solo `supabase/seed.sql` (ficticio).

## 2. Entornos

| Entorno | Dónde | Para qué | Quién aplica cambios |
|---|---|---|---|
| Local / efímero | Postgres 16 temporal (`scripts/db-test.sh`) o `supabase start` (Docker) | Desarrollar y pasar tests | Cualquiera (Claude incluido) |
| Staging | Un proyecto Supabase "clutch-staging" (UE) | Probar el conjunto antes de una autoescuela real; demo | Solo tras merge en `main`, vía CI o Pepe |
| Producción | Un proyecto Supabase por autoescuela (UE), todos con las mismas migraciones | Datos reales | Solo Pepe (o CI con su aprobación), nunca un Claude por su cuenta |

- Las claves (`service_role`, contraseña de BD, tokens de Supabase) **no** se guardan en el repo ni en el frontend. Van en los secretos de Vercel / GitHub Actions.
- Producción solo recibe migraciones que ya pasaron por staging.
- Antes de aplicar en producción: copia de seguridad (Supabase PITR o `pg_dump`) y comprobación de que se puede restaurar.

## 3. Flujo de un cambio (paso a paso)

1. **Sincronizar:** `git fetch origin && git log origin/main --oneline -5`. Mirar si hay migraciones nuevas en `supabase/migrations/` que no tengas.
2. **Rama propia:** `claude/<tema>` o `db/<tema>`. Nunca trabajar directamente en `main`.
3. **Cambiar `core/`** si el cambio toca datos, enums o permisos.
4. **Crear la migración** con fecha-hora actual: `supabase migration new <nombre>` (o crear el archivo a mano con el mismo formato).
5. **Actualizar** `docs/database/README.md` (diagrama, decisiones) y `scripts/db-test.sh --reference` (regenera REFERENCE.md) y, si aplica, `supabase/seed.sql` y `supabase/tests/`.
6. **Testear:** `scripts/db-test.sh` (aplica todas las migraciones desde cero + seed + tests de permisos). Debe pasar entero.
7. **Volver a sincronizar** antes de subir (ver §4).
8. **PR** a `main` con: qué cambia en `core/`, qué migraciones añade, resultado de tests. Todo lo que toque datos, permisos o pagos lleva revisión de seguridad (Opus) antes de merge.
9. **Merge** lo hace Pepe.
10. **Aplicar** en staging y después en producción: lo hace Pepe o la CI tras su aprobación (`supabase db push`).

## 4. Cómo evitamos conflictos entre los dos Claude

- **Reparto por zona:**
  - El Claude de definición (fase 1) es dueño de `CLAUDE.md`, `core/` y las carpetas de rol (`director/`, `secretaria/`, `profesor/`, `alumno/`).
  - El Claude de base de datos es dueño de `supabase/`, `scripts/db-test.sh` y `docs/database/`.
  - Si uno necesita cambiar la zona del otro, lo hace en un PR pequeño y lo menciona en la descripción; si el cambio altera el diseño, pregunta a Pepe antes.
- **Orden de merge:** un cambio de `core/` se mergea antes que (o junto con) la migración que lo implementa. Nunca una migración que use algo que `core/` no recoge.
- **Choque de timestamps:** si al sincronizar aparece una migración de `main` con fecha posterior a la tuya, renombra la tuya con una fecha nueva (aún no está en `main`, así que se puede) y re-ejecuta los tests.
- **Un solo PR de esquema abierto a la vez.** Si hay uno abierto, el segundo espera o se basa en esa rama.
- **Revisar antes de cada cambio y antes de cada push** (regla del proyecto). Nada de force push.
- **IDs estables:** un `ENT-*` o `ENUM-*` eliminado no se reutiliza; en BD se elimina con una migración nueva y se marca `DEPRECATED` en `core/`.

## 5. Varias autoescuelas, una plantilla

Cada autoescuela tiene su propia base de datos (decisión de Pepe, 2026-11-28), sin `school_id`. Todas reciben exactamente las mismas migraciones, en el mismo orden:

- Alta de una autoescuela nueva: crear su proyecto Supabase (UE), aplicar todas las migraciones (`supabase db push`), insertar su fila en `school_profile` y `school_settings`, y cargar precios y plantillas. Nada de esquema propio por cliente: la personalización va en `school_settings`, `price_items` y `message_templates`.
- Al publicar una migración nueva, se aplica a todas las instancias. Conviene una lista de instancias (sin claves) y un script o Action que las recorra, para que ninguna se quede atrás.

## 6. Qué NO se hace

- Editar el esquema desde el panel de Supabase en staging o producción.
- Editar una migración ya mergeada.
- Cargar datos reales en local, staging o tests.
- Poner la `service_role` key en el frontend o en el repo.
- Borrar datos o tablas sin pedir permiso a Pepe (regla del proyecto).

## 7. Pendiente de decidir con Pepe

- ¿Creamos ya el proyecto de staging, o seguimos solo en local hasta tener la primera pantalla?
- ¿Quién aplica migraciones en producción: Pepe a mano con `supabase db push`, o una GitHub Action con aprobación manual?
- ¿Qué pasa con el proyecto "Clutch" que ya existe en Supabase? Si tiene tablas creadas a mano, conviene exportarlas (`supabase db pull`) para compararlas, y después empezar limpio desde las migraciones.

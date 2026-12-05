-- Agregados de solo lectura para Administración > Estadísticas.
begin;

create or replace function recetario_private.estadisticas_admin_internal(p_categoria_id bigint)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $cuerpo$
begin
    if not exists (
        select 1 from public.profiles p
        where p.id = (select auth.uid()) and p.rol = 'admin'
    ) then
        raise exception 'Se requiere un perfil administrador' using errcode = '42501';
    end if;

    return (
        with catalogo as (
            -- El índice receta_una_version_publicada garantiza una fila por receta.
            select r.id as receta_id, r.autor_id, v.id as version_id
            from public.recetas r
            join public.receta_versiones v on v.receta_id = r.id and v.estado = 'publicada'
            where r.eliminada_en is null
              and (p_categoria_id is null or exists (
                  select 1 from public.receta_categorias rc
                  where rc.version_id = v.id and rc.categoria_id = p_categoria_id
              ))
        ),
        categorias as (
            select ca.nombre, count(distinct c.receta_id) as cantidad
            from catalogo c
            join public.receta_categorias rc on rc.version_id = c.version_id
            join public.categorias ca on ca.id = rc.categoria_id
            group by ca.id, ca.nombre
            order by cantidad desc, ca.nombre, ca.id
            limit 10
        ),
        ingredientes as (
            select i.nombre, count(distinct c.receta_id) as cantidad
            from catalogo c
            join public.receta_ingredientes ri on ri.version_id = c.version_id
            join public.ingredientes i on i.id = ri.ingrediente_id
            group by i.id, i.nombre
            order by cantidad desc, i.nombre, i.id
            limit 10
        ),
        recetas_por_autor as (
            select autor_id, count(*) as cantidad
            from catalogo
            group by autor_id
        ),
        autores as (
            select a.autor_id, a.cantidad,
                case
                    -- El alta de perfiles puede usar la parte local del correo como nombre.
                    when p.nombre is null or btrim(p.nombre) = '' or strpos(p.nombre, '@') > 0
                      or lower(btrim(p.nombre)) = lower(split_part(p.email, '@', 1))
                    then 'Sin nombre público'
                    else btrim(p.nombre)
                end as nombre
            from recetas_por_autor a
            join public.profiles p on p.id = a.autor_id
            order by a.cantidad desc, nombre, a.autor_id
            limit 10
        ),
        moderacion as (
            select v.estado, count(*) as cantidad
            from public.receta_versiones v
            join public.recetas r on r.id = v.receta_id
            where r.eliminada_en is null
            group by v.estado
        )
        -- Una sola respuesta escalar, sin paginación ni exposición de filas privadas.
        select jsonb_build_object(
            'recetas_publicadas', (select count(*) from catalogo),
            'versiones_pendientes', coalesce((select cantidad from moderacion where estado = 'pendiente'), 0),
            'autores_distintos', (select count(*) from recetas_por_autor),
            'ingredientes_activos', (select count(*) from public.ingredientes where activo),
            'categorias', coalesce((
                select jsonb_agg(jsonb_build_object('nombre', nombre, 'cantidad', cantidad) order by cantidad desc, nombre)
                from categorias
            ), '[]'::jsonb),
            'ingredientes', coalesce((
                select jsonb_agg(jsonb_build_object('nombre', nombre, 'cantidad', cantidad) order by cantidad desc, nombre)
                from ingredientes
            ), '[]'::jsonb),
            'autores', coalesce((
                select jsonb_agg(jsonb_build_object('nombre', nombre, 'cantidad', cantidad) order by cantidad desc, nombre, autor_id)
                from autores
            ), '[]'::jsonb),
            'moderacion', coalesce((select jsonb_object_agg(estado, cantidad) from moderacion), '{}'::jsonb),
            'opciones_categorias', coalesce((
                select jsonb_agg(jsonb_build_object('id', id::text, 'nombre', nombre) order by nombre, id)
                from public.categorias where activa
            ), '[]'::jsonb)
        )
    );
end;
$cuerpo$;

revoke all on function recetario_private.estadisticas_admin_internal(bigint) from public, anon, authenticated, service_role;
grant execute on function recetario_private.estadisticas_admin_internal(bigint) to authenticated;

create or replace function public.estadisticas_admin(p_categoria_id bigint default null)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $cuerpo$
    select recetario_private.estadisticas_admin_internal(p_categoria_id);
$cuerpo$;

revoke all on function public.estadisticas_admin(bigint) from public, anon, authenticated, service_role;
grant execute on function public.estadisticas_admin(bigint) to authenticated;

-- PostgREST actualiza la firma visible cuando se confirma la transacción.
notify pgrst, 'reload schema';

commit;

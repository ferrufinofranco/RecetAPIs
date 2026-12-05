-- Ejecutar en una base Supabase local vacía con las migraciones 01 a 17 aplicadas.
-- Los fixtures se insertan en una transacción y se revierten al finalizar.
begin;

insert into auth.users (id, email, raw_user_meta_data) values
    ('00000000-0000-0000-0000-000000000001', 'admin@example.test', '{"nombre":"Admin"}'),
    ('00000000-0000-0000-0000-000000000002', 'privado@example.test', '{"nombre":"Cata"}'),
    ('00000000-0000-0000-0000-000000000003', 'correo@example.test', '{"nombre":"correo@example.test"}'),
    ('00000000-0000-0000-0000-000000000004', 'aliasprivado@example.test', '{}'),
    ('00000000-0000-0000-0000-000000000005', 'homonimo@example.test', '{"nombre":"Cata"}');

update public.profiles set rol = 'admin' where id = '00000000-0000-0000-0000-000000000001';

set local role anon;
do $$
begin
    perform public.estadisticas_admin();
    raise exception 'La RPC quedó expuesta a anon';
exception when insufficient_privilege then null;
end;
$$;
reset role;

set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000002', true);
do $$
begin
    perform public.estadisticas_admin();
    raise exception 'La RPC permitió el acceso a un usuario sin rol admin';
exception when insufficient_privilege then null;
end;
$$;

select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
do $$
declare datos jsonb := public.estadisticas_admin();
begin
    if (datos - 'opciones_categorias') is distinct from '{
        "recetas_publicadas":0,"versiones_pendientes":0,"autores_distintos":0,"ingredientes_activos":0,
        "categorias":[],"ingredientes":[],"autores":[],"moderacion":{}
    }'::jsonb then
        raise exception 'Resultado inesperado para una base vacía: %', datos;
    end if;
end;
$$;
reset role;

insert into public.categorias (id, nombre) values
    (170001, 'Entradas'), (9007199254740993, 'Postres'), (170003, 'Solo histórica'), (170004, 'Sin recetas');
insert into public.categorias (id, nombre, activa) values (170005, 'Categoría inactiva', false);
insert into public.ingredientes (id, nombre, activo) values
    (170001, 'Harina', true), (170002, 'Manteca', false), (170003, 'Solo histórico', true);

insert into public.recetas (id, autor_id, eliminada_en) values
    (170001, '00000000-0000-0000-0000-000000000002', null),
    (170002, '00000000-0000-0000-0000-000000000003', null),
    (170003, '00000000-0000-0000-0000-000000000004', null),
    (170004, '00000000-0000-0000-0000-000000000005', null),
    (170005, '00000000-0000-0000-0000-000000000001', now()),
    (170006, '00000000-0000-0000-0000-000000000002', null);

insert into public.receta_versiones (id, receta_id, numero, estado, titulo, porciones) values
    (170001, 170001, 1, 'anterior', 'Histórica', 2),
    (170002, 170001, 2, 'publicada', 'Vigente', 2),
    (170003, 170001, 3, 'pendiente', 'Propuesta', 2),
    (170004, 170002, 1, 'publicada', 'Vigente', 2),
    (170005, 170003, 1, 'publicada', 'Vigente', 2),
    (170006, 170004, 1, 'publicada', 'Vigente', 2),
    (170007, 170005, 1, 'publicada', 'Receta eliminada', 2),
    (170008, 170005, 2, 'descartada', 'Versión de receta eliminada', 2),
    (170009, 170006, 1, 'rechazada', 'Rechazada', 2),
    (170010, 170006, 2, 'descartada', 'Descartada', 2),
    (170011, 170006, 3, 'pendiente', 'Sin publicación', 2);

insert into public.receta_categorias (version_id, categoria_id) values
    (170002, 170001), (170002, 9007199254740993), (170004, 170001),
    (170001, 170003), (170003, 170003), (170007, 170003), (170009, 170003);
insert into public.receta_ingredientes (version_id, ingrediente_id, cantidad, unidad) values
    (170002, 170001, 500, 'g'), (170002, 170002, 3, 'unidades'), (170004, 170001, 1, 'kg'),
    (170001, 170003, 1, 'g'), (170003, 170003, 2, 'g'), (170007, 170003, 3, 'g'), (170009, 170003, 4, 'g');

set local role authenticated;
do $$
declare
    datos jsonb := public.estadisticas_admin();
    filtrados jsonb := public.estadisticas_admin(9007199254740993);
    vacios jsonb := public.estadisticas_admin(170004);
begin
    if datos->'recetas_publicadas' <> '4' or datos->'versiones_pendientes' <> '2'
       or datos->'autores_distintos' <> '4' or datos->'ingredientes_activos' <> '2' then
        raise exception 'Fallan los indicadores o el conteo de recetas únicas: %', datos;
    end if;
    if datos->'categorias' is distinct from '[{"nombre":"Entradas","cantidad":2},{"nombre":"Postres","cantidad":1}]'::jsonb
       or datos->'ingredientes' is distinct from '[{"nombre":"Harina","cantidad":2},{"nombre":"Manteca","cantidad":1}]'::jsonb then
        raise exception 'Los rankings deben contar recetas distintas y excluir versiones históricas y bajas: %', datos;
    end if;
    if datos->'moderacion' is distinct from '{"publicada":4,"pendiente":2,"rechazada":1,"anterior":1,"descartada":1}'::jsonb then
        raise exception 'Distribución incorrecta por estado de versión: %', datos;
    end if;
    if datos->'autores' is distinct from '[{"nombre":"Cata","cantidad":1},{"nombre":"Cata","cantidad":1},{"nombre":"Sin nombre público","cantidad":1},{"nombre":"Sin nombre público","cantidad":1}]'::jsonb
       or datos::text like '%example.test%' or datos::text like '%aliasprivado%' then
        raise exception 'Los autores deben conservarse separados y mostrar solo su nombre público: %', datos;
    end if;
    if not datos->'opciones_categorias' @> '[{"id":"9007199254740993","nombre":"Postres"}]'::jsonb
       or datos->'opciones_categorias' @> '[{"id":"170005"}]'::jsonb then
        raise exception 'El selector debe contener categorías activas con IDs sin pérdida de precisión: %', datos;
    end if;
    if filtrados->'recetas_publicadas' <> '1' or filtrados->'autores_distintos' <> '1'
       or filtrados->'categorias' is distinct from '[{"nombre":"Entradas","cantidad":1},{"nombre":"Postres","cantidad":1}]'::jsonb
       or filtrados->'ingredientes' is distinct from '[{"nombre":"Harina","cantidad":1},{"nombre":"Manteca","cantidad":1}]'::jsonb
       or filtrados->'autores' is distinct from '[{"nombre":"Cata","cantidad":1}]'::jsonb
       or filtrados->'moderacion' is distinct from datos->'moderacion'
       or filtrados->'versiones_pendientes' <> datos->'versiones_pendientes'
       or filtrados->'ingredientes_activos' <> datos->'ingredientes_activos' then
        raise exception 'El filtro debe afectar solo el catálogo y conservar las demás categorías de cada receta: %', filtrados;
    end if;
    if vacios->'recetas_publicadas' <> '0' or vacios->'categorias' <> '[]' or vacios->'autores' <> '[]'
       or vacios->'ingredientes' <> '[]' or vacios->'moderacion' is distinct from datos->'moderacion' then
        raise exception 'Una categoría vacía no debe alterar las métricas generales: %', vacios;
    end if;
end;
$$;
reset role;

insert into public.recetas (id, autor_id)
select id, '00000000-0000-0000-0000-000000000002' from generate_series(180001, 181005) id;
insert into public.receta_versiones (id, receta_id, numero, estado, titulo, porciones)
select id, id, 1, 'publicada', 'Receta de volumen', 2 from generate_series(180001, 181005) id;
insert into public.ingredientes (id, nombre)
select id, 'Ingrediente adicional ' || id from generate_series(190001, 190010) id;
insert into public.receta_ingredientes (version_id, ingrediente_id, cantidad, unidad)
select 170002, id, 1, 'unidades' from generate_series(190001, 190010) id;

set local role authenticated;
do $$
declare datos jsonb := public.estadisticas_admin();
begin
    if datos->'recetas_publicadas' <> '1009' or datos->'autores'->0 is distinct from '{"nombre":"Cata","cantidad":1006}'::jsonb
       or jsonb_array_length(datos->'ingredientes') <> 10 or datos->'ingredientes'->0->>'nombre' <> 'Harina' then
        raise exception 'Se truncó el catálogo o falló el top 10: %', datos;
    end if;
end;
$$;

rollback;

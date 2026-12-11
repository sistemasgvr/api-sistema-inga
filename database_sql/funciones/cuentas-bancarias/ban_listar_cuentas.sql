-- Cuentas activas de la empresa con su saldo, y los medios que no tienen cuenta vinculada.
DROP FUNCTION IF EXISTS ban_listar_cuentas(BIGINT);
CREATE OR REPLACE FUNCTION ban_listar_cuentas(p_id_empresa BIGINT)
RETURNS JSON
LANGUAGE sql
STABLE
AS $function$
    SELECT json_build_object(
        'registros', COALESCE((
            SELECT json_agg(ban_obtener_cuenta(c.id, p_id_empresa) -> 'registro' ORDER BY c.nombre, c.id)
            FROM gen_cuenta_bancaria c
            WHERE c.id_empresa = p_id_empresa AND c.estado = 1
        ), '[]'::JSON),
        'total', (SELECT COUNT(*) FROM gen_cuenta_bancaria c WHERE c.id_empresa = p_id_empresa AND c.estado = 1),
        'medios_sin_cuenta', COALESCE((
            SELECT json_agg(m.medio ORDER BY m.medio)
            FROM (VALUES (2::SMALLINT), (3::SMALLINT), (5::SMALLINT)) m(medio)
            WHERE ban_cuenta_de_medio(p_id_empresa, m.medio) IS NULL
        ), '[]'::JSON)
    );
$function$;

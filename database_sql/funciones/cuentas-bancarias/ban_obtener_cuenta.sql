-- Una cuenta de la empresa con su saldo.
DROP FUNCTION IF EXISTS ban_obtener_cuenta(BIGINT, BIGINT);
CREATE OR REPLACE FUNCTION ban_obtener_cuenta(p_id BIGINT, p_id_empresa BIGINT)
RETURNS JSON
LANGUAGE sql
STABLE
AS $function$
    SELECT json_build_object('registro', (
        SELECT row_to_json(x)
        FROM (
            SELECT
                c.id, c.id_empresa, c.nombre, c.banco, b.nombre AS banco_nombre,
                c.tipo_cuenta, t.nombre AS tipo_cuenta_nombre,
                c.numero_cuenta, c.cci, c.titular, c.saldo_inicial, c.fecha_inicio,
                c.recibe_yape, c.recibe_tarjeta, c.recibe_transferencia, c.comision_tarjeta,
                ban_calcular_saldo(c.id) AS saldo,
                c.estado
            FROM gen_cuenta_bancaria c
            LEFT JOIN gen_lista_opcion b ON b.valor_entero = c.banco
                AND b.id_lista = (SELECT id FROM gen_lista WHERE codigo = 'BANCO')
            LEFT JOIN gen_lista_opcion t ON t.valor_entero = c.tipo_cuenta
                AND t.id_lista = (SELECT id FROM gen_lista WHERE codigo = 'CUENTA_BANCARIA_TIPO')
            WHERE c.id = p_id AND c.id_empresa = p_id_empresa AND c.estado = 1
        ) x
    ));
$function$;

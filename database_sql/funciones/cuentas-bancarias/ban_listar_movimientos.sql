-- Detalle de una cuenta: movimientos vigentes desde su fecha de inicio, los más recientes
-- primero. El saldo de cada fila se calcula antes de filtrar, así los filtros no lo alteran.
DROP FUNCTION IF EXISTS ban_listar_movimientos(BIGINT, BIGINT, INT, INT, DATE, DATE, SMALLINT, SMALLINT);
CREATE OR REPLACE FUNCTION ban_listar_movimientos(
    p_id_cuenta BIGINT,
    p_id_empresa BIGINT,
    p_limite INT DEFAULT 10,
    p_offset INT DEFAULT 0,
    p_desde DATE DEFAULT NULL,
    p_hasta DATE DEFAULT NULL,
    p_tipo SMALLINT DEFAULT NULL,
    p_medio SMALLINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
STABLE
AS $function$
DECLARE
    v_cuenta gen_cuenta_bancaria%ROWTYPE;
    v_resultado JSON;
BEGIN
    SELECT * INTO v_cuenta
    FROM gen_cuenta_bancaria
    WHERE id = p_id_cuenta AND id_empresa = p_id_empresa AND estado = 1;

    IF NOT FOUND THEN
        RETURN json_build_object('error', 'La cuenta bancaria no existe o está inactiva', 'registros', '[]'::JSON, 'total', 0);
    END IF;

    WITH libro AS (
        SELECT m.*,
               v_cuenta.saldo_inicial + SUM(CASE m.tipo_movimiento WHEN 1 THEN m.monto ELSE -m.monto END)
                   OVER (ORDER BY m.fecha_movimiento, m.id) AS saldo
        FROM gen_cuenta_bancaria_movimiento m
        WHERE m.id_cuenta_bancaria = p_id_cuenta
          AND m.estado = 1
          AND m.fecha_movimiento >= v_cuenta.fecha_inicio
    ),
    filtrado AS (
        SELECT * FROM libro
        WHERE (p_desde IS NULL OR fecha_movimiento >= p_desde)
          AND (p_hasta IS NULL OR fecha_movimiento <= p_hasta)
          AND (p_tipo IS NULL OR tipo_movimiento = p_tipo)
          AND (p_medio IS NULL OR medio_pago = p_medio)
    )
    SELECT json_build_object(
        'registros', COALESCE((
            SELECT json_agg(row_to_json(x) ORDER BY x.fecha_movimiento DESC, x.id DESC)
            FROM (
                SELECT f.id, f.fecha_movimiento, f.tipo_movimiento, f.origen, f.id_origen, f.motivo,
                       f.medio_pago, o.nombre AS medio_pago_nombre, f.monto, f.num_operacion,
                       NULLIF(TRIM(CONCAT_WS(' ', u.nombres, u.apellidos)), '') AS nombre_registra,
                       f.saldo, f.origen = 'MANUAL' AS anulable
                FROM filtrado f
                LEFT JOIN gen_lista_opcion o ON o.valor_entero = f.medio_pago
                    AND o.id_lista = (SELECT id FROM gen_lista WHERE codigo = 'MEDIO_PAGO')
                LEFT JOIN auth_usuario_datos u ON u.id = f.id_usuario_creacion
                ORDER BY f.fecha_movimiento DESC, f.id DESC
                LIMIT p_limite OFFSET p_offset
            ) x
        ), '[]'::JSON),
        'total', (SELECT COUNT(*) FROM filtrado),
        'resumen', (
            SELECT json_build_object(
                'yape', COALESCE(SUM(monto) FILTER (WHERE tipo_movimiento = 1 AND origen <> 'MANUAL' AND medio_pago = 2), 0),
                'tarjeta', COALESCE(SUM(monto) FILTER (WHERE tipo_movimiento = 1 AND origen <> 'MANUAL' AND medio_pago = 3), 0),
                'transferencia', COALESCE(SUM(monto) FILTER (WHERE tipo_movimiento = 1 AND origen <> 'MANUAL' AND medio_pago = 5), 0),
                'abonos_manuales', COALESCE(SUM(monto) FILTER (WHERE tipo_movimiento = 1 AND origen = 'MANUAL'), 0),
                'comisiones', COALESCE(SUM(monto) FILTER (WHERE origen = 'VENTA_COMISION'), 0),
                'salidas', COALESCE(SUM(monto) FILTER (WHERE tipo_movimiento = 2 AND origen NOT IN ('MANUAL', 'VENTA_COMISION')), 0),
                'retiros_manuales', COALESCE(SUM(monto) FILTER (WHERE tipo_movimiento = 2 AND origen = 'MANUAL'), 0)
            )
            FROM filtrado
        )
    )
    INTO v_resultado;

    RETURN v_resultado;
END;
$function$;

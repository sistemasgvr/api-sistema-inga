-- Dinero que entró o salió en un turno desde OTROS módulos.
-- Por ejemplo, un pago de planilla o un abono de cliente que no es una venta.
DROP FUNCTION IF EXISTS caj_movimientos_externos(p_id_turno BIGINT);
CREATE OR REPLACE FUNCTION caj_movimientos_externos(p_id_turno BIGINT)
RETURNS TABLE (
    origen VARCHAR,
    origen_nombre VARCHAR,
    id BIGINT,
    tipo_movimiento SMALLINT,
    medio_pago SMALLINT,
    monto NUMERIC,
    motivo VARCHAR,
    nombre_registra VARCHAR,
    fecha_creacion TIMESTAMPTZ
)
LANGUAGE sql
STABLE
AS $function$
    -- Abonos de clientes (cuentas por cobrar): entra dinero.
    SELECT 'CXC'::VARCHAR, 'Cuentas por cobrar'::VARCHAR, m.id, 1::SMALLINT, m.medio_pago, m.monto,
           ('Cobro a ' || COALESCE(
               NULLIF(TRIM(COALESCE(p.nombres, '') || ' ' || COALESCE(p.apellido_paterno, '')), ''),
               p.razon_social))::VARCHAR,
           TRIM(COALESCE(u.nombres, '') || ' ' || COALESCE(u.apellidos, ''))::VARCHAR,
           m.fecha_creacion
    FROM cxc_movimiento m
    JOIN cli_persona p ON p.id = m.id_persona
    LEFT JOIN auth_usuario_datos u ON u.id = m.id_usuario_creacion
    WHERE m.id_turno = p_id_turno AND m.tipo_movimiento = 2 AND m.estado = 1

    UNION ALL
    -- Abonos a proveedores (cuentas por pagar): sale dinero.
    SELECT 'CXP', 'Pago a proveedor', m.id, 2::SMALLINT, m.medio_pago, m.monto,
           ('Pago a ' || COALESCE(
               NULLIF(TRIM(COALESCE(p.nombres, '') || ' ' || COALESCE(p.apellido_paterno, '')), ''),
               p.razon_social))::VARCHAR,
           TRIM(COALESCE(u.nombres, '') || ' ' || COALESCE(u.apellidos, ''))::VARCHAR,
           m.fecha_creacion
    FROM cxp_movimiento m
    JOIN cli_persona p ON p.id = m.id_persona
    LEFT JOIN auth_usuario_datos u ON u.id = m.id_usuario_creacion
    WHERE m.id_turno = p_id_turno AND m.tipo_movimiento = 2 AND m.estado = 1

    UNION ALL
    -- Gastos administrativos (alquiler, luz, etc.).
    SELECT 'GASTO_ADM', 'Gasto administrativo', g.id, 2::SMALLINT, g.medio_pago, g.monto,
           g.concepto::VARCHAR,
           TRIM(COALESCE(u.nombres, '') || ' ' || COALESCE(u.apellidos, ''))::VARCHAR,
           g.fecha_creacion
    FROM gad_gasto g
    LEFT JOIN auth_usuario_datos u ON u.id = g.id_usuario_creacion
    WHERE g.id_turno = p_id_turno AND g.estado = 1

    UNION ALL
    -- Pagos de planilla.
    SELECT 'PLANILLA', 'Planilla', pp.id, 2::SMALLINT, pp.medio_pago, pp.monto,
           ('Pago a ' || TRIM(COALESCE(t.nombres, '') || ' ' || COALESCE(t.apellidos, '')))::VARCHAR,
           TRIM(COALESCE(u.nombres, '') || ' ' || COALESCE(u.apellidos, ''))::VARCHAR,
           pp.fecha_creacion
    FROM pla_pago pp
    JOIN pla_trabajador t ON t.id = pp.id_trabajador
    LEFT JOIN auth_usuario_datos u ON u.id = pp.id_usuario_creacion
    WHERE pp.id_turno = p_id_turno AND pp.estado = 1

    UNION ALL
    -- Compras del día pagadas al contado (forma_pago 1 efectivo, 2 Yape, 5 transferencia: mismos
    -- códigos que MEDIO_PAGO). Un egreso por compra (comprobante), con el turno,
    -- la forma de pago y el total de la cabecera.
    SELECT 'COMPRA_DIA', 'Compra del día', d.id, 2::SMALLINT, d.forma_pago, d.total_general,
           ('Compra '
            || CASE WHEN d.serie IS NOT NULL AND d.numero IS NOT NULL
                    THEN d.serie || '-' || d.numero ELSE 'sin comprobante' END
            || COALESCE(' · ' || COALESCE(
                   NULLIF(TRIM(p.razon_social), ''),
                   NULLIF(TRIM(CONCAT_WS(' ', p.nombres, p.apellido_paterno, p.apellido_materno)), '')
               ), ''))::VARCHAR,
           TRIM(COALESCE(u.nombres, '') || ' ' || COALESCE(u.apellidos, ''))::VARCHAR,
           d.fecha_creacion
    FROM gdo_gasto_dia d
    LEFT JOIN cli_persona p ON p.id = d.id_proveedor
    LEFT JOIN auth_usuario_datos u ON u.id = d.id_usuario_creacion
    WHERE d.id_turno = p_id_turno AND d.estado = 1
      AND d.forma_pago IN (1, 2, 5);
$function$;

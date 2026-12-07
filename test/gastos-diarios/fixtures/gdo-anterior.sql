-- Estado "en producción" antes de compras por comprobante (commit 58e76fa).
-- Copia literal de las funciones viejas de gastos diarios y sus dependencias,
-- para que la prueba de migración parta de datos creados como hoy en producción.

-- ===== caja/turnos/caj_turno_de_sucursal.sql =====
-- Un turno es de la sucursal de su caja. Sin sucursal (p_id_sucursal NULL)
-- no se restringe.
DROP FUNCTION IF EXISTS caj_turno_de_sucursal(p_id_turno BIGINT, p_id_sucursal BIGINT);
CREATE OR REPLACE FUNCTION caj_turno_de_sucursal(
    p_id_turno BIGINT,
    p_id_sucursal BIGINT
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
AS $function$
    SELECT p_id_sucursal IS NULL OR EXISTS (
        SELECT 1
        FROM caj_turno t
        JOIN caj_caja c ON c.id = t.id_caja
        WHERE t.id = p_id_turno
          AND c.id_sucursal = p_id_sucursal
    );
$function$;


-- ===== caja/turnos/caj_movimientos_externos.sql =====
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
    -- Compras del día pagadas al contado (forma_pago 1 efectivo, 2 Yape: mismos
    -- códigos que MEDIO_PAGO). Cada línea guarda su turno: la cabecera del día
    -- puede pasar a otro turno si el suyo se cerró.
    SELECT 'COMPRA_DIA', 'Compra del día', det.id, 2::SMALLINT, det.forma_pago, det.subtotal,
           ('Compra: ' || COALESCE(i.nombre, pr.nombre))::VARCHAR,
           TRIM(COALESCE(u.nombres, '') || ' ' || COALESCE(u.apellidos, ''))::VARCHAR,
           det.fecha_creacion
    FROM gdo_gasto_detalle det
    JOIN gdo_gasto_dia d ON d.id = det.id_gasto_dia
    LEFT JOIN gdo_insumo i ON i.id = det.id_insumo
    LEFT JOIN pro_producto pr ON pr.id = det.id_producto
    LEFT JOIN auth_usuario_datos u ON u.id = det.id_usuario_creacion
    WHERE det.id_turno = p_id_turno AND d.estado = 1 AND det.estado = 1
      AND det.forma_pago IN (1, 2);
$function$;


-- ===== caja/turnos/caj_calcular_totales_turno.sql =====
-- Calcula cuánto dinero debería haber en el cajón de un turno.

-- LO IMPORTANTE: al cajón solo entra EFECTIVO.
--
--   esperado = monto_apertura
--            + ventas cobradas en efectivo (medio_pago = 1)
--            + cobranzas de CxC en efectivo (abonos del consorcio, medio_pago = 1)
--            + ingresos de caja  (tipo_movimiento = 1)
--            - egresos de caja   (tipo_movimiento = 2)
--            - pagos en efectivo de otros módulos (proveedores, gastos
--              administrativos, planilla, compras del día)

DROP FUNCTION IF EXISTS caj_calcular_totales_turno(p_id_turno BIGINT);
CREATE OR REPLACE FUNCTION caj_calcular_totales_turno(p_id_turno BIGINT)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_apertura NUMERIC(12,2);
    v_efectivo NUMERIC(12,2);
    v_yape NUMERIC(12,2);
    v_tarjeta NUMERIC(12,2);
    v_credito NUMERIC(12,2);
    v_ingresos NUMERIC(12,2);
    v_egresos NUMERIC(12,2);
    v_cob_efectivo NUMERIC(12,2);
    v_cob_yape NUMERIC(12,2);
    v_cob_tarjeta NUMERIC(12,2);
    v_pag_efectivo NUMERIC(12,2);
    v_pag_yape NUMERIC(12,2);
    v_pag_tarjeta NUMERIC(12,2);
BEGIN
    SELECT COALESCE(monto_apertura, 0) INTO v_apertura
    FROM caj_turno WHERE id = p_id_turno;

    IF v_apertura IS NULL THEN
        v_apertura := 0;
    END IF;

    -- Ventas del turno separadas por medio de pago.
    -- Catálogo MEDIO_PAGO: 1 efectivo, 2 yape, 3 tarjeta, 4 crédito.
    SELECT
        COALESCE(SUM(monto) FILTER (WHERE medio_pago = 1), 0),
        COALESCE(SUM(monto) FILTER (WHERE medio_pago = 2), 0),
        COALESCE(SUM(monto) FILTER (WHERE medio_pago = 3), 0),
        COALESCE(SUM(monto) FILTER (WHERE medio_pago = 4), 0)
    INTO v_efectivo, v_yape, v_tarjeta, v_credito
    FROM ven_pago
    WHERE id_turno = p_id_turno AND estado = 1;

    -- Movimientos manuales de caja (CAJA_MOV_TIPO: 1 ingreso, 2 egreso).
    SELECT
        COALESCE(SUM(monto) FILTER (WHERE tipo_movimiento = 1), 0),
        COALESCE(SUM(monto) FILTER (WHERE tipo_movimiento = 2), 0)
    INTO v_ingresos, v_egresos
    FROM caj_movimiento
    WHERE id_turno = p_id_turno AND estado = 1;

    -- Cobranzas (ingresos) y pagos (egresos) de otros módulos en este turno.
    SELECT
        COALESCE(SUM(x.monto) FILTER (WHERE x.tipo_movimiento = 1 AND x.medio_pago = 1), 0),
        COALESCE(SUM(x.monto) FILTER (WHERE x.tipo_movimiento = 1 AND x.medio_pago = 2), 0),
        COALESCE(SUM(x.monto) FILTER (WHERE x.tipo_movimiento = 1 AND x.medio_pago = 3), 0),
        COALESCE(SUM(x.monto) FILTER (WHERE x.tipo_movimiento = 2 AND x.medio_pago = 1), 0),
        COALESCE(SUM(x.monto) FILTER (WHERE x.tipo_movimiento = 2 AND x.medio_pago = 2), 0),
        COALESCE(SUM(x.monto) FILTER (WHERE x.tipo_movimiento = 2 AND x.medio_pago = 3), 0)
    INTO v_cob_efectivo, v_cob_yape, v_cob_tarjeta,
         v_pag_efectivo, v_pag_yape, v_pag_tarjeta
    FROM caj_movimientos_externos(p_id_turno) x;

    RETURN json_build_object(
        'monto_apertura', v_apertura,
        'ventas_efectivo', v_efectivo,
        'ventas_yape', v_yape,
        'ventas_tarjeta', v_tarjeta,
        'ventas_credito', v_credito,
        'total_ventas', v_efectivo + v_yape + v_tarjeta + v_credito,
        'ingresos_caja', v_ingresos,
        'egresos_caja', v_egresos,
        'cobranzas_efectivo', v_cob_efectivo,
        'cobranzas_yape', v_cob_yape,
        'cobranzas_tarjeta', v_cob_tarjeta,
        'total_cobranzas', v_cob_efectivo + v_cob_yape + v_cob_tarjeta,
        'pagos_efectivo', v_pag_efectivo,
        'pagos_yape', v_pag_yape,
        'pagos_tarjeta', v_pag_tarjeta,
        'total_pagos', v_pag_efectivo + v_pag_yape + v_pag_tarjeta,
        -- Este es el número contra el que se compara el conteo físico.
        'efectivo_esperado', v_apertura + v_efectivo + v_cob_efectivo + v_ingresos
                             - v_egresos - v_pag_efectivo
    );
END;
$function$;


-- ===== caja/turnos/caj_obtener_turno.sql =====
-- Traigo un turno con sus totales ya calculados.
DROP FUNCTION IF EXISTS caj_obtener_turno(p_id BIGINT);
DROP FUNCTION IF EXISTS caj_obtener_turno(p_id BIGINT, p_id_sucursal BIGINT);
CREATE OR REPLACE FUNCTION caj_obtener_turno(p_id BIGINT, p_id_sucursal BIGINT DEFAULT NULL)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_registro JSONB;
    v_totales JSONB;
BEGIN
    SET TIME ZONE 'America/Lima';

    IF NOT caj_turno_de_sucursal(p_id, p_id_sucursal) THEN
        RETURN json_build_object('registro', NULL);
    END IF;

    SELECT to_jsonb(t) INTO v_registro
    FROM (
        SELECT
            tu.id,
            tu.id_caja,
            c.nombre AS nombre_caja,
            c.id_sucursal,
            s.nombre AS nombre_sucursal,
            tu.id_cajero,
            TRIM(COALESCE(u.nombres, '') || ' ' || COALESCE(u.apellidos, '')) AS nombre_cajero,
            tu.monto_apertura,
            tu.fecha_apertura,
            tu.monto_cierre_sistema,
            tu.monto_cierre_declarado,
            tu.monto_diferencia,
            tu.fecha_cierre,
            tu.estado_turno,
            lo.nombre AS estado_turno_nombre,
            tu.observacion,
            tu.estado
        FROM caj_turno tu
        INNER JOIN caj_caja c ON tu.id_caja = c.id
        INNER JOIN gen_sucursal s ON c.id_sucursal = s.id
        INNER JOIN auth_usuario_datos u ON tu.id_cajero = u.id
        LEFT JOIN gen_lista_opcion lo ON lo.valor_entero = tu.estado_turno
            AND lo.id_lista = (SELECT id FROM gen_lista WHERE codigo = 'TURNO_ESTADO')
        WHERE tu.id = p_id
    ) t;

    IF v_registro IS NULL THEN
        RETURN json_build_object('registro', NULL);
    END IF;

    v_totales := caj_calcular_totales_turno(p_id)::JSONB;

    -- Uso jsonb para poder concatenar los dos objetos con ||.
    -- Quito 'monto_apertura' de los totales porque ya viene en el registro y
    -- no quiero el mismo dato dos veces con el riesgo de que se contradigan.
    RETURN json_build_object(
        'registro', v_registro || (v_totales - 'monto_apertura')
    );
END;
$function$;


-- ===== caja/turnos/caj_cerrar_turno.sql =====
-- Cierro un turno de caja.
--
-- Acá se congela el resultado del turno. Guardo tres números:
--   monto_cierre_sistema    → lo que el sistema dice que debería haber
--   monto_cierre_declarado  → lo que el cajero contó de verdad
--   monto_diferencia        → sistema − declarado

DROP FUNCTION IF EXISTS caj_cerrar_turno(
    p_id BIGINT,
    p_monto_cierre_declarado NUMERIC,
    p_observacion VARCHAR,
    p_id_usuario_auditoria BIGINT
);
DROP FUNCTION IF EXISTS caj_cerrar_turno(
    p_id BIGINT,
    p_monto_cierre_declarado NUMERIC,
    p_observacion VARCHAR,
    p_id_usuario_auditoria BIGINT,
    p_id_sucursal BIGINT
);
CREATE OR REPLACE FUNCTION caj_cerrar_turno(
    p_id BIGINT,
    p_monto_cierre_declarado NUMERIC,
    p_observacion VARCHAR DEFAULT NULL,
    p_id_usuario_auditoria BIGINT DEFAULT NULL,
    p_id_sucursal BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_estado_turno SMALLINT;
    v_totales JSONB;
    v_esperado NUMERIC(12,2);
BEGIN
    SET TIME ZONE 'America/Lima';

    SELECT estado_turno INTO v_estado_turno
    FROM caj_turno WHERE id = p_id AND estado = 1
      AND caj_turno_de_sucursal(id, p_id_sucursal);

    IF NOT FOUND THEN
        RETURN json_build_object('error', 'El turno no existe o fue anulado', 'registro', NULL);
    END IF;

    IF v_estado_turno = 2 THEN
        RETURN json_build_object('error', 'Este turno ya fue cerrado', 'registro', NULL);
    END IF;

    IF p_monto_cierre_declarado IS NULL THEN
        RETURN json_build_object(
            'error', 'Debes indicar cuánto efectivo contaste al cerrar',
            'registro', NULL
        );
    END IF;

    IF p_monto_cierre_declarado < 0 THEN
        RETURN json_build_object('error', 'El monto declarado no puede ser negativo', 'registro', NULL);
    END IF;

    v_totales := caj_calcular_totales_turno(p_id)::JSONB;
    v_esperado := (v_totales->>'efectivo_esperado')::NUMERIC;

    UPDATE caj_turno
    SET
        monto_cierre_sistema = v_esperado,
        monto_cierre_declarado = p_monto_cierre_declarado,
        monto_diferencia = v_esperado - p_monto_cierre_declarado,
        fecha_cierre = NOW(),
        estado_turno = 2, -- TURNO_ESTADO: 2 = CERRADO
        -- Concateno la observación de cierre con la de apertura en vez de
        -- pisarla: las dos son parte de la historia del turno.
        observacion = TRIM(BOTH ' ' FROM
            COALESCE(observacion || ' | ', '') || COALESCE(NULLIF(TRIM(p_observacion), ''), '')
        ),
        id_usuario_modificacion = p_id_usuario_auditoria
    WHERE id = p_id;

    RETURN caj_obtener_turno(p_id);
END;
$function$;


-- ===== cuentas-por-pagar/cxp_calcular_saldo_proveedor.sql =====
-- Devuelve el saldo actual que le debemos a un proveedor (positivo = le debemos).
-- Tipo 1 cargo suma, tipo 2 abono resta, tipo 3 ajuste ya trae su signo.
DROP FUNCTION IF EXISTS cxp_calcular_saldo_proveedor(p_id_persona BIGINT);
CREATE OR REPLACE FUNCTION cxp_calcular_saldo_proveedor(p_id_persona BIGINT)
RETURNS NUMERIC
LANGUAGE plpgsql
AS $function$
DECLARE
    v_saldo NUMERIC(12,2);
BEGIN
    SELECT COALESCE(SUM(
        CASE
            WHEN m.tipo_movimiento = 1 THEN m.monto
            WHEN m.tipo_movimiento = 2 THEN -m.monto
            ELSE m.monto
        END
    ), 0)
    INTO v_saldo
    FROM cxp_movimiento m
    WHERE m.id_persona = p_id_persona AND m.estado = 1;

    RETURN v_saldo;
END;
$function$;


-- ===== cuentas-por-pagar/cxp_obtener_movimiento.sql =====
-- Traigo un movimiento de CxP por ID.
-- Registrar cargo, abono y anular terminan llamando acá para devolver siempre el mismo shape.
DROP FUNCTION IF EXISTS cxp_obtener_movimiento(p_id BIGINT);
DROP FUNCTION IF EXISTS cxp_obtener_movimiento(p_id BIGINT, p_id_empresa BIGINT);
CREATE OR REPLACE FUNCTION cxp_obtener_movimiento(p_id BIGINT, p_id_empresa BIGINT DEFAULT NULL)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_registro JSON;
BEGIN
    SET TIME ZONE 'America/Lima';

    SELECT row_to_json(x) INTO v_registro
    FROM (
        SELECT
            m.id,
            m.id_persona,
            COALESCE(
                NULLIF(TRIM(COALESCE(p.nombres, '') || ' ' || COALESCE(p.apellido_paterno, '')), ''),
                p.razon_social
            ) AS nombre_proveedor,
            p.num_documento,
            m.tipo_movimiento,
            CASE m.tipo_movimiento
                WHEN 1 THEN 'Cargo'
                WHEN 2 THEN 'Abono'
                ELSE 'Ajuste'
            END AS tipo_movimiento_nombre,
            m.monto,
            m.saldo_resultante,
            m.medio_pago,
            lo.nombre AS medio_pago_nombre,
            m.fecha_movimiento,
            m.anio,
            m.mes,
            m.semana,
            m.num_comprobante,
            m.id_gasto_diario,
            m.id_turno,
            c.nombre AS nombre_caja,
            m.observacion,
            m.estado,
            m.fecha_creacion,
            TRIM(COALESCE(uc.nombres, '') || ' ' || COALESCE(uc.apellidos, '')) AS nombre_usuario_creacion
        FROM cxp_movimiento m
        INNER JOIN cli_persona p ON m.id_persona = p.id
        LEFT JOIN caj_turno tu ON m.id_turno = tu.id
        LEFT JOIN caj_caja c ON tu.id_caja = c.id
        LEFT JOIN auth_usuario_datos uc ON m.id_usuario_creacion = uc.id
        LEFT JOIN gen_lista_opcion lo ON lo.valor_entero = m.medio_pago
            AND lo.id_lista = (SELECT id FROM gen_lista WHERE codigo = 'MEDIO_PAGO')
        WHERE m.id = p_id
          AND (p_id_empresa IS NULL OR m.id_empresa = p_id_empresa)
    ) x;

    RETURN json_build_object('registro', v_registro);
END;
$function$;


-- ===== cuentas-por-pagar/cxp_registrar_cargo.sql =====
-- Registro un cargo: una compra a crédito que aumenta lo que le debemos a un proveedor.
-- También la llama gastos diarios cuando una línea se marca a crédito.
DROP FUNCTION IF EXISTS cxp_registrar_cargo(
    p_id_persona BIGINT,
    p_monto NUMERIC,
    p_fecha_movimiento DATE,
    p_num_comprobante VARCHAR,
    p_id_gasto_diario BIGINT,
    p_observacion VARCHAR,
    p_id_usuario_auditoria BIGINT
);
DROP FUNCTION IF EXISTS cxp_registrar_cargo(
    p_id_persona BIGINT,
    p_monto NUMERIC,
    p_fecha_movimiento DATE,
    p_num_comprobante VARCHAR,
    p_id_gasto_diario BIGINT,
    p_observacion VARCHAR,
    p_id_usuario_auditoria BIGINT,
    p_id_empresa BIGINT
);
CREATE OR REPLACE FUNCTION cxp_registrar_cargo(
    p_id_persona BIGINT,
    p_monto NUMERIC,
    p_fecha_movimiento DATE DEFAULT NULL,
    p_num_comprobante VARCHAR DEFAULT NULL,
    p_id_gasto_diario BIGINT DEFAULT NULL,
    p_observacion VARCHAR DEFAULT NULL,
    p_id_usuario_auditoria BIGINT DEFAULT NULL,
    p_id_empresa BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_id BIGINT;
    v_fecha DATE;
    v_saldo NUMERIC(12,2);
    v_es_proveedor BOOLEAN;
BEGIN
    SET TIME ZONE 'America/Lima';

    v_fecha := COALESCE(p_fecha_movimiento, CURRENT_DATE);

    SELECT es_proveedor INTO v_es_proveedor
    FROM cli_persona WHERE id = p_id_persona AND estado = 1
      AND (p_id_empresa IS NULL OR id_empresa = p_id_empresa);

    IF NOT FOUND THEN
        RETURN json_build_object('error', 'La persona indicada no existe o está inactiva', 'registro', NULL);
    END IF;

    IF v_es_proveedor = FALSE THEN
        RETURN json_build_object(
            'error', 'Solo se puede registrar deuda a una persona marcada como proveedor',
            'registro', NULL
        );
    END IF;

    IF p_monto IS NULL OR p_monto <= 0 THEN
        RETURN json_build_object('error', 'El monto del cargo debe ser mayor a cero', 'registro', NULL);
    END IF;

    IF v_fecha > CURRENT_DATE THEN
        RETURN json_build_object('error', 'No se puede registrar un cargo con fecha futura', 'registro', NULL);
    END IF;

    v_saldo := cxp_calcular_saldo_proveedor(p_id_persona) + p_monto;

    INSERT INTO cxp_movimiento (
        id_persona, id_gasto_diario, tipo_movimiento, monto, saldo_resultante,
        fecha_movimiento, anio, mes, semana,
        num_comprobante, observacion,
        id_usuario_creacion, id_usuario_modificacion
    )
    VALUES (
        p_id_persona, p_id_gasto_diario, 1, p_monto, v_saldo,
        v_fecha,
        EXTRACT(YEAR FROM v_fecha)::SMALLINT,
        EXTRACT(MONTH FROM v_fecha)::SMALLINT,
        -- ISO: la semana 1 es la que contiene el primer jueves del año.
        EXTRACT(WEEK FROM v_fecha)::SMALLINT,
        NULLIF(TRIM(p_num_comprobante), ''),
        NULLIF(TRIM(p_observacion), ''),
        p_id_usuario_auditoria, p_id_usuario_auditoria
    )
    RETURNING id INTO v_id;

    RETURN cxp_obtener_movimiento(v_id);
END;
$function$;


-- ===== cuentas-por-pagar/cxp_anular_movimiento.sql =====
-- Anulo un movimiento de CxP (baja lógica). Solo el último vigente del proveedor: anular uno del medio
-- dejaría mintiendo los saldo_resultante posteriores. Tampoco un abono en efectivo de un turno ya cerrado.
DROP FUNCTION IF EXISTS cxp_anular_movimiento(
    p_id BIGINT,
    p_motivo VARCHAR,
    p_id_usuario_auditoria BIGINT
);
DROP FUNCTION IF EXISTS cxp_anular_movimiento(
    p_id BIGINT,
    p_motivo VARCHAR,
    p_id_usuario_auditoria BIGINT,
    p_id_empresa BIGINT
);
CREATE OR REPLACE FUNCTION cxp_anular_movimiento(
    p_id BIGINT,
    p_motivo VARCHAR DEFAULT NULL,
    p_id_usuario_auditoria BIGINT DEFAULT NULL,
    p_id_empresa BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_mov RECORD;
    v_ultimo_id BIGINT;
    v_estado_turno SMALLINT;
BEGIN
    SET TIME ZONE 'America/Lima';

    SELECT m.id, m.id_persona, m.medio_pago, m.id_turno, m.tipo_movimiento
    INTO v_mov
    FROM cxp_movimiento m
    WHERE m.id = p_id AND m.estado = 1
      AND (p_id_empresa IS NULL OR m.id_empresa = p_id_empresa);

    IF NOT FOUND THEN
        RETURN json_build_object('eliminado', FALSE, 'id', p_id);
    END IF;

    SELECT m.id INTO v_ultimo_id
    FROM cxp_movimiento m
    WHERE m.id_persona = v_mov.id_persona AND m.estado = 1
    ORDER BY m.fecha_movimiento DESC, m.id DESC
    LIMIT 1;

    IF v_ultimo_id <> p_id THEN
        RETURN json_build_object(
            'eliminado', FALSE,
            'id', p_id,
            'error', 'Solo se puede anular el último movimiento del proveedor. ' ||
                     'Anular uno anterior dejaría los saldos del historial inconsistentes. ' ||
                     'Para corregirlo, registra un ajuste.'
        );
    END IF;

    IF v_mov.tipo_movimiento = 2 AND v_mov.medio_pago = 1 AND v_mov.id_turno IS NOT NULL THEN
        SELECT estado_turno INTO v_estado_turno
        FROM caj_turno WHERE id = v_mov.id_turno;

        IF v_estado_turno = 2 THEN
            RETURN json_build_object(
                'eliminado', FALSE,
                'id', p_id,
                'error', 'No se puede anular: el abono fue en efectivo y su turno de caja ya está cerrado y arqueado.'
            );
        END IF;
    END IF;

    UPDATE cxp_movimiento
    SET estado = 0,
        observacion = TRIM(BOTH ' ' FROM
            COALESCE(observacion || ' | ', '') ||
            'ANULADO: ' || COALESCE(NULLIF(TRIM(p_motivo), ''), 'sin motivo indicado')
        ),
        id_usuario_modificacion = p_id_usuario_auditoria
    WHERE id = p_id AND estado = 1;

    RETURN json_build_object('eliminado', TRUE, 'id', p_id);
END;
$function$;


-- ===== gastos-diarios/gastos/gdo_obtener_dia.sql =====
DROP FUNCTION IF EXISTS gdo_obtener_dia(p_id BIGINT, p_id_empresa BIGINT);
DROP FUNCTION IF EXISTS gdo_obtener_dia(p_id BIGINT, p_id_empresa BIGINT, p_id_sucursal BIGINT);
CREATE OR REPLACE FUNCTION gdo_obtener_dia(p_id BIGINT, p_id_empresa BIGINT DEFAULT NULL, p_id_sucursal BIGINT DEFAULT NULL)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_dia JSON;
    v_detalle JSON;
BEGIN
    SET TIME ZONE 'America/Lima';

    SELECT row_to_json(x) INTO v_dia
    FROM (
        SELECT
            d.id,
            d.id_sucursal,
            s.nombre AS nombre_sucursal,
            d.id_turno,
            c.nombre AS nombre_caja,
            t.estado_turno,
            d.fecha_gasto,
            d.anio,
            d.mes,
            d.total_efectivo,
            d.total_yape,
            d.total_credito,
            d.total_general,
            d.observacion,
            d.estado,
            d.fecha_creacion,
            TRIM(COALESCE(uc.nombres, '') || ' ' || COALESCE(uc.apellidos, '')) AS nombre_usuario_creacion
        FROM gdo_gasto_dia d
        LEFT JOIN gen_sucursal s ON d.id_sucursal = s.id AND (p_id_empresa IS NULL OR s.id_empresa = p_id_empresa)
        LEFT JOIN caj_turno t ON d.id_turno = t.id
        LEFT JOIN caj_caja c ON t.id_caja = c.id
        LEFT JOIN auth_usuario_datos uc ON d.id_usuario_creacion = uc.id
        WHERE d.id = p_id
          AND (p_id_sucursal IS NULL OR d.id_sucursal = p_id_sucursal)
          AND (p_id_empresa IS NULL OR EXISTS (SELECT 1 FROM gen_sucursal se WHERE se.id = d.id_sucursal AND se.id_empresa = p_id_empresa))
    ) x;

    IF v_dia IS NULL THEN
        RETURN json_build_object('registro', NULL);
    END IF;

    SELECT COALESCE(json_agg(row_to_json(y) ORDER BY y.id), '[]'::JSON)
    INTO v_detalle
    FROM (
        SELECT
            det.id,
            det.id_insumo,
            COALESCE(i.nombre, pr.nombre) AS nombre_insumo,
            i.id_categoria,
            COALESCE(cat.nombre, 'Inventario') AS nombre_categoria,
            det.id_producto,
            det.id_almacen,
            alm.nombre AS nombre_almacen,
            det.id_alm_movimiento,
            (det.id_producto IS NOT NULL) AS es_inventario,
            det.id_unidad_medida,
            um.simbolo AS simbolo,
            um.simbolo AS simbolo,
            det.cantidad,
            det.precio_unitario,
            det.subtotal,
            det.forma_pago,
            CASE det.forma_pago
                WHEN 1 THEN 'Efectivo'
                WHEN 2 THEN 'Yape'
                ELSE 'Crédito'
            END AS forma_pago_nombre,
            det.id_proveedor,
            COALESCE(
                NULLIF(TRIM(COALESCE(p.nombres, '') || ' ' || COALESCE(p.apellido_paterno, '')), ''),
                p.razon_social
            ) AS nombre_proveedor,
            det.id_cxp_movimiento,
            det.observacion,
            det.estado,
            det.fecha_creacion
        FROM gdo_gasto_detalle det
        LEFT JOIN gdo_insumo i ON det.id_insumo = i.id AND (p_id_empresa IS NULL OR i.id_empresa = p_id_empresa)
        LEFT JOIN gdo_categoria cat ON i.id_categoria = cat.id AND (p_id_empresa IS NULL OR cat.id_empresa = p_id_empresa)
        LEFT JOIN pro_producto pr ON det.id_producto = pr.id AND (p_id_empresa IS NULL OR pr.id_empresa = p_id_empresa)
        LEFT JOIN gen_almacen alm ON det.id_almacen = alm.id
        LEFT JOIN pro_unidad_medida um ON det.id_unidad_medida = um.id
        LEFT JOIN cli_persona p ON det.id_proveedor = p.id AND (p_id_empresa IS NULL OR p.id_empresa = p_id_empresa)
        WHERE det.id_gasto_dia = p_id AND det.estado = 1
    ) y;

    RETURN json_build_object(
        'registro', json_build_object('dia', v_dia, 'detalle', v_detalle)
    );
END;
$function$;


-- ===== gastos-diarios/gastos/gdo_recalcular_totales_dia.sql =====
-- Recalcula los totales denormalizados de un día a partir de sus líneas vigentes.
-- forma_pago: 1 efectivo, 2 Yape, 3 crédito.
DROP FUNCTION IF EXISTS gdo_recalcular_totales_dia(p_id_gasto_dia BIGINT);
CREATE OR REPLACE FUNCTION gdo_recalcular_totales_dia(p_id_gasto_dia BIGINT)
RETURNS VOID
LANGUAGE plpgsql
AS $function$
BEGIN
    UPDATE gdo_gasto_dia d
    SET
        total_efectivo = COALESCE(t.efectivo, 0),
        total_yape = COALESCE(t.yape, 0),
        total_credito = COALESCE(t.credito, 0),
        total_general = COALESCE(t.efectivo, 0) + COALESCE(t.yape, 0) + COALESCE(t.credito, 0)
    FROM (
        SELECT
            SUM(det.subtotal) FILTER (WHERE det.forma_pago = 1) AS efectivo,
            SUM(det.subtotal) FILTER (WHERE det.forma_pago = 2) AS yape,
            SUM(det.subtotal) FILTER (WHERE det.forma_pago = 3) AS credito
        FROM gdo_gasto_detalle det
        WHERE det.id_gasto_dia = p_id_gasto_dia AND det.estado = 1
    ) t
    WHERE d.id = p_id_gasto_dia;
END;
$function$;


-- ===== gastos-diarios/gastos/gdo_abrir_dia.sql =====
-- Abre o recupera (idempotente) el registro de gasto de un día. Uno por fecha y sucursal.
DROP FUNCTION IF EXISTS gdo_abrir_dia(
    p_fecha_gasto DATE,
    p_id_sucursal BIGINT,
    p_id_turno BIGINT,
    p_id_usuario_auditoria BIGINT
);
CREATE OR REPLACE FUNCTION gdo_abrir_dia(
    p_fecha_gasto DATE DEFAULT NULL,
    p_id_sucursal BIGINT DEFAULT NULL,
    p_id_turno BIGINT DEFAULT NULL,
    p_id_usuario_auditoria BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_id BIGINT;
    v_fecha DATE;
BEGIN
    SET TIME ZONE 'America/Lima';

    v_fecha := COALESCE(p_fecha_gasto, CURRENT_DATE);

    IF v_fecha > CURRENT_DATE THEN
        RETURN json_build_object(
            'error', 'No se puede abrir el gasto de un día futuro',
            'registro', NULL
        );
    END IF;

    IF p_id_sucursal IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM gen_sucursal WHERE id = p_id_sucursal AND estado = 1
    ) THEN
        RETURN json_build_object('error', 'La sucursal indicada no existe o está inactiva', 'registro', NULL);
    END IF;

    SELECT id INTO v_id
    FROM gdo_gasto_dia
    WHERE fecha_gasto = v_fecha
      AND COALESCE(id_sucursal, 0) = COALESCE(p_id_sucursal, 0)
      AND estado = 1;

    IF FOUND THEN
        -- Si el turno del día se cerró (o nunca tuvo uno) y ya hay otro abierto en la
        -- sucursal, el día pasa a ese turno. Las compras ya registradas conservan el
        -- suyo en gdo_gasto_detalle.id_turno, así que el arqueo cerrado no cambia.
        -- Solo el día en curso: un día pasado con su turno cerrado sigue cerrado.
        IF p_id_turno IS NOT NULL AND v_fecha = CURRENT_DATE THEN
            UPDATE gdo_gasto_dia d
            SET id_turno = p_id_turno,
                id_usuario_modificacion = COALESCE(p_id_usuario_auditoria, d.id_usuario_modificacion)
            WHERE d.id = v_id
              AND d.id_turno IS DISTINCT FROM p_id_turno
              AND NOT EXISTS (
                  SELECT 1 FROM caj_turno t
                  WHERE t.id = d.id_turno AND t.estado = 1 AND t.estado_turno = 1
              )
              AND EXISTS (
                  SELECT 1 FROM caj_turno t
                  WHERE t.id = p_id_turno AND t.estado = 1 AND t.estado_turno = 1
              )
              AND caj_turno_de_sucursal(p_id_turno, d.id_sucursal);
        END IF;

        RETURN gdo_obtener_dia(v_id);
    END IF;

    INSERT INTO gdo_gasto_dia (
        id_sucursal, id_turno, fecha_gasto, anio, mes,
        id_usuario_creacion, id_usuario_modificacion
    )
    VALUES (
        p_id_sucursal, p_id_turno, v_fecha,
        EXTRACT(YEAR FROM v_fecha)::SMALLINT,
        EXTRACT(MONTH FROM v_fecha)::SMALLINT,
        p_id_usuario_auditoria, p_id_usuario_auditoria
    )
    RETURNING id INTO v_id;

    RETURN gdo_obtener_dia(v_id);
END;
$function$;


-- ===== gastos-diarios/gastos/gdo_agregar_linea.sql =====
-- Agrego una compra al gasto del día. Si es a crédito genera el cargo en CxP (exige proveedor);
-- si es en efectivo exige turno abierto. Un producto de inventario además ingresa stock (ENTRADA por COMPRA).
DROP FUNCTION IF EXISTS gdo_agregar_linea(BIGINT, BIGINT, NUMERIC, NUMERIC, SMALLINT, BIGINT, BIGINT, VARCHAR, BIGINT);
DROP FUNCTION IF EXISTS gdo_agregar_linea(BIGINT, BIGINT, NUMERIC, NUMERIC, SMALLINT, BIGINT, BIGINT, VARCHAR, BIGINT, p_id_sucursal BIGINT);
CREATE OR REPLACE FUNCTION gdo_agregar_linea(
    p_id_gasto_dia BIGINT,
    p_id_insumo BIGINT,
    p_cantidad NUMERIC,
    p_precio_unitario NUMERIC,
    p_forma_pago SMALLINT DEFAULT 1,
    p_id_unidad_medida BIGINT DEFAULT NULL,
    p_id_proveedor BIGINT DEFAULT NULL,
    p_observacion VARCHAR DEFAULT NULL,
    p_id_usuario_auditoria BIGINT DEFAULT NULL,
    p_id_producto BIGINT DEFAULT NULL,
    p_id_almacen BIGINT DEFAULT NULL,
    p_id_sucursal BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_id BIGINT;
    v_dia RECORD;
    v_subtotal NUMERIC(12,2);
    v_estado_turno SMALLINT;
    v_id_turno BIGINT;
    v_id_cxp BIGINT;
    -- JSONB para usar -> y ->> sobre el resultado de cxp_registrar_cargo.
    v_cargo JSONB;
    v_nombre_insumo VARCHAR;
    v_producto RECORD;
    v_id_unidad BIGINT;
    v_id_almacen BIGINT;
    v_id_mov BIGINT;
    v_id_empresa BIGINT;
BEGIN
    SET TIME ZONE 'America/Lima';

    SELECT id, id_sucursal, id_turno, fecha_gasto, estado
    INTO v_dia
    FROM gdo_gasto_dia WHERE id = p_id_gasto_dia AND estado = 1
      AND (p_id_sucursal IS NULL OR id_sucursal = p_id_sucursal);

    IF NOT FOUND THEN
        RETURN json_build_object('error', 'El gasto del día no existe o fue anulado', 'registro', NULL);
    END IF;

    -- Insumos, productos y proveedores son de la empresa de la sucursal del día.
    SELECT id_empresa INTO v_id_empresa FROM gen_sucursal WHERE id = v_dia.id_sucursal;

    IF (p_id_insumo IS NULL) = (p_id_producto IS NULL) THEN
        RETURN json_build_object(
            'error', 'Elija un producto del inventario o un insumo de la lista, no ambos',
            'registro', NULL
        );
    END IF;

    v_id_unidad := p_id_unidad_medida;

    IF p_id_insumo IS NOT NULL THEN
        SELECT nombre INTO v_nombre_insumo
        FROM gdo_insumo WHERE id = p_id_insumo AND estado = 1
          AND (v_id_empresa IS NULL OR id_empresa = v_id_empresa);

        IF v_nombre_insumo IS NULL THEN
            RETURN json_build_object('error', 'El insumo indicado no existe o está inactivo', 'registro', NULL);
        END IF;
    ELSE
        SELECT pr.nombre, pr.id_unidad_medida, pr.id_almacen_stock, pr.controla_stock,
               COALESCE(tp.requiere_receta AND NOT tp.permite_stock_inicial, FALSE) AS solo_receta
        INTO v_producto
        FROM pro_producto pr
        LEFT JOIN pro_tipo_producto tp ON tp.id = pr.tipo_producto
        WHERE pr.id = p_id_producto AND pr.estado = 1
          AND (v_id_empresa IS NULL OR pr.id_empresa = v_id_empresa);

        IF NOT FOUND THEN
            RETURN json_build_object('error', 'El producto indicado no existe o está inactivo', 'registro', NULL);
        END IF;

        IF NOT v_producto.controla_stock THEN
            RETURN json_build_object(
                'error', v_producto.nombre || ' no controla stock: regístrelo como insumo de la lista',
                'registro', NULL
            );
        END IF;

        IF v_producto.solo_receta THEN
            RETURN json_build_object(
                'error', v_producto.nombre || ' se prepara con su receta, no se compra',
                'registro', NULL
            );
        END IF;

        IF p_id_usuario_auditoria IS NULL THEN
            RETURN json_build_object('error', 'No se identificó al usuario que registra la compra', 'registro', NULL);
        END IF;

        v_nombre_insumo := v_producto.nombre;
        v_id_unidad := v_producto.id_unidad_medida;

        -- Almacén: el elegido, si no el habitual del producto, si no el principal de crudos de la sucursal.
        v_id_almacen := COALESCE(p_id_almacen, v_producto.id_almacen_stock);
        IF v_id_almacen IS NULL THEN
            SELECT a.id INTO v_id_almacen
            FROM gen_almacen a
            WHERE a.estado = 1 AND a.tipo_almacen = 1
              AND (v_dia.id_sucursal IS NULL OR a.id_sucursal = v_dia.id_sucursal)
            ORDER BY a.es_principal DESC, a.id
            LIMIT 1;
        END IF;

        IF v_id_almacen IS NULL OR NOT EXISTS (
            SELECT 1 FROM gen_almacen WHERE id = v_id_almacen AND estado = 1
              AND (v_dia.id_sucursal IS NULL OR id_sucursal = v_dia.id_sucursal)
        ) THEN
            RETURN json_build_object('error', 'Indique un almacén activo donde ingresar la compra', 'registro', NULL);
        END IF;
    END IF;

    IF p_cantidad IS NULL OR p_cantidad <= 0 THEN
        RETURN json_build_object('error', 'La cantidad debe ser mayor a cero', 'registro', NULL);
    END IF;

    IF p_precio_unitario IS NULL OR p_precio_unitario < 0 THEN
        RETURN json_build_object('error', 'El precio no puede ser negativo', 'registro', NULL);
    END IF;

    IF COALESCE(p_forma_pago, 1) NOT IN (1, 2, 3) THEN
        RETURN json_build_object(
            'error', 'La forma de pago debe ser efectivo, Yape o crédito',
            'registro', NULL
        );
    END IF;

    IF v_id_unidad IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM pro_unidad_medida WHERE id = v_id_unidad AND estado = 1
    ) THEN
        RETURN json_build_object('error', 'La unidad de medida indicada no existe', 'registro', NULL);
    END IF;

    v_subtotal := ROUND(p_cantidad * p_precio_unitario, 2);

    IF p_forma_pago = 3 THEN
        IF p_id_proveedor IS NULL THEN
            RETURN json_build_object(
                'error', 'Una compra a crédito debe indicar a qué proveedor se le debe',
                'registro', NULL
            );
        END IF;

        IF NOT EXISTS (
            SELECT 1 FROM cli_persona
            WHERE id = p_id_proveedor AND estado = 1 AND es_proveedor = TRUE
              AND (v_id_empresa IS NULL OR id_empresa = v_id_empresa)
        ) THEN
            RETURN json_build_object(
                'error', 'El proveedor indicado no existe o no está marcado como proveedor',
                'registro', NULL
            );
        END IF;
    END IF;

    -- Turno al que se imputa una compra al contado: el del día si sigue abierto. Si el
    -- día de hoy quedó con un turno cerrado (o sin turno), el abierto de la sucursal,
    -- y el día pasa a él. La línea guarda su turno: el arqueo ya cerrado no cambia.
    IF p_forma_pago IN (1, 2) THEN
        SELECT estado_turno INTO v_estado_turno
        FROM caj_turno WHERE id = v_dia.id_turno AND estado = 1;

        IF v_estado_turno = 1 THEN
            v_id_turno := v_dia.id_turno;
        ELSIF v_dia.fecha_gasto = CURRENT_DATE THEN
            SELECT t.id INTO v_id_turno
            FROM caj_turno t
            JOIN caj_caja c ON c.id = t.id_caja
            WHERE t.estado = 1 AND t.estado_turno = 1 AND c.estado = 1
              AND (v_dia.id_sucursal IS NULL OR c.id_sucursal = v_dia.id_sucursal)
            ORDER BY (t.id_cajero = p_id_usuario_auditoria) DESC, t.id DESC
            LIMIT 1;

            IF v_id_turno IS NOT NULL THEN
                UPDATE gdo_gasto_dia
                SET id_turno = v_id_turno,
                    id_usuario_modificacion = COALESCE(p_id_usuario_auditoria, id_usuario_modificacion)
                WHERE id = p_id_gasto_dia;
            END IF;
        END IF;

        IF p_forma_pago = 1 AND v_id_turno IS NULL THEN
            RETURN json_build_object(
                'error', CASE
                    WHEN v_estado_turno = 2 THEN
                        'No se puede agregar: el turno de caja de ese día ya está cerrado'
                    ELSE
                        'Para registrar compras en efectivo debe haber un turno de caja abierto'
                END,
                'registro', NULL
            );
        END IF;
    END IF;

    -- Todo en un bloque: si el ingreso a inventario falla se deshacen también el cargo y la línea.
    BEGIN
        IF p_forma_pago = 3 THEN
            v_cargo := cxp_registrar_cargo(
                p_id_proveedor,
                v_subtotal,
                v_dia.fecha_gasto,
                NULL,
                NULL, -- el id de la línea se enlaza justo después del INSERT
                'Compra diaria: ' || v_nombre_insumo,
                p_id_usuario_auditoria
            )::JSONB;

            IF v_cargo->>'error' IS NOT NULL THEN
                RETURN json_build_object(
                    'error', 'No se pudo generar la deuda al proveedor: ' || (v_cargo->>'error'),
                    'registro', NULL
                );
            END IF;

            v_id_cxp := (v_cargo->'registro'->>'id')::BIGINT;
        END IF;

        INSERT INTO gdo_gasto_detalle (
            id_gasto_dia, id_insumo, id_producto, id_almacen, id_unidad_medida,
            id_proveedor, id_cxp_movimiento, id_turno,
            cantidad, precio_unitario, subtotal, forma_pago, observacion,
            id_usuario_creacion, id_usuario_modificacion
        )
        VALUES (
            p_id_gasto_dia, p_id_insumo, p_id_producto, v_id_almacen, v_id_unidad,
            p_id_proveedor, v_id_cxp, v_id_turno,
            p_cantidad, p_precio_unitario, v_subtotal,
            COALESCE(p_forma_pago, 1),
            NULLIF(TRIM(p_observacion), ''),
            p_id_usuario_auditoria, p_id_usuario_auditoria
        )
        RETURNING id INTO v_id;

        IF v_id_cxp IS NOT NULL THEN
            UPDATE cxp_movimiento SET id_gasto_diario = v_id WHERE id = v_id_cxp;
        END IF;

        IF p_id_producto IS NOT NULL THEN
            v_id_mov := alm_aplicar(
                'GDO-' || v_id, 'ENTRADA', 'COMPRA', 'gdo_gasto_detalle', v_id,
                jsonb_build_array(jsonb_build_object(
                    'id_producto', p_id_producto,
                    'id_almacen', v_id_almacen,
                    'id_unidad_medida', v_id_unidad,
                    'cantidad', p_cantidad,
                    'signo', 1,
                    'costo_unitario', p_precio_unitario,
                    'observacion', 'Compra del día ' || TO_CHAR(v_dia.fecha_gasto, 'DD/MM/YYYY')
                )),
                p_id_usuario_auditoria
            );

            UPDATE gdo_gasto_detalle SET id_alm_movimiento = v_id_mov WHERE id = v_id;
        END IF;
    EXCEPTION WHEN OTHERS THEN
        RETURN json_build_object('error', 'No se pudo registrar la compra: ' || SQLERRM, 'registro', NULL);
    END;

    IF p_id_insumo IS NOT NULL THEN
        UPDATE gdo_insumo
        SET precio_referencial = p_precio_unitario,
            id_usuario_modificacion = p_id_usuario_auditoria
        WHERE id = p_id_insumo;
    END IF;

    PERFORM gdo_recalcular_totales_dia(p_id_gasto_dia);

    RETURN gdo_obtener_dia(p_id_gasto_dia);
END;
$function$;


-- ===== gastos-diarios/gastos/gdo_anular_linea.sql =====
-- Anulo una línea del gasto del día (baja lógica) revirtiendo su cargo en CxP y su ingreso de stock.
-- Falla si el cargo ya no es el último movimiento del proveedor, si el stock ya se consumió
-- o si fue en efectivo y su turno ya se cerró.
DROP FUNCTION IF EXISTS gdo_anular_linea(
    p_id BIGINT,
    p_motivo VARCHAR,
    p_id_usuario_auditoria BIGINT
);
DROP FUNCTION IF EXISTS gdo_anular_linea(
    p_id BIGINT,
    p_motivo VARCHAR,
    p_id_usuario_auditoria BIGINT,
    p_id_sucursal BIGINT
);
CREATE OR REPLACE FUNCTION gdo_anular_linea(
    p_id BIGINT,
    p_motivo VARCHAR DEFAULT NULL,
    p_id_usuario_auditoria BIGINT DEFAULT NULL,
    p_id_sucursal BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_linea RECORD;
    v_estado_turno SMALLINT;
    v_reverso JSONB;
    v_disponible NUMERIC;
BEGIN
    SET TIME ZONE 'America/Lima';

    SELECT det.id, det.id_gasto_dia, det.forma_pago, det.id_cxp_movimiento,
           det.id_alm_movimiento, det.id_producto, det.id_almacen,
           det.id_unidad_medida, det.cantidad, det.precio_unitario,
           -- El turno del que salió el dinero; la cabecera pudo pasar a otro turno.
           COALESCE(det.id_turno, dia.id_turno) AS id_turno
    INTO v_linea
    FROM gdo_gasto_detalle det
    INNER JOIN gdo_gasto_dia dia ON det.id_gasto_dia = dia.id
    WHERE det.id = p_id AND det.estado = 1
      AND (p_id_sucursal IS NULL OR dia.id_sucursal = p_id_sucursal);

    IF NOT FOUND THEN
        RETURN json_build_object('error', 'La línea no existe o ya fue anulada', 'registro', NULL);
    END IF;

    IF v_linea.forma_pago = 1 AND v_linea.id_turno IS NOT NULL THEN
        SELECT estado_turno INTO v_estado_turno
        FROM caj_turno WHERE id = v_linea.id_turno;

        IF v_estado_turno = 2 THEN
            RETURN json_build_object(
                'error', 'No se puede anular: la compra fue en efectivo y el turno de caja del día ya está cerrado y arqueado.',
                'registro', NULL
            );
        END IF;
    END IF;

    IF v_linea.id_alm_movimiento IS NOT NULL THEN
        IF p_id_usuario_auditoria IS NULL THEN
            RETURN json_build_object('error', 'No se identificó al usuario que anula la compra', 'registro', NULL);
        END IF;

        SELECT COALESCE(stock_actual - stock_reservado, 0) INTO v_disponible
        FROM alm_producto_stock
        WHERE id_producto = v_linea.id_producto AND id_almacen = v_linea.id_almacen;

        IF COALESCE(v_disponible, 0) < v_linea.cantidad THEN
            RETURN json_build_object(
                'error', 'No se puede anular: el stock que ingresó esta compra ya se usó (disponible ' ||
                         TRIM(TO_CHAR(COALESCE(v_disponible, 0), 'FM999999990.####')) ||
                         '). Corrige el inventario con un ajuste.',
                'registro', NULL
            );
        END IF;
    END IF;

    -- Los reversos van en un bloque: si sacar el stock falla, tampoco se anula la deuda.
    BEGIN
        IF v_linea.id_cxp_movimiento IS NOT NULL THEN
            v_reverso := cxp_anular_movimiento(
                v_linea.id_cxp_movimiento,
                'Anulación de compra diaria',
                p_id_usuario_auditoria
            )::JSONB;

            IF (v_reverso->>'eliminado')::BOOLEAN = FALSE THEN
                RETURN json_build_object(
                    'error', COALESCE(
                        v_reverso->>'error',
                        'No se pudo revertir la deuda generada en cuentas por pagar.'
                    ),
                    'registro', NULL
                );
            END IF;
        END IF;

        IF v_linea.id_alm_movimiento IS NOT NULL THEN
            PERFORM alm_registrar(jsonb_build_object(
                'codigo', 'GDO-ANU-' || v_linea.id,
                'id_tipo_movimiento', (
                    SELECT o.id FROM gen_lista_opcion o JOIN gen_lista l ON l.id = o.id_lista
                    WHERE l.codigo = 'ALM_TIPO_MOVIMIENTO' AND o.codigo = 'SALIDA'),
                'id_motivo_movimiento', (
                    SELECT o.id FROM gen_lista_opcion o JOIN gen_lista l ON l.id = o.id_lista
                    WHERE l.codigo = 'ALM_MOTIVO_MOVIMIENTO' AND o.codigo = 'ANULACION_COMPRA'),
                'documento_tipo', 'gdo_gasto_detalle',
                'documento_id', v_linea.id,
                'id_movimiento_referencia', v_linea.id_alm_movimiento,
                'observacion', 'Anulación de compra del día: ' ||
                               COALESCE(NULLIF(TRIM(p_motivo), ''), 'sin motivo indicado'),
                'confirmar', TRUE,
                'detalles', jsonb_build_array(jsonb_build_object(
                    'id_producto', v_linea.id_producto,
                    'id_almacen', v_linea.id_almacen,
                    'id_unidad_medida', v_linea.id_unidad_medida,
                    'cantidad', v_linea.cantidad,
                    'signo', -1
                ))
            ), p_id_usuario_auditoria);
        END IF;
    EXCEPTION WHEN OTHERS THEN
        RETURN json_build_object('error', 'No se pudo anular la compra: ' || SQLERRM, 'registro', NULL);
    END;

    UPDATE gdo_gasto_detalle
    SET estado = 0,
        observacion = TRIM(BOTH ' ' FROM
            COALESCE(observacion || ' | ', '') ||
            'ANULADA: ' || COALESCE(NULLIF(TRIM(p_motivo), ''), 'sin motivo indicado')
        ),
        id_usuario_modificacion = p_id_usuario_auditoria
    WHERE id = p_id AND estado = 1;

    PERFORM gdo_recalcular_totales_dia(v_linea.id_gasto_dia);

    RETURN gdo_obtener_dia(v_linea.id_gasto_dia);
END;
$function$;


-- ===== reportes/rep_sucursal_en_ambito.sql =====
-- ¿La sucursal entra en el ámbito del reporte? Sin empresa no se restringe. Una fila
-- sin sucursal (datos anteriores a multiempresa) solo cuenta si hay una sola empresa
-- activa, porque no se sabe a qué empresa pertenece.
DROP FUNCTION IF EXISTS rep_sucursal_en_ambito(
    p_id_sucursal_fila BIGINT,
    p_id_empresa BIGINT,
    p_id_sucursal BIGINT
);
CREATE OR REPLACE FUNCTION rep_sucursal_en_ambito(
    p_id_sucursal_fila BIGINT,
    p_id_empresa BIGINT,
    p_id_sucursal BIGINT
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
AS $function$
    SELECT CASE
        WHEN p_id_sucursal_fila IS NULL THEN
            p_id_empresa IS NULL
            OR (SELECT COUNT(*) FROM gen_empresa e WHERE e.estado = 1) = 1
        ELSE
            (p_id_sucursal IS NULL OR p_id_sucursal_fila = p_id_sucursal)
            AND (
                p_id_empresa IS NULL
                OR EXISTS (
                    SELECT 1 FROM gen_sucursal s
                    WHERE s.id = p_id_sucursal_fila AND s.id_empresa = p_id_empresa
                )
            )
    END;
$function$;


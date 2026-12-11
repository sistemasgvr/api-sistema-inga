-- Triggers que reflejan cada cobro y cada pago en la cuenta bancaria vinculada a su medio.
-- Se crean después de la migración: así el cambio de códigos no genera movimientos.
-- Re-ejecutable.

-- Ventas: entra el cobro (y sale la comisión si es con tarjeta).
CREATE OR REPLACE FUNCTION ban_tr_ven_pago()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $function$
DECLARE
    v_pedido RECORD;
BEGIN
    SELECT p.codigo, p.fecha_cierre, s.id_empresa INTO v_pedido
    FROM ven_pedido p JOIN gen_sucursal s ON s.id = p.id_sucursal
    WHERE p.id = NEW.id_pedido;

    PERFORM ban_sincronizar_movimiento(
        'VENTA', NEW.id, v_pedido.id_empresa, NEW.medio_pago, 1::SMALLINT, NEW.monto,
        (COALESCE(v_pedido.fecha_cierre, NEW.fecha_creacion) AT TIME ZONE 'America/Lima')::DATE,
        ('Venta ' || v_pedido.codigo)::VARCHAR,
        NEW.estado = 1,
        TG_OP = 'INSERT' OR NEW.medio_pago IS DISTINCT FROM OLD.medio_pago,
        COALESCE(NEW.id_usuario_modificacion, NEW.id_usuario_creacion)
    );
    RETURN NULL;
END;
$function$;

-- Cuentas por cobrar: entra el abono del cliente.
CREATE OR REPLACE FUNCTION ban_tr_cxc_movimiento()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $function$
BEGIN
    IF NEW.tipo_movimiento <> 2 THEN
        RETURN NULL;
    END IF;

    PERFORM ban_sincronizar_movimiento(
        'CXC', NEW.id, NEW.id_empresa, NEW.medio_pago, 1::SMALLINT, NEW.monto,
        (NEW.fecha_creacion AT TIME ZONE 'America/Lima')::DATE,
        ('Cobro a ' || COALESCE((
            SELECT COALESCE(NULLIF(TRIM(CONCAT_WS(' ', p.nombres, p.apellido_paterno)), ''), p.razon_social)
            FROM cli_persona p WHERE p.id = NEW.id_persona), 'cliente'))::VARCHAR,
        NEW.estado = 1,
        TG_OP = 'INSERT' OR NEW.medio_pago IS DISTINCT FROM OLD.medio_pago,
        COALESCE(NEW.id_usuario_modificacion, NEW.id_usuario_creacion)
    );
    RETURN NULL;
END;
$function$;

-- Cuentas por pagar: sale el abono al proveedor.
CREATE OR REPLACE FUNCTION ban_tr_cxp_movimiento()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $function$
BEGIN
    IF NEW.tipo_movimiento <> 2 THEN
        RETURN NULL;
    END IF;

    PERFORM ban_sincronizar_movimiento(
        'CXP', NEW.id, NEW.id_empresa, NEW.medio_pago, 2::SMALLINT, NEW.monto,
        NEW.fecha_movimiento,
        ('Pago a ' || COALESCE((
            SELECT COALESCE(NULLIF(TRIM(CONCAT_WS(' ', p.nombres, p.apellido_paterno)), ''), p.razon_social)
            FROM cli_persona p WHERE p.id = NEW.id_persona), 'proveedor'))::VARCHAR,
        NEW.estado = 1,
        TG_OP = 'INSERT' OR NEW.medio_pago IS DISTINCT FROM OLD.medio_pago,
        COALESCE(NEW.id_usuario_modificacion, NEW.id_usuario_creacion)
    );
    RETURN NULL;
END;
$function$;

-- Gastos administrativos: salida.
CREATE OR REPLACE FUNCTION ban_tr_gad_gasto()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $function$
BEGIN
    PERFORM ban_sincronizar_movimiento(
        'GASTO_ADM', NEW.id, (SELECT c.id_empresa FROM gad_categoria c WHERE c.id = NEW.id_categoria),
        NEW.medio_pago, 2::SMALLINT, NEW.monto, NEW.fecha_gasto, NEW.concepto,
        NEW.estado = 1,
        TG_OP = 'INSERT' OR NEW.medio_pago IS DISTINCT FROM OLD.medio_pago,
        COALESCE(NEW.id_usuario_modificacion, NEW.id_usuario_creacion)
    );
    RETURN NULL;
END;
$function$;

-- Planilla: salida.
CREATE OR REPLACE FUNCTION ban_tr_pla_pago()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $function$
DECLARE
    v_trabajador RECORD;
BEGIN
    SELECT t.id_empresa, TRIM(CONCAT_WS(' ', t.nombres, t.apellidos)) AS nombre INTO v_trabajador
    FROM pla_trabajador t WHERE t.id = NEW.id_trabajador;

    PERFORM ban_sincronizar_movimiento(
        'PLANILLA', NEW.id, v_trabajador.id_empresa, NEW.medio_pago, 2::SMALLINT, NEW.monto,
        NEW.fecha_pago, ('Planilla: ' || v_trabajador.nombre)::VARCHAR,
        NEW.estado = 1,
        TG_OP = 'INSERT' OR NEW.medio_pago IS DISTINCT FROM OLD.medio_pago,
        COALESCE(NEW.id_usuario_modificacion, NEW.id_usuario_creacion)
    );
    RETURN NULL;
END;
$function$;

-- Compras del día: salida. La compra se inserta en 0 y luego recibe su total, por eso
-- también se crea cuando el total deja de ser 0. Aquí la forma 3 es crédito, no tarjeta.
CREATE OR REPLACE FUNCTION ban_tr_gdo_gasto_dia()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $function$
BEGIN
    PERFORM ban_sincronizar_movimiento(
        'COMPRA_DIA', NEW.id, (SELECT s.id_empresa FROM gen_sucursal s WHERE s.id = NEW.id_sucursal),
        CASE WHEN NEW.forma_pago IN (2, 5) THEN NEW.forma_pago END,
        2::SMALLINT, NEW.total_general, NEW.fecha_gasto,
        ('Compra ' || COALESCE(NEW.serie || '-' || NEW.numero, 'sin comprobante'))::VARCHAR,
        NEW.estado = 1,
        TG_OP = 'INSERT' OR OLD.total_general = 0 OR NEW.forma_pago IS DISTINCT FROM OLD.forma_pago,
        COALESCE(NEW.id_usuario_modificacion, NEW.id_usuario_creacion)
    );
    RETURN NULL;
END;
$function$;

DROP TRIGGER IF EXISTS trg_ban_ven_pago ON ven_pago;
CREATE TRIGGER trg_ban_ven_pago AFTER INSERT OR UPDATE ON ven_pago
FOR EACH ROW EXECUTE FUNCTION ban_tr_ven_pago();

DROP TRIGGER IF EXISTS trg_ban_cxc_movimiento ON cxc_movimiento;
CREATE TRIGGER trg_ban_cxc_movimiento AFTER INSERT OR UPDATE ON cxc_movimiento
FOR EACH ROW EXECUTE FUNCTION ban_tr_cxc_movimiento();

DROP TRIGGER IF EXISTS trg_ban_cxp_movimiento ON cxp_movimiento;
CREATE TRIGGER trg_ban_cxp_movimiento AFTER INSERT OR UPDATE ON cxp_movimiento
FOR EACH ROW EXECUTE FUNCTION ban_tr_cxp_movimiento();

DROP TRIGGER IF EXISTS trg_ban_gad_gasto ON gad_gasto;
CREATE TRIGGER trg_ban_gad_gasto AFTER INSERT OR UPDATE ON gad_gasto
FOR EACH ROW EXECUTE FUNCTION ban_tr_gad_gasto();

DROP TRIGGER IF EXISTS trg_ban_pla_pago ON pla_pago;
CREATE TRIGGER trg_ban_pla_pago AFTER INSERT OR UPDATE ON pla_pago
FOR EACH ROW EXECUTE FUNCTION ban_tr_pla_pago();

DROP TRIGGER IF EXISTS trg_ban_gdo_gasto_dia ON gdo_gasto_dia;
CREATE TRIGGER trg_ban_gdo_gasto_dia AFTER INSERT OR UPDATE ON gdo_gasto_dia
FOR EACH ROW EXECUTE FUNCTION ban_tr_gdo_gasto_dia();

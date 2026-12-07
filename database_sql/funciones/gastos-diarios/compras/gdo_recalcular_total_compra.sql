-- Recalcula el total de una compra: suma de los importes de sus ítems activos.
-- Los totales por forma de pago se mantienen coherentes mientras existan esas columnas.
DROP FUNCTION IF EXISTS gdo_recalcular_total_compra(BIGINT);
CREATE OR REPLACE FUNCTION gdo_recalcular_total_compra(p_id BIGINT)
RETURNS VOID
LANGUAGE plpgsql
AS $function$
DECLARE
    v_total NUMERIC(12,2);
BEGIN
    SELECT COALESCE(SUM(subtotal), 0) INTO v_total
    FROM gdo_gasto_detalle
    WHERE id_gasto_dia = p_id AND estado = 1;

    UPDATE gdo_gasto_dia
    SET total_general = v_total,
        total_efectivo = CASE WHEN forma_pago = 1 THEN v_total ELSE 0 END,
        total_yape = CASE WHEN forma_pago = 2 THEN v_total ELSE 0 END,
        total_credito = CASE WHEN forma_pago = 3 THEN v_total ELSE 0 END
    WHERE id = p_id;
END;
$function$;

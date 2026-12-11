-- Saldo de una cuenta: saldo inicial + ingresos - salidas vigentes desde su fecha de inicio.
DROP FUNCTION IF EXISTS ban_calcular_saldo(BIGINT);
CREATE OR REPLACE FUNCTION ban_calcular_saldo(p_id BIGINT)
RETURNS NUMERIC
LANGUAGE sql
STABLE
AS $function$
    SELECT c.saldo_inicial + COALESCE((
        SELECT SUM(CASE m.tipo_movimiento WHEN 1 THEN m.monto ELSE -m.monto END)
        FROM gen_cuenta_bancaria_movimiento m
        WHERE m.id_cuenta_bancaria = c.id
          AND m.estado = 1
          AND m.fecha_movimiento >= c.fecha_inicio
    ), 0)
    FROM gen_cuenta_bancaria c
    WHERE c.id = p_id;
$function$;

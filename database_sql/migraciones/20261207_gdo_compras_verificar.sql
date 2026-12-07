-- Verifica la migración a compras por comprobante. Re-ejecutable.
--
-- Recalcula con las funciones instaladas AHORA (las nuevas) las mismas claves que
-- 20261207_gdo_compras_por_comprobante.sql guardó en gdo_migracion_compras_foto
-- antes de mover los datos. Si alguna difiere, aborta la transacción completa:
-- no queda nada a medio migrar.
DO $mig$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        WITH despues AS (
            SELECT 'turno:' || t.id || ':' || k.clave AS clave,
                   ((caj_calcular_totales_turno(t.id))::JSONB ->> k.clave)::NUMERIC(14, 2) AS valor
            FROM (
                SELECT DISTINCT split_part(clave, ':', 2)::BIGINT AS id
                FROM gdo_migracion_compras_foto WHERE clave LIKE 'turno:%'
                UNION
                SELECT id_turno FROM gdo_gasto_dia WHERE id_turno IS NOT NULL
            ) t
            CROSS JOIN (VALUES ('efectivo_esperado'), ('pagos_efectivo'), ('pagos_yape')) k(clave)
            UNION ALL
            SELECT 'proveedor:' || p.id, cxp_calcular_saldo_proveedor(p.id)::NUMERIC(14, 2)
            FROM (SELECT DISTINCT id_persona AS id FROM cxp_movimiento) p
            UNION ALL
            SELECT 'dia:' || fecha_gasto || ':' || COALESCE(id_sucursal, 0) || ':' || forma_pago,
                   SUM(total_general)::NUMERIC(14, 2)
            FROM gdo_gasto_dia
            WHERE estado = 1
            GROUP BY fecha_gasto, COALESCE(id_sucursal, 0), forma_pago
        )
        SELECT COALESCE(a.clave, d.clave) AS clave, a.valor AS antes, d.valor AS despues
        FROM gdo_migracion_compras_foto a
        FULL JOIN despues d ON d.clave = a.clave
        WHERE COALESCE(a.valor, 0) <> COALESCE(d.valor, 0)
        ORDER BY 1
    LOOP
        RAISE EXCEPTION 'Migración de compras: % antes=% después=%', r.clave, r.antes, r.despues;
    END LOOP;
END $mig$;

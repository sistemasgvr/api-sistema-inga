-- Compras por comprobante. Re-ejecutable.
--
-- Hasta ahora gdo_gasto_dia era la cabecera de un día (una por fecha y sucursal)
-- y cada línea de gdo_gasto_detalle era una compra suelta con su propia forma de
-- pago, proveedor, turno y deuda. Desde aquí cada fila de gdo_gasto_dia es una
-- COMPRA: un comprobante (boleta, factura o sin comprobante) con su proveedor,
-- su forma de pago y su turno, y varios ítems en gdo_gasto_detalle.
--
-- Datos: cada línea vieja pasa a ser una compra "Sin comprobante" con lo que la
-- línea ya tenía (forma de pago, proveedor, deuda, turno). Solo se tocan las
-- cabeceras viejas (forma_pago IS NULL): por eso se puede ejecutar dos veces.
--
-- Antes de mover nada se guarda una foto de lo que caja, cuentas por pagar y
-- reportes deben seguir mostrando (gdo_migracion_compras_foto). La verifica
-- 20261207_gdo_compras_verificar.sql con las funciones nuevas ya cargadas.
--
-- Las columnas de pago de la línea (forma_pago, id_proveedor, id_cxp_movimiento,
-- id_turno) quedan sin uso y las borra una migración posterior.

-- 1. Columnas nuevas de la compra (nullable: los datos se completan en el paso 4).
--    Van antes de la foto para que la foto distinga días viejos de compras ya
--    migradas; agregar columnas vacías no cambia ningún número.
ALTER TABLE gdo_gasto_dia ADD COLUMN IF NOT EXISTS tipo_comprobante SMALLINT;
ALTER TABLE gdo_gasto_dia ADD COLUMN IF NOT EXISTS serie VARCHAR(10);
ALTER TABLE gdo_gasto_dia ADD COLUMN IF NOT EXISTS numero VARCHAR(20);
ALTER TABLE gdo_gasto_dia ADD COLUMN IF NOT EXISTS id_proveedor BIGINT;
ALTER TABLE gdo_gasto_dia ADD COLUMN IF NOT EXISTS forma_pago SMALLINT;
ALTER TABLE gdo_gasto_dia ADD COLUMN IF NOT EXISTS id_cxp_movimiento BIGINT;

DO $mig$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_gdo_dia_proveedor') THEN
        ALTER TABLE gdo_gasto_dia
            ADD CONSTRAINT fk_gdo_dia_proveedor FOREIGN KEY (id_proveedor) REFERENCES cli_persona (id);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_gdo_dia_cxp') THEN
        ALTER TABLE gdo_gasto_dia
            ADD CONSTRAINT fk_gdo_dia_cxp FOREIGN KEY (id_cxp_movimiento) REFERENCES cxp_movimiento (id);
    END IF;
END $mig$;

-- 2. Foto de control, calculada con las funciones instaladas en este momento.
--    Claves: turno:<id>:efectivo_esperado|pagos_efectivo|pagos_yape,
--            proveedor:<id>, dia:<fecha>:<sucursal>:<forma de pago>.
CREATE TABLE IF NOT EXISTS gdo_migracion_compras_foto (
    clave TEXT PRIMARY KEY,
    valor NUMERIC(14, 2)
);
COMMENT ON TABLE gdo_migracion_compras_foto IS
    'Control de la migración a compras por comprobante: valores de caja, CxP y días antes de migrar. Se puede borrar después de verificar.';

TRUNCATE gdo_migracion_compras_foto;

INSERT INTO gdo_migracion_compras_foto (clave, valor)
SELECT 'turno:' || t.id || ':' || k.clave,
       ((caj_calcular_totales_turno(t.id))::JSONB ->> k.clave)::NUMERIC
FROM (
    SELECT id_turno AS id FROM gdo_gasto_detalle WHERE id_turno IS NOT NULL
    UNION
    SELECT id_turno FROM gdo_gasto_dia WHERE id_turno IS NOT NULL
) t
CROSS JOIN (VALUES ('efectivo_esperado'), ('pagos_efectivo'), ('pagos_yape')) k(clave);

INSERT INTO gdo_migracion_compras_foto (clave, valor)
SELECT 'proveedor:' || p.id, cxp_calcular_saldo_proveedor(p.id)
FROM (SELECT DISTINCT id_persona AS id FROM cxp_movimiento) p;

-- Días viejos se suman por línea; compras ya migradas (o nuevas), por cabecera.
INSERT INTO gdo_migracion_compras_foto (clave, valor)
SELECT 'dia:' || x.fecha || ':' || x.sucursal || ':' || x.forma, SUM(x.monto)
FROM (
    SELECT d.fecha_gasto AS fecha, COALESCE(d.id_sucursal, 0) AS sucursal, det.forma_pago AS forma, det.subtotal AS monto
    FROM gdo_gasto_detalle det
    JOIN gdo_gasto_dia d ON d.id = det.id_gasto_dia
    WHERE d.forma_pago IS NULL AND d.estado = 1 AND det.estado = 1
    UNION ALL
    SELECT fecha_gasto, COALESCE(id_sucursal, 0), forma_pago, total_general
    FROM gdo_gasto_dia
    WHERE forma_pago IS NOT NULL AND estado = 1
) x
GROUP BY x.fecha, x.sucursal, x.forma;

-- 3. Ya no hay una cabecera por día: puede haber varias compras por fecha y sucursal.
DROP INDEX IF EXISTS uq_gdo_gasto_dia;

-- El costo unitario sale de importe / cantidad: con 2 decimales se perdía precisión
-- (el kárdex guarda costos con 4).
ALTER TABLE gdo_gasto_detalle ALTER COLUMN precio_unitario TYPE NUMERIC(14, 4);
ALTER TABLE gdo_gasto_detalle ALTER COLUMN forma_pago DROP NOT NULL;
ALTER TABLE gdo_gasto_detalle ALTER COLUMN forma_pago DROP DEFAULT;

-- 4. Datos: una compra "Sin comprobante" por cada línea de un día viejo.
DROP TABLE IF EXISTS tmp_gdo_mapa_compras;
CREATE TEMP TABLE tmp_gdo_mapa_compras (
    id_linea  BIGINT PRIMARY KEY,
    id_compra BIGINT NOT NULL
) ON COMMIT DROP;

DO $mig$
DECLARE
    r RECORD;
    v_id BIGINT;
BEGIN
    FOR r IN
        SELECT det.id, det.id_turno, det.id_proveedor, det.id_cxp_movimiento, det.subtotal,
               COALESCE(det.forma_pago, 1) AS forma_pago,
               det.estado, det.observacion,
               det.id_usuario_creacion, det.id_usuario_modificacion,
               det.fecha_creacion, det.fecha_modificacion,
               d.id_sucursal, d.fecha_gasto, d.anio, d.mes,
               d.estado AS estado_dia, d.observacion AS observacion_dia
        FROM gdo_gasto_detalle det
        JOIN gdo_gasto_dia d ON d.id = det.id_gasto_dia
        WHERE d.forma_pago IS NULL
        ORDER BY det.id
    LOOP
        INSERT INTO gdo_gasto_dia (
            id_sucursal, id_turno, fecha_gasto, anio, mes,
            total_efectivo, total_yape, total_credito, total_general,
            observacion, estado,
            tipo_comprobante, forma_pago, id_proveedor, id_cxp_movimiento,
            id_usuario_creacion, id_usuario_modificacion, fecha_creacion, fecha_modificacion
        )
        VALUES (
            r.id_sucursal, r.id_turno, r.fecha_gasto, r.anio, r.mes,
            CASE WHEN r.forma_pago = 1 THEN r.subtotal ELSE 0 END,
            CASE WHEN r.forma_pago = 2 THEN r.subtotal ELSE 0 END,
            CASE WHEN r.forma_pago = 3 THEN r.subtotal ELSE 0 END,
            r.subtotal,
            LEFT(NULLIF(CONCAT_WS(' | ', 'Día: ' || r.observacion_dia, r.observacion), ''), 255),
            CASE WHEN r.estado_dia = 1 AND r.estado = 1 THEN 1 ELSE 0 END,
            3, r.forma_pago, r.id_proveedor, r.id_cxp_movimiento,
            r.id_usuario_creacion, r.id_usuario_modificacion, r.fecha_creacion, r.fecha_modificacion
        )
        RETURNING id INTO v_id;

        INSERT INTO tmp_gdo_mapa_compras (id_linea, id_compra) VALUES (r.id, v_id);
    END LOOP;
END $mig$;

UPDATE gdo_gasto_detalle det
SET id_gasto_dia = m.id_compra
FROM tmp_gdo_mapa_compras m
WHERE det.id = m.id_linea;

-- Un solo UPDATE: los ids de línea y de compra salen de secuencias distintas y
-- pueden coincidir; actualizar fila por fila podría reapuntar dos veces.
UPDATE cxp_movimiento cm
SET id_gasto_diario = m.id_compra
FROM tmp_gdo_mapa_compras m
WHERE cm.id_gasto_diario = m.id_linea;

DELETE FROM gdo_gasto_dia g
WHERE g.forma_pago IS NULL
  AND NOT EXISTS (SELECT 1 FROM gdo_gasto_detalle det WHERE det.id_gasto_dia = g.id);

-- 5. Reglas de la compra.
ALTER TABLE gdo_gasto_dia ALTER COLUMN tipo_comprobante SET DEFAULT 3;
ALTER TABLE gdo_gasto_dia ALTER COLUMN tipo_comprobante SET NOT NULL;
ALTER TABLE gdo_gasto_dia ALTER COLUMN forma_pago SET NOT NULL;

DO $mig$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'ck_gdo_dia_tipo_comprobante') THEN
        ALTER TABLE gdo_gasto_dia
            ADD CONSTRAINT ck_gdo_dia_tipo_comprobante CHECK (tipo_comprobante IN (1, 2, 3));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'ck_gdo_dia_forma_pago') THEN
        ALTER TABLE gdo_gasto_dia
            ADD CONSTRAINT ck_gdo_dia_forma_pago CHECK (forma_pago IN (1, 2, 3));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'ck_gdo_dia_credito_proveedor') THEN
        ALTER TABLE gdo_gasto_dia
            ADD CONSTRAINT ck_gdo_dia_credito_proveedor CHECK (forma_pago <> 3 OR id_proveedor IS NOT NULL);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'ck_gdo_dia_comprobante') THEN
        ALTER TABLE gdo_gasto_dia
            ADD CONSTRAINT ck_gdo_dia_comprobante
            CHECK (tipo_comprobante = 3 OR (serie IS NOT NULL AND numero IS NOT NULL));
    END IF;
END $mig$;

-- 6. Un comprobante vigente no se registra dos veces: por proveedor, o por
--    sucursal cuando la compra no tiene proveedor.
CREATE UNIQUE INDEX IF NOT EXISTS uq_gdo_compra_comprobante_proveedor
    ON gdo_gasto_dia (id_proveedor, tipo_comprobante, serie, numero)
    WHERE estado = 1 AND tipo_comprobante IN (1, 2) AND id_proveedor IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS uq_gdo_compra_comprobante_sucursal
    ON gdo_gasto_dia (COALESCE(id_sucursal, 0), tipo_comprobante, serie, numero)
    WHERE estado = 1 AND tipo_comprobante IN (1, 2) AND id_proveedor IS NULL;

CREATE INDEX IF NOT EXISTS ix_gdo_compra_turno
    ON gdo_gasto_dia (id_turno)
    WHERE id_turno IS NOT NULL;

-- 7. Documentación.
COMMENT ON TABLE gdo_gasto_dia IS
    'Compra del día: una fila por comprobante (boleta, factura o sin comprobante). El nombre se conserva por compatibilidad.';
COMMENT ON COLUMN gdo_gasto_dia.fecha_gasto IS 'Fecha de la compra (la del comprobante).';
COMMENT ON COLUMN gdo_gasto_dia.id_turno IS
    'Turno de caja al que se imputa la compra al contado (efectivo o Yape). NULL en compras a crédito o Yape sin turno.';
COMMENT ON COLUMN gdo_gasto_dia.total_general IS 'Total de la compra: suma de los importes de sus ítems.';
COMMENT ON COLUMN gdo_gasto_dia.tipo_comprobante IS 'TIPO_COMPROBANTE_COMPRA: 1 boleta, 2 factura, 3 sin comprobante.';
COMMENT ON COLUMN gdo_gasto_dia.serie IS 'Serie del comprobante en mayúsculas. Obligatoria en boleta y factura.';
COMMENT ON COLUMN gdo_gasto_dia.numero IS 'Número del comprobante. Obligatorio en boleta y factura.';
COMMENT ON COLUMN gdo_gasto_dia.id_proveedor IS 'Proveedor de la compra. Opcional, obligatorio a crédito.';
COMMENT ON COLUMN gdo_gasto_dia.forma_pago IS 'Forma de pago de toda la compra: 1 efectivo, 2 Yape, 3 crédito.';
COMMENT ON COLUMN gdo_gasto_dia.id_cxp_movimiento IS 'Cargo en cuentas por pagar generado por la compra a crédito.';
COMMENT ON COLUMN gdo_gasto_detalle.subtotal IS 'Importe del ítem tal como figura en el comprobante.';
COMMENT ON COLUMN gdo_gasto_detalle.precio_unitario IS 'Costo unitario calculado: importe / cantidad, con 4 decimales.';
COMMENT ON COLUMN cxp_movimiento.id_gasto_diario IS 'Compra del día (gdo_gasto_dia) que generó el cargo a crédito.';

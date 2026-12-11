-- Cada compra del día guarda el turno de caja del que salió el dinero.
-- Re-ejecutable.
--
-- Antes el turno solo vivía en la cabecera del día (gdo_gasto_dia.id_turno) y
-- se fijaba al crear el día. Si ese turno se cerraba y se abría otro el mismo
-- día, las compras en efectivo quedaban bloqueadas ("el turno de caja del día
-- ya está cerrado") aunque hubiera una caja abierta. Y mover la cabecera al
-- turno nuevo habría cambiado el arqueo del turno ya cerrado.
--
-- Ahora la línea lleva su propio turno: la cabecera puede pasar al turno
-- abierto sin tocar lo que ya se cuadró. Después de esto hay que volver a cargar:
--   funciones/gastos-diarios/gastos/gdo_abrir_dia.sql
--   funciones/gastos-diarios/gastos/gdo_agregar_linea.sql
--   funciones/gastos-diarios/gastos/gdo_anular_linea.sql
--   funciones/caja/turnos/caj_movimientos_externos.sql

-- El relleno va solo cuando la columna se acaba de crear: después, una línea al
-- contado sin turno es válida (un Yape registrado con la caja del día ya cerrada)
-- y repetir el relleno la metería en el arqueo de un turno cerrado.
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.columns
               WHERE table_schema = current_schema()
                 AND table_name = 'gdo_gasto_detalle' AND column_name = 'id_turno') THEN
        RETURN;
    END IF;

    ALTER TABLE gdo_gasto_detalle ADD COLUMN id_turno BIGINT;

    -- Las líneas al contado que ya existen se imputaban al turno de la cabecera.
    UPDATE gdo_gasto_detalle det
    SET id_turno = d.id_turno
    FROM gdo_gasto_dia d
    WHERE d.id = det.id_gasto_dia
      AND det.forma_pago IN (1, 2)
      AND d.id_turno IS NOT NULL;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_gdo_detalle_turno') THEN
        ALTER TABLE gdo_gasto_detalle
            ADD CONSTRAINT fk_gdo_detalle_turno FOREIGN KEY (id_turno) REFERENCES caj_turno (id);
    END IF;
END $$;

CREATE INDEX IF NOT EXISTS ix_gdo_detalle_turno
    ON gdo_gasto_detalle (id_turno)
    WHERE id_turno IS NOT NULL;

COMMENT ON COLUMN gdo_gasto_detalle.id_turno IS
    'Turno de caja al que se imputa la compra al contado (efectivo o Yape). NULL en compras a credito.';

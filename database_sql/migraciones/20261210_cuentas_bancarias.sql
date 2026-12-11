-- Cuentas bancarias: transferencia como medio de pago propio, cuentas de la
-- empresa y libro de movimientos. Se puede volver a ejecutar.

-- 1. MEDIO_PAGO 5 = Transferencia. El 3 queda solo para tarjeta.
INSERT INTO gen_lista_opcion (id_lista, codigo, nombre, valor_entero, orden)
SELECT l.id, 'TRANSFERENCIA', 'Transferencia', 5, 5
FROM gen_lista l
WHERE l.codigo = 'MEDIO_PAGO'
ON CONFLICT (id_lista, codigo) DO NOTHING;

-- 2. En estos módulos el 3 siempre se mostró como "Transferencia". Las ventas
--    (ven_pago) no se tocan: ahí el 3 es tarjeta.
UPDATE cxc_movimiento SET medio_pago = 5 WHERE medio_pago = 3;
UPDATE cxp_movimiento SET medio_pago = 5 WHERE medio_pago = 3;
UPDATE gad_gasto      SET medio_pago = 5 WHERE medio_pago = 3;
UPDATE pla_pago       SET medio_pago = 5 WHERE medio_pago = 3;

-- 3. Compras diarias: forma de pago 5 = transferencia (3 sigue siendo crédito).
ALTER TABLE gdo_gasto_dia DROP CONSTRAINT IF EXISTS ck_gdo_dia_forma_pago;
ALTER TABLE gdo_gasto_dia ADD CONSTRAINT ck_gdo_dia_forma_pago CHECK (forma_pago IN (1, 2, 3, 5));
COMMENT ON COLUMN gdo_gasto_dia.forma_pago IS
    'Forma de pago de toda la compra: 1 efectivo, 2 Yape, 3 crédito, 5 transferencia.';

-- 4. Cuentas de la empresa (la tabla ya existía, sin uso).
ALTER TABLE gen_cuenta_bancaria ADD COLUMN IF NOT EXISTS nombre VARCHAR(100);
ALTER TABLE gen_cuenta_bancaria ADD COLUMN IF NOT EXISTS saldo_inicial NUMERIC(12, 2) NOT NULL DEFAULT 0;
ALTER TABLE gen_cuenta_bancaria ADD COLUMN IF NOT EXISTS fecha_inicio DATE NOT NULL DEFAULT CURRENT_DATE;
ALTER TABLE gen_cuenta_bancaria ADD COLUMN IF NOT EXISTS recibe_yape BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE gen_cuenta_bancaria ADD COLUMN IF NOT EXISTS recibe_tarjeta BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE gen_cuenta_bancaria ADD COLUMN IF NOT EXISTS recibe_transferencia BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE gen_cuenta_bancaria ADD COLUMN IF NOT EXISTS comision_tarjeta NUMERIC(5, 2) NOT NULL DEFAULT 0;
UPDATE gen_cuenta_bancaria SET nombre = numero_cuenta WHERE nombre IS NULL;
ALTER TABLE gen_cuenta_bancaria ALTER COLUMN nombre SET NOT NULL;

DO $mig$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'ck_cuenta_bancaria_comision') THEN
        ALTER TABLE gen_cuenta_bancaria
            ADD CONSTRAINT ck_cuenta_bancaria_comision CHECK (comision_tarjeta BETWEEN 0 AND 100);
    END IF;
END $mig$;

-- Cada medio apunta a una sola cuenta activa de la empresa.
CREATE UNIQUE INDEX IF NOT EXISTS uq_cuenta_bancaria_yape
    ON gen_cuenta_bancaria (id_empresa) WHERE estado = 1 AND recibe_yape;
CREATE UNIQUE INDEX IF NOT EXISTS uq_cuenta_bancaria_tarjeta
    ON gen_cuenta_bancaria (id_empresa) WHERE estado = 1 AND recibe_tarjeta;
CREATE UNIQUE INDEX IF NOT EXISTS uq_cuenta_bancaria_transferencia
    ON gen_cuenta_bancaria (id_empresa) WHERE estado = 1 AND recibe_transferencia;

COMMENT ON COLUMN gen_cuenta_bancaria.saldo_inicial IS 'Saldo que tenía el banco al crear la cuenta en el sistema.';
COMMENT ON COLUMN gen_cuenta_bancaria.fecha_inicio IS 'Los movimientos con fecha anterior no cuentan para el saldo.';
COMMENT ON COLUMN gen_cuenta_bancaria.comision_tarjeta IS 'Porcentaje que descuenta el banco por cada venta con tarjeta.';

-- 5. Libro de movimientos. El saldo no se guarda: se calcula con ban_calcular_saldo.
CREATE TABLE IF NOT EXISTS gen_cuenta_bancaria_movimiento (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_cuenta_bancaria      BIGINT       NOT NULL,
    tipo_movimiento         SMALLINT     NOT NULL,
    origen                  VARCHAR(20)  NOT NULL,
    id_origen               BIGINT,
    medio_pago              SMALLINT,
    monto                   NUMERIC(12, 2) NOT NULL,
    comision_porcentaje     NUMERIC(5, 2),
    fecha_movimiento        DATE         NOT NULL,
    motivo                  VARCHAR(255) NOT NULL,
    num_operacion           VARCHAR(50),
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_cuenta_bancaria_mov_tipo CHECK (tipo_movimiento IN (1, 2)),
    CONSTRAINT ck_cuenta_bancaria_mov_monto CHECK (monto > 0),
    CONSTRAINT ck_cuenta_bancaria_mov_origen CHECK (origen IN ('VENTA', 'VENTA_COMISION', 'CXC', 'CXP',
        'GASTO_ADM', 'PLANILLA', 'COMPRA_DIA', 'MANUAL')),
    CONSTRAINT fk_cuenta_bancaria_mov_cuenta FOREIGN KEY (id_cuenta_bancaria) REFERENCES gen_cuenta_bancaria (id),
    CONSTRAINT fk_cuenta_bancaria_mov_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_cuenta_bancaria_mov_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Una operación nunca cuenta dos veces.
CREATE UNIQUE INDEX IF NOT EXISTS uq_cuenta_bancaria_mov_origen
    ON gen_cuenta_bancaria_movimiento (origen, id_origen) WHERE id_origen IS NOT NULL;
CREATE INDEX IF NOT EXISTS ix_cuenta_bancaria_mov_cuenta
    ON gen_cuenta_bancaria_movimiento (id_cuenta_bancaria, fecha_movimiento, id);

COMMENT ON TABLE gen_cuenta_bancaria_movimiento IS
    'Ingresos (1) y salidas (2) de cada cuenta. Los de otros módulos los escriben los triggers trg_ban_*.';

-- 6. Listas de los formularios.
INSERT INTO gen_lista (codigo, nombre, descripcion) VALUES
    ('BANCO', 'Banco', 'Bancos de las cuentas de la empresa'),
    ('CUENTA_BANCARIA_TIPO', 'Tipo de cuenta bancaria', NULL)
ON CONFLICT (codigo) DO NOTHING;

INSERT INTO gen_lista_opcion (id_lista, codigo, nombre, valor_entero, orden)
SELECT l.id, v.codigo, v.nombre, v.valor, v.valor
FROM (VALUES
    ('BANCO', 'BCP', 'BCP', 1),
    ('BANCO', 'INTERBANK', 'Interbank', 2),
    ('BANCO', 'BBVA', 'BBVA', 3),
    ('BANCO', 'SCOTIABANK', 'Scotiabank', 4),
    ('BANCO', 'NACION', 'Banco de la Nación', 5),
    ('BANCO', 'BANBIF', 'BanBif', 6),
    ('BANCO', 'PICHINCHA', 'Pichincha', 7),
    ('BANCO', 'OTRO', 'Otro', 99),
    ('CUENTA_BANCARIA_TIPO', 'AHORROS', 'Ahorros', 1),
    ('CUENTA_BANCARIA_TIPO', 'CORRIENTE', 'Corriente', 2)
) AS v(lista, codigo, nombre, valor)
JOIN gen_lista l ON l.codigo = v.lista
ON CONFLICT (id_lista, codigo) DO NOTHING;

DROP TRIGGER IF EXISTS trg_gen_cuenta_bancaria_movimiento_mod ON gen_cuenta_bancaria_movimiento;
CREATE TRIGGER trg_gen_cuenta_bancaria_movimiento_mod
BEFORE UPDATE ON gen_cuenta_bancaria_movimiento
FOR EACH ROW
EXECUTE FUNCTION fn_set_fecha_modificacion();

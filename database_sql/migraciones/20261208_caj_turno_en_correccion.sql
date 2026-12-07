-- Turno "En corrección". Re-ejecutable.
--
-- Un turno cerrado se puede reabrir (estado 3) para registrar o anular una
-- compra diaria de su fecha que se olvidó, ajustar el arqueo y volver a cerrarlo.
-- El turno sigue perteneciendo a su día: el recierre no cambia fecha_cierre.
--
-- Cada reapertura deja una fila de historial con el cierre que había (y, al
-- recerrar, el cierre nuevo), más una copia del conteo por denominaciones:
-- caj_guardar_arqueo borra el detalle anterior antes de insertar el nuevo, así
-- que sin la copia el conteo original se perdería.
--
-- caj_turno.estado_turno no tiene CHECK que limite sus valores: no hay nada que
-- ampliar para admitir el 3.

-- 1. Catálogo: TURNO_ESTADO 3 = En corrección.
INSERT INTO gen_lista_opcion (id_lista, codigo, nombre, valor_entero, orden)
SELECT l.id, 'EN_CORRECCION', 'En corrección', 3, 3
FROM gen_lista l
WHERE l.codigo = 'TURNO_ESTADO'
ON CONFLICT (id_lista, codigo) DO NOTHING;

-- 2. Historial de reaperturas: cierre anterior y cierre nuevo.
CREATE TABLE IF NOT EXISTS caj_turno_reapertura (
    id                              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_turno                        BIGINT         NOT NULL,
    motivo                          VARCHAR(255)   NOT NULL,
    monto_cierre_sistema_anterior   NUMERIC(12, 2),
    monto_cierre_declarado_anterior NUMERIC(12, 2),
    monto_diferencia_anterior       NUMERIC(12, 2),
    fecha_cierre_anterior           TIMESTAMPTZ,
    id_usuario_reapertura           BIGINT,
    fecha_reapertura                TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    monto_cierre_sistema_nuevo      NUMERIC(12, 2),
    monto_cierre_declarado_nuevo    NUMERIC(12, 2),
    monto_diferencia_nuevo          NUMERIC(12, 2),
    fecha_recierre                  TIMESTAMPTZ,
    id_usuario_recierre             BIGINT,
    estado                          SMALLINT       NOT NULL DEFAULT 1,
    id_usuario_creacion             BIGINT,
    id_usuario_modificacion         BIGINT,
    fecha_creacion                  TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion              TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_caj_turno_reapertura_turno FOREIGN KEY (id_turno) REFERENCES caj_turno (id),
    CONSTRAINT fk_caj_turno_reapertura_usr_reapertura FOREIGN KEY (id_usuario_reapertura) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_caj_turno_reapertura_usr_recierre FOREIGN KEY (id_usuario_recierre) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_caj_turno_reapertura_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_caj_turno_reapertura_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS ix_caj_turno_reapertura_turno
    ON caj_turno_reapertura (id_turno);

-- Una sola reapertura sin recerrar por turno.
CREATE UNIQUE INDEX IF NOT EXISTS uq_caj_turno_reapertura_abierta
    ON caj_turno_reapertura (id_turno)
    WHERE fecha_recierre IS NULL AND estado = 1;

-- 3. Conteo por denominaciones que tenía el turno al reabrirse.
CREATE TABLE IF NOT EXISTS caj_arqueo_detalle_reapertura (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_reapertura           BIGINT         NOT NULL,
    denominacion            NUMERIC(12, 2) NOT NULL,
    cantidad                INTEGER        NOT NULL DEFAULT 0,
    monto_subtotal          NUMERIC(12, 2) NOT NULL DEFAULT 0,
    estado                  SMALLINT       NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_caj_arqueo_reapertura FOREIGN KEY (id_reapertura) REFERENCES caj_turno_reapertura (id),
    CONSTRAINT fk_caj_arqueo_detalle_reapertura_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_caj_arqueo_detalle_reapertura_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS ix_caj_arqueo_detalle_reapertura
    ON caj_arqueo_detalle_reapertura (id_reapertura);

COMMENT ON TABLE caj_turno_reapertura IS
    'Reaperturas de turnos de caja en corrección: cierre anterior, motivo y cierre nuevo al recerrar.';
COMMENT ON TABLE caj_arqueo_detalle_reapertura IS
    'Conteo por denominaciones que tenía el turno al reabrirse (caj_guardar_arqueo lo reemplaza).';

-- 4. Permiso: lo tiene el rol de administración; los demás roles se asignan a mano.
INSERT INTO auth_permiso (codigo, nombre, descripcion, modulo, estado) VALUES
('turnos.reabrir', 'Reabrir turno para corrección',
 'Permite reabrir un turno cerrado para registrar compras olvidadas y volver a cerrarlo', 'Turnos', 1)
ON CONFLICT (codigo) DO UPDATE
SET
  nombre = EXCLUDED.nombre,
  descripcion = EXCLUDED.descripcion,
  modulo = EXCLUDED.modulo,
  estado = EXCLUDED.estado;

-- Si alguien lo quitó a mano, volver a ejecutar no lo devuelve.
INSERT INTO auth_rol_permiso (id_rol, id_permiso, estado)
SELECT r.id, p.id, 1
FROM auth_rol r
JOIN auth_permiso p ON p.codigo = 'turnos.reabrir'
WHERE r.codigo = 'ADMIN'
ON CONFLICT (id_rol, id_permiso) DO NOTHING;

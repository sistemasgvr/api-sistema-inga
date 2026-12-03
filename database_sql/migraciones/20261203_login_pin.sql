-- Ingreso por PIN (sin correo).
-- Reejecutable.
-- SIN SUBIR A PRODUCCION
-- REJECUTAR PARA LIMPIAR PIN_HASH DE USUARIOS QUE YA TENÍAN PIN GUARDADO CON BCRYPT ($2...).
UPDATE auth_usuario
SET pin_hash = NULL
WHERE pin_hash LIKE '$2%';

CREATE UNIQUE INDEX IF NOT EXISTS uq_auth_usuario_pin_hash
    ON auth_usuario (pin_hash)
    WHERE pin_hash IS NOT NULL;

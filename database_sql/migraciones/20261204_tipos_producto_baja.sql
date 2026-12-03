-- Baja lógica de tipos de producto.
--
-- Un tipo que solo usan productos dados de baja ya no se borra físicamente (la FK
-- de pro_producto lo impide): pasa a estado 0. Para que su nombre quede libre y
-- se pueda crear o renombrar otro tipo igual, la unicidad del nombre se limita a
-- los tipos activos.
--
-- Reejecutable.
DROP INDEX IF EXISTS ux_pro_tipo_producto_nombre;
CREATE UNIQUE INDEX IF NOT EXISTS ux_pro_tipo_producto_nombre
    ON pro_tipo_producto (lower(trim(nombre)))
    WHERE estado = 1;

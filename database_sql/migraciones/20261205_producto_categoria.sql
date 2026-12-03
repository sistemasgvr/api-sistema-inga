-- Subcategoría opcional en productos.
--
-- Hasta ahora la categoría de un producto se deducía de su subcategoría, por eso
-- esta era obligatoria. El producto guarda ahora su propia categoría
-- (id_categoria, obligatoria) y la subcategoría pasa a ser opcional; si la tiene,
-- las funciones de producto validan que pertenezca a esa categoría.
--
-- Reejecutable.
ALTER TABLE pro_producto ADD COLUMN IF NOT EXISTS id_categoria BIGINT;

-- Productos existentes: la categoría de su subcategoría.
UPDATE pro_producto p
SET id_categoria = sc.id_categoria
FROM pro_subcategoria sc
WHERE sc.id = p.id_subcategoria
  AND p.id_categoria IS NULL;

DO $mig$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pro_producto WHERE id_categoria IS NULL) THEN
        ALTER TABLE pro_producto ALTER COLUMN id_categoria SET NOT NULL;
    END IF;
END $mig$;

DO $mig$ BEGIN
    ALTER TABLE pro_producto
        ADD CONSTRAINT fk_producto_categoria FOREIGN KEY (id_categoria) REFERENCES pro_categoria (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;

ALTER TABLE pro_producto ALTER COLUMN id_subcategoria DROP NOT NULL;

CREATE INDEX IF NOT EXISTS ix_pro_producto_categoria ON pro_producto (id_categoria);

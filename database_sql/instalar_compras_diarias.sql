-- Compras por comprobante: migración de gastos diarios y funciones nuevas.
-- Ejecutar con psql desde esta carpeta. Todo en una transacción: si la
-- verificación final encuentra una diferencia, no se aplica nada.
\set ON_ERROR_STOP on
BEGIN;
\ir migraciones/12_gdo_compras_inventario.sql
\ir migraciones/20261207_gdo_compras_por_comprobante.sql
\ir migraciones/20261207_gdo_compras_verificar.sql
COMMIT;

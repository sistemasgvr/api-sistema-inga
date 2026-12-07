-- Turno "En corrección": reabrir un turno cerrado para registrar una compra
-- olvidada, ajustar el arqueo y volver a cerrarlo.
-- Ejecutar con psql desde esta carpeta, después de instalar_compras_diarias.sql.
-- Todo en una transacción. Se puede volver a ejecutar.
\set ON_ERROR_STOP on
BEGIN;
\ir migraciones/20261208_caj_turno_en_correccion.sql
\ir funciones/caja/turnos/caj_reabrir_turno.sql
\ir funciones/caja/turnos/caj_listar_reaperturas_turno.sql
COMMIT;

INSERT INTO public.auth_permiso (codigo, nombre, descripcion, modulo, estado) VALUES
('bancos.listar',      'Consultar cuentas bancarias',  'Permite ver las cuentas, sus saldos y sus movimientos', 'Cuentas Bancarias', 1),
('bancos.administrar', 'Administrar cuentas bancarias', 'Permite crear, editar y desactivar cuentas, vincular medios de pago y cambiar la comisión', 'Cuentas Bancarias', 1),
('bancos.mover',       'Registrar abonos y retiros',   'Permite registrar y anular abonos y retiros manuales', 'Cuentas Bancarias', 1)

ON CONFLICT (codigo) DO UPDATE
SET
  nombre = EXCLUDED.nombre,
  descripcion = EXCLUDED.descripcion,
  modulo = EXCLUDED.modulo,
  estado = EXCLUDED.estado;

-- Los tiene el rol de administración. Si alguien los quitó a mano, volver a ejecutar no los devuelve.
INSERT INTO public.auth_rol_permiso (id_rol, id_permiso, estado)
SELECT r.id, p.id, 1
FROM public.auth_rol r
JOIN public.auth_permiso p ON p.codigo IN ('bancos.listar', 'bancos.administrar', 'bancos.mover')
WHERE r.codigo = 'ADMIN'
ON CONFLICT (id_rol, id_permiso) DO NOTHING;

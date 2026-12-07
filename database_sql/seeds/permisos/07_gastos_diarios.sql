INSERT INTO public.auth_permiso (codigo, nombre, descripcion, modulo, estado) VALUES
('gdo.listar',             'Consultar gastos diarios',  'Permite ver la lista de insumos, el historial de días y el cuadre diario', 'Gastos Diarios', 1),
('gdo.registrar',          'Registrar compra del día',  'Permite registrar compras del día con sus ítems y crear insumos al vuelo', 'Gastos Diarios', 1),
('gdo.anular',             'Anular compra',             'Permite anular una compra completa y revertir su stock y deuda', 'Gastos Diarios', 1),
('gdo.insumos.gestionar',  'Gestionar lista de insumos', 'Permite editar y dar de baja insumos de la lista maestra', 'Gastos Diarios', 1)

ON CONFLICT (codigo) DO UPDATE
SET
  nombre = EXCLUDED.nombre,
  descripcion = EXCLUDED.descripcion,
  modulo = EXCLUDED.modulo,
  estado = EXCLUDED.estado;

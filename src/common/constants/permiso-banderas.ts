/**
 * Banderas de permiso. El nombre en BD (auth_permisos.nombre) debe coincidir con el valor.
 */
export const PermisoBanderas = {
  PEDIDOS_VER: 'pedidos.ver',
  PEDIDOS_ABRIR: 'pedidos.abrir',
  PEDIDOS_EDITAR: 'pedidos.editar',
  PEDIDOS_COMANDAR: 'pedidos.comandar',
  PEDIDOS_ESTADO: 'pedidos.estado',
  // Cobrar, cobrar a crédito y cerrar el pedido. Va aparte de pedidos.estado
  // para que el mozo pueda pedir la precuenta sin poder cobrar.
  PEDIDOS_COBRAR: 'pedidos.cobrar',
  PEDIDOS_ANULAR: 'pedidos.anular',
  AMBIENTES_LISTAR: 'ambientes.listar',
  AMBIENTES_GESTIONAR: 'ambientes.gestionar',
  USUARIOS_LISTAR: 'usuarios.listar',
  USUARIOS_VER: 'usuarios.ver',
  USUARIOS_CREAR: 'usuarios.crear',
  USUARIOS_EDITAR: 'usuarios.editar',
  USUARIOS_ELIMINAR: 'usuarios.eliminar',
  USUARIOS_ACTIVAR: 'usuarios.activar',

  ROLES_LISTAR: 'roles.listar',
  ROLES_VER: 'roles.ver',
  ROLES_CREAR: 'roles.crear',
  ROLES_ACTIVAR: 'roles.activar',
  ROLES_EDITAR: 'roles.editar',
  ROLES_ELIMINAR: 'roles.eliminar',

  CATEGORIAS_LISTAR: 'categorias.listar',
  CATEGORIAS_VER: 'categorias.ver',
  CATEGORIAS_CREAR: 'categorias.crear',
  CATEGORIAS_EDITAR: 'categorias.editar',
  CATEGORIAS_ELIMINAR: 'categorias.eliminar',
  CATEGORIAS_ACTIVAR: 'categorias.activar',

  SUBCATEGORIAS_LISTAR: 'subcategorias.listar',
  SUBCATEGORIAS_VER: 'subcategorias.ver',
  SUBCATEGORIAS_CREAR: 'subcategorias.crear',
  SUBCATEGORIAS_EDITAR: 'subcategorias.editar',
  SUBCATEGORIAS_ELIMINAR: 'subcategorias.eliminar',
  SUBCATEGORIAS_ACTIVAR: 'subcategorias.activar',

  PRODUCTOS_LISTAR: 'productos.listar',
  PRODUCTOS_VER: 'productos.ver',
  PRODUCTOS_CREAR: 'productos.crear',
  PRODUCTOS_EDITAR: 'productos.editar',
  PRODUCTOS_ELIMINAR: 'productos.eliminar',
  PRODUCTOS_ACTIVAR: 'productos.activar',

  ALMACENES_LISTAR: 'almacenes.listar',
  ALMACENES_VER: 'almacenes.ver',
  ALMACENES_CREAR: 'almacenes.crear',
  ALMACENES_EDITAR: 'almacenes.editar',
  ALMACENES_ACTIVAR: 'almacenes.activar',
  ALMACENES_ELIMINAR: 'almacenes.eliminar',

  ESTACIONES_LISTAR: 'estaciones.listar',
  ESTACIONES_VER: 'estaciones.ver',
  ESTACIONES_CREAR: 'estaciones.crear',
  ESTACIONES_EDITAR: 'estaciones.editar',
  ESTACIONES_ACTIVAR: 'estaciones.activar',
  ESTACIONES_ELIMINAR: 'estaciones.eliminar',

  SUCURSALES_LISTAR: 'sucursales.listar',
  SUCURSALES_VER: 'sucursales.ver',
  SUCURSALES_CREAR: 'sucursales.crear',
  SUCURSALES_EDITAR: 'sucursales.editar',
  SUCURSALES_ELIMINAR: 'sucursales.eliminar',
  SUCURSALES_ACTIVAR: 'sucursales.activar',

  // SUNAT: la pantalla está en desarrollo; el front ya los usa en el menú.
  SUNAT_LISTAR: 'sunat.listar',
  SUNAT_VER: 'sunat.ver',
  SUNAT_CREAR: 'sunat.crear',
  SUNAT_EDITAR: 'sunat.editar',
  SUNAT_ELIMINAR: 'sunat.eliminar',
  SUNAT_ACTIVAR: 'sunat.activar',

  // Datos de la empresa que salen en los tickets (Configuración → Empresa).
  EMPRESA_VER: 'empresa.ver',
  EMPRESA_EDITAR: 'empresa.editar',

  PERSONAS_LISTAR: 'personas.listar',
  PERSONAS_VER: 'personas.ver',
  PERSONAS_CREAR: 'personas.crear',
  PERSONAS_EDITAR: 'personas.editar',
  PERSONAS_ELIMINAR: 'personas.eliminar',
  PERSONAS_ACTIVAR: 'personas.activar',

  CONVENIOS_LISTAR: 'convenios.listar',
  CONVENIOS_VER: 'convenios.ver',
  CONVENIOS_CREAR: 'convenios.crear',
  CONVENIOS_EDITAR: 'convenios.editar',
  CONVENIOS_ELIMINAR: 'convenios.eliminar',
  CONVENIOS_ACTIVAR: 'convenios.activar',

  CAJAS_LISTAR: 'cajas.listar',
  CAJAS_VER: 'cajas.ver',
  CAJAS_CREAR: 'cajas.crear',
  CAJAS_EDITAR: 'cajas.editar',
  CAJAS_ELIMINAR: 'cajas.eliminar',
  CAJAS_ACTIVAR: 'cajas.activar',

  TURNOS_LISTAR: 'turnos.listar',
  TURNOS_VER: 'turnos.ver',
  TURNOS_ABRIR: 'turnos.abrir',
  TURNOS_CERRAR: 'turnos.cerrar',
  TURNOS_MOVIMIENTOS: 'turnos.movimientos',
  TURNOS_ARQUEO: 'turnos.arqueo',
  TURNOS_REABRIR: 'turnos.reabrir',

  // Planilla (M17).
  TRABAJADORES_LISTAR: 'trabajadores.listar',
  TRABAJADORES_VER: 'trabajadores.ver',
  TRABAJADORES_CREAR: 'trabajadores.crear',
  TRABAJADORES_EDITAR: 'trabajadores.editar',
  TRABAJADORES_ELIMINAR: 'trabajadores.eliminar',
  TRABAJADORES_ACTIVAR: 'trabajadores.activar',

  // Separo los pagos del mantenimiento de trabajadores: el sueldo de cada
  // persona es información sensible, así que alguien puede necesitar
  // administrar el personal sin poder ver ni registrar los montos pagados.
  PLANILLA_PAGOS_LISTAR: 'planilla.pagos.listar',
  PLANILLA_PAGOS_REGISTRAR: 'planilla.pagos.registrar',
  PLANILLA_PAGOS_ANULAR: 'planilla.pagos.anular',

  // Gastos administrativos (M16).
  //
  // Las categorías son configuración: se tocan una vez y quedan. Por eso
  // agrupo su mantenimiento en un solo permiso en vez de abrir uno por acción,
  // que sería ruido en la matriz de roles.
  GASTOS_CATEGORIAS_LISTAR: 'gastos.categorias.listar',
  GASTOS_CATEGORIAS_GESTIONAR: 'gastos.categorias.gestionar',

  GASTOS_LISTAR: 'gastos.listar',
  GASTOS_REGISTRAR: 'gastos.registrar',
  GASTOS_ANULAR: 'gastos.anular',

  // Cuentas por pagar a proveedores (M15).
  //
  // Separo el cargo del abono porque son operaciones de distinto peso: el
  // cargo lo generará M14 de forma automática, mientras que el abono mueve
  // dinero real y suele hacerlo el administrador. El ajuste va aparte porque
  // reescribe el saldo a mano y debería estar reservado a pocas personas.
  CXP_LISTAR: 'cxp.listar',
  CXP_REGISTRAR_CARGO: 'cxp.cargo',
  CXP_REGISTRAR_ABONO: 'cxp.abono',
  CXP_AJUSTAR: 'cxp.ajustar',

  // Cuentas por cobrar al consorcio (M13).
  //
  // Mismo criterio que en CxP: el consumo lo generara M12 automaticamente al
  // cobrar un pedido a credito, asi que el cajero lo necesita; el abono lo
  // registra el administrador cuando la empresa paga; y el ajuste, que
  // reescribe el saldo a mano, queda para pocas personas.
  //
  // `cxc.ajustar` cubre tambien anular un movimiento, porque anular y ajustar
  // son la misma decision vista de dos formas: corregir un saldo ya escrito.
  CXC_LISTAR: 'cxc.listar',
  CXC_REGISTRAR_CONSUMO: 'cxc.consumo',
  CXC_REGISTRAR_ABONO: 'cxc.abono',
  CXC_AJUSTAR: 'cxc.ajustar',

  // Cuentas bancarias: `bancos.mover` es el abono o retiro manual.
  BANCOS_LISTAR: 'bancos.listar',
  BANCOS_ADMINISTRAR: 'bancos.administrar',
  BANCOS_MOVER: 'bancos.mover',

  // Gastos diarios operativos (M14).
  //
  // `gdo.registrar` cubre también crear un insumo, porque el alcance pide que
  // el cajero pueda crearlo "al vuelo" desde el mismo formulario. Separarlo
  // haría que quien registra compras no pueda agregar lo que falta, que es
  // justo el caso que el cliente quería evitar.
  // El mantenimiento de la lista maestra (editar, dar de baja) sí va aparte.
  GDO_LISTAR: 'gdo.listar',
  GDO_REGISTRAR: 'gdo.registrar',
  GDO_ANULAR: 'gdo.anular',
  GDO_INSUMOS_GESTIONAR: 'gdo.insumos.gestionar',
  INVENTARIO_VER: 'inventario.ver',
  INVENTARIO_GESTIONAR: 'inventario.gestionar',
  PRODUCCION_PREPARAR: 'produccion.preparar',
  PEDIDOS_ENTREGAR: 'pedidos.entregar',

  // Ventas (pedidos cobrados). Cambiar el pago y reemitir van aparte porque
  // pueden tocar cajas ya cerradas.
  VENTAS_LISTAR: 'ventas.listar',
  VENTAS_REIMPRIMIR: 'ventas.reimprimir',
  VENTAS_CAMBIAR_PAGO: 'ventas.cambiar_pago',
  VENTAS_REEMITIR: 'ventas.reemitir',

  // Dashboard y reportería. Un permiso por reporte porque mezclan datos
  // sensibles distintos: quien ve la caja no tiene por qué ver la planilla.
  // `reportes.general` y `dashboard.ver` muestran la rentabilidad completa.
  DASHBOARD_VER: 'dashboard.ver',
  REPORTES_VENTAS: 'reportes.ventas',
  REPORTES_GASTOS: 'reportes.gastos',
  REPORTES_CAJA: 'reportes.caja',
  REPORTES_CUENTAS: 'reportes.cuentas',
  REPORTES_PLANILLA: 'reportes.planilla',
  REPORTES_INVENTARIO: 'reportes.inventario',
  REPORTES_GENERAL: 'reportes.general',
} as const;

export type PermisoBandera =
  (typeof PermisoBanderas)[keyof typeof PermisoBanderas];

export const TODAS_LAS_BANDERAS: PermisoBandera[] =
  Object.values(PermisoBanderas);

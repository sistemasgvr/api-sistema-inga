import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseIntPipe,
  Patch,
  Post,
  Query,
} from '@nestjs/common';
import { ApiNotFoundResponse, ApiOperation, ApiTags } from '@nestjs/swagger';
import { PermisoBanderas } from '../../../common/constants/permiso-banderas';
import { Permisos } from '../../../common/decorators/permisos.decorator';
import { ApiErrorResponseDto } from '../../../common/dto/api-response.dto';
import {
  AnularCompraDto,
  CreateInsumoDto,
  FiltroComprasDto,
  FiltroDiasDto,
  FiltroInsumosDto,
  FiltroProductosInventarioDto,
  FiltroReporteDiaDto,
  FiltroTurnosCandidatosDto,
  RegistrarCompraDto,
  UpdateInsumoDto,
} from '../dto/gastos-diarios.dto';
import { GastosDiariosLogic } from '../logic/gastos-diarios.logic';
import { UsuarioAuditoria } from '../../../common/decorators/usuario-auditoria.decorator';
import {
  EmpresaSesion,
  SucursalSesion,
} from '../../../common/decorators/sesion-empresa.decorator';

@ApiTags('Gastos Diarios Operativos')
@Controller('gastos-diarios')
export class GastosDiariosController {
  constructor(private readonly logic: GastosDiariosLogic) {}

  /* -------------------------------- Insumos -------------------------------- */

  @Get('insumos')
  @Permisos(PermisoBanderas.GDO_LISTAR)
  @ApiOperation({
    summary: 'Lista maestra de insumos, agrupada por categoría y sin paginar',
  })
  listarInsumos(
    @Query() filtros: FiltroInsumosDto,
    @EmpresaSesion() idEmpresa: number | null,
  ) {
    return this.logic.listarInsumos(filtros, idEmpresa);
  }

  @Get('productos-inventario')
  @Permisos(PermisoBanderas.GDO_LISTAR)
  @ApiOperation({
    summary:
      'Productos del inventario que se compran (incluye los que están en stock cero), ' +
      'con su stock por almacén, y los almacenes activos',
  })
  listarProductosInventario(
    @Query() filtros: FiltroProductosInventarioDto,
    @SucursalSesion() idSucursal: number,
  ) {
    return this.logic.listarProductosInventario(
      Object.assign(filtros, { id_sucursal: idSucursal }),
    );
  }

  @Get('insumos/:id')
  @Permisos(PermisoBanderas.GDO_LISTAR)
  @ApiOperation({ summary: 'Obtener insumo por ID' })
  @ApiNotFoundResponse({ type: () => ApiErrorResponseDto })
  obtenerInsumo(
    @Param('id', ParseIntPipe) id: number,
    @EmpresaSesion() idEmpresa: number | null,
  ) {
    return this.logic.obtenerInsumo(id, idEmpresa);
  }

  @Post('insumos')
  @Permisos(PermisoBanderas.GDO_REGISTRAR)
  @ApiOperation({
    summary:
      'Crear insumo. Lo usa también el registro rápido para crear "al vuelo" lo que no está en la lista.',
  })
  crearInsumo(
    @Body() dto: CreateInsumoDto,
    @UsuarioAuditoria() idUsuarioAuditoria: number,
    @EmpresaSesion() idEmpresa: number | null,
  ) {
    return this.logic.crearInsumo({ ...dto, idUsuarioAuditoria }, idEmpresa);
  }

  @Patch('insumos/:id')
  @Permisos(PermisoBanderas.GDO_INSUMOS_GESTIONAR)
  @ApiOperation({ summary: 'Actualizar insumo de la lista maestra' })
  @ApiNotFoundResponse({ type: () => ApiErrorResponseDto })
  actualizarInsumo(
    @Param('id', ParseIntPipe) id: number,
    @Body() dto: UpdateInsumoDto,
    @UsuarioAuditoria() idUsuarioAuditoria: number,
    @EmpresaSesion() idEmpresa: number | null,
  ) {
    return this.logic.actualizarInsumo(
      id,
      { ...dto, idUsuarioAuditoria },
      idEmpresa,
    );
  }

  @Delete('insumos/:id')
  @Permisos(PermisoBanderas.GDO_INSUMOS_GESTIONAR)
  @ApiOperation({
    summary: 'Dar de baja o reactivar un insumo (alterna el estado)',
  })
  @ApiNotFoundResponse({ type: () => ApiErrorResponseDto })
  toggleInsumo(
    @Param('id', ParseIntPipe) id: number,
    @UsuarioAuditoria() idUsuarioAuditoria: number,
    @EmpresaSesion() idEmpresa: number | null,
  ) {
    return this.logic.toggleInsumo(id, idUsuarioAuditoria, idEmpresa);
  }

  /* ------------------------------ Gasto del día ---------------------------- */

  @Get('dias')
  @Permisos(PermisoBanderas.GDO_LISTAR)
  @ApiOperation({
    summary: 'Historial de días con gasto, con totales por forma de pago',
  })
  listarDias(
    @Query() filtros: FiltroDiasDto,
    @EmpresaSesion() idEmpresa: number | null,
    @SucursalSesion() idSucursal: number,
  ) {
    return this.logic.listarDias(filtros, idEmpresa, idSucursal);
  }

  // Va antes de 'dias/:id' porque Nest resuelve las rutas en orden de
  // declaración: si ':id' fuera primero, capturaría la palabra "reporte".
  @Get('dias/reporte')
  @Permisos(PermisoBanderas.GDO_LISTAR)
  @ApiOperation({
    summary:
      'Cuadre del día: totales por forma de pago, desglose por categoría y por proveedor a crédito',
  })
  reporteDia(
    @Query() filtros: FiltroReporteDiaDto,
    @SucursalSesion() idSucursal: number,
  ) {
    return this.logic.reporteDia(
      Object.assign(filtros, { id_sucursal: idSucursal }),
    );
  }

  /* -------------------------------- Compras -------------------------------- */

  @Post('compras')
  @Permisos(PermisoBanderas.GDO_REGISTRAR)
  @ApiOperation({
    summary:
      'Registrar una compra (comprobante con sus ítems). Productos ingresan stock; ' +
      'a crédito genera la deuda en CxP; en efectivo sale del cajón del turno.',
  })
  registrarCompra(
    @Body() dto: RegistrarCompraDto,
    @UsuarioAuditoria() idUsuarioAuditoria: number,
    @SucursalSesion() idSucursal: number,
  ) {
    return this.logic.registrarCompra(
      { ...dto, idUsuarioAuditoria },
      idSucursal,
    );
  }

  @Get('compras')
  @Permisos(PermisoBanderas.GDO_LISTAR)
  @ApiOperation({
    summary:
      'Compras vigentes de una fecha, con sus ítems y los totales del día',
  })
  listarCompras(
    @Query() filtros: FiltroComprasDto,
    @EmpresaSesion() idEmpresa: number | null,
    @SucursalSesion() idSucursal: number,
  ) {
    return this.logic.listarCompras(filtros.fecha, idSucursal, idEmpresa);
  }

  // Va antes de 'compras/:id': Nest resuelve las rutas en orden de declaración.
  @Get('compras/turnos-candidatos')
  @Permisos(PermisoBanderas.GDO_REGISTRAR)
  @ApiOperation({
    summary:
      'Turnos de caja que pueden recibir una compra con esa fecha (uno preseleccionado)',
  })
  turnosCandidatos(
    @Query() filtros: FiltroTurnosCandidatosDto,
    @UsuarioAuditoria() idUsuarioAuditoria: number,
    @SucursalSesion() idSucursal: number,
  ) {
    return this.logic.turnosCandidatos(
      filtros.fecha,
      idSucursal,
      idUsuarioAuditoria ?? null,
    );
  }

  @Get('compras/:id')
  @Permisos(PermisoBanderas.GDO_LISTAR)
  @ApiOperation({ summary: 'Obtener una compra con sus ítems' })
  @ApiNotFoundResponse({ type: () => ApiErrorResponseDto })
  obtenerCompra(
    @Param('id', ParseIntPipe) id: number,
    @EmpresaSesion() idEmpresa: number | null,
    @SucursalSesion() idSucursal: number,
  ) {
    return this.logic.obtenerCompra(id, idEmpresa, idSucursal);
  }

  @Delete('compras/:id')
  @Permisos(PermisoBanderas.GDO_ANULAR)
  @ApiOperation({
    summary:
      'Anular una compra completa: revierte stock y deuda. En efectivo exige su turno abierto o en corrección.',
  })
  @ApiNotFoundResponse({ type: () => ApiErrorResponseDto })
  anularCompra(
    @Param('id', ParseIntPipe) id: number,
    @Body() dto: AnularCompraDto,
    @UsuarioAuditoria() idUsuarioAuditoria: number,
    @SucursalSesion() idSucursal: number,
  ) {
    return this.logic.anularCompra(
      id,
      dto.motivo,
      idUsuarioAuditoria,
      idSucursal,
    );
  }
}

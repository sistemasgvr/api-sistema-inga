import { Injectable } from '@nestjs/common';
import {
  AuthDeleteResult,
  AuthListResult,
  AuthSingleResult,
} from '../../../common/interfaces/auth-db.interface';
import { DatabaseService } from '../../../database/database.service';
import {
  CreateInsumoDto,
  FiltroDiasDto,
  FiltroInsumosDto,
  FiltroProductosInventarioDto,
  FiltroReporteDiaDto,
  InsumoEstadoFiltro,
  RegistrarCompraDto,
  UpdateInsumoDto,
} from '../dto/gastos-diarios.dto';

@Injectable()
export class GastosDiariosModel {
  constructor(private readonly db: DatabaseService) {}

  private resolveEstadoFiltro(estado?: InsumoEstadoFiltro): number | null {
    if (estado === 'inactivos') return 0;
    if (estado === 'todos') return null;
    return 1;
  }

  /* -------------------------------- Insumos -------------------------------- */

  listarInsumos(filtros: FiltroInsumosDto, idEmpresa?: number | null) {
    return this.db.callFunctionJson<{ registros: unknown[]; resumen: unknown }>(
      'gdo_listar_insumos',
      [
        filtros.buscar ?? '',
        filtros.id_categoria ?? null,
        this.resolveEstadoFiltro(filtros.estado),
        idEmpresa ?? null,
      ],
    );
  }

  obtenerInsumo(id: number, idEmpresa?: number | null) {
    return this.db.callFunctionJson<AuthSingleResult>('gdo_obtener_insumo', [
      id,
      idEmpresa ?? null,
    ]);
  }

  crearInsumo(dto: CreateInsumoDto, idEmpresa?: number | null) {
    return this.db.callFunctionJson<AuthSingleResult>('gdo_crear_insumo', [
      dto.id_categoria,
      dto.nombre,
      dto.precio_referencial ?? 0,
      dto.id_proveedor_habitual ?? null,
      dto.idUsuarioAuditoria ?? null,
      idEmpresa ?? null,
    ]);
  }

  actualizarInsumo(
    id: number,
    dto: UpdateInsumoDto,
    idEmpresa?: number | null,
  ) {
    return this.db.callFunctionJson<AuthSingleResult>('gdo_actualizar_insumo', [
      id,
      dto.id_categoria ?? null,
      dto.nombre ?? null,
      dto.precio_referencial ?? null,
      dto.id_proveedor_habitual ?? null,
      dto.quitar_proveedor ?? false,
      dto.idUsuarioAuditoria ?? null,
      idEmpresa ?? null,
    ]);
  }

  toggleInsumo(
    id: number,
    idUsuarioAuditoria?: number,
    idEmpresa?: number | null,
  ) {
    return this.db.callFunctionJson<AuthDeleteResult>('gdo_toggle_insumo', [
      id,
      idUsuarioAuditoria ?? null,
      idEmpresa ?? null,
    ]);
  }

  /* ------------------------------ Gasto del día ---------------------------- */

  listarDias(
    filtros: FiltroDiasDto,
    idEmpresa: number | null,
    idSucursal: number,
  ) {
    return this.db.callFunctionJson<AuthListResult>('gdo_listar_dias', [
      filtros.limite ?? 10,
      filtros.offset ?? 0,
      filtros.anio ?? null,
      filtros.mes ?? null,
      filtros.fecha_desde ?? null,
      filtros.fecha_hasta ?? null,
      idEmpresa,
      idSucursal,
    ]);
  }

  listarProductosInventario(filtros: FiltroProductosInventarioDto) {
    return this.db.callFunctionJson<{
      productos: unknown[];
      almacenes: unknown[];
    }>('gdo_listar_productos_inventario', [
      filtros.buscar ?? '',
      filtros.id_sucursal ?? null,
    ]);
  }

  /* -------------------------------- Compras -------------------------------- */

  registrarCompra(dto: RegistrarCompraDto, idSucursal: number) {
    const { idUsuarioAuditoria, items, ...cabecera } = dto;
    return this.db.callFunctionJson<AuthSingleResult>('gdo_registrar_compra', [
      JSON.stringify(cabecera),
      JSON.stringify(items),
      idUsuarioAuditoria ?? null,
      idSucursal,
    ]);
  }

  listarCompras(fecha: string, idSucursal: number, idEmpresa: number | null) {
    return this.db.callFunctionJson<AuthSingleResult>('gdo_listar_compras', [
      fecha,
      idSucursal,
      idEmpresa,
    ]);
  }

  turnosCandidatos(
    fecha: string,
    idSucursal: number,
    idUsuario: number | null,
  ) {
    return this.db.callFunctionJson<{ registros: unknown[] }>(
      'gdo_turnos_candidatos',
      [fecha, idSucursal, idUsuario],
    );
  }

  obtenerCompra(id: number, idEmpresa: number | null, idSucursal: number) {
    return this.db.callFunctionJson<AuthSingleResult>('gdo_obtener_compra', [
      id,
      idEmpresa,
      idSucursal,
    ]);
  }

  anularCompra(
    id: number,
    motivo: string | undefined,
    idUsuarioAuditoria: number | undefined,
    idSucursal: number,
  ) {
    return this.db.callFunctionJson<AuthSingleResult>('gdo_anular_compra', [
      id,
      motivo ?? null,
      idUsuarioAuditoria ?? null,
      idSucursal,
    ]);
  }

  reporteDia(filtros: FiltroReporteDiaDto) {
    return this.db.callFunctionJson<AuthSingleResult>('gdo_reporte_dia', [
      filtros.fecha_gasto ?? null,
      filtros.id_sucursal ?? null,
    ]);
  }
}

import { Injectable, NotFoundException } from '@nestjs/common';
import {
  mapDeleteResult,
  mapListResult,
  mapSingleResult,
} from '../../../common/helpers/auth-response.helper';
import {
  CreateInsumoDto,
  FiltroDiasDto,
  FiltroInsumosDto,
  FiltroProductosInventarioDto,
  FiltroReporteDiaDto,
  RegistrarCompraDto,
  UpdateInsumoDto,
} from '../dto/gastos-diarios.dto';
import { GastosDiariosModel } from '../models/gastos-diarios.model';
import { NotificacionesLogic } from '../../notificaciones/logic/notificaciones.logic';
import { RutasNotificacion } from '../../notificaciones/constants/rutas-notificacion';

@Injectable()
export class GastosDiariosLogic {
  constructor(
    private readonly model: GastosDiariosModel,
    private readonly notificaciones: NotificacionesLogic,
  ) {}

  /* -------------------------------- Insumos -------------------------------- */

  async listarInsumos(filtros: FiltroInsumosDto, idEmpresa?: number | null) {
    return await this.model.listarInsumos(filtros, idEmpresa);
  }

  async listarProductosInventario(filtros: FiltroProductosInventarioDto) {
    return await this.model.listarProductosInventario(filtros);
  }

  async obtenerInsumo(id: number, idEmpresa?: number | null) {
    const result = await this.model.obtenerInsumo(id, idEmpresa);
    return mapSingleResult(result, `Insumo con ID ${id} no encontrado`);
  }

  async crearInsumo(dto: CreateInsumoDto, idEmpresa?: number | null) {
    const result = await this.model.crearInsumo(dto, idEmpresa);
    return mapSingleResult(result, 'No se pudo crear el insumo');
  }

  async actualizarInsumo(
    id: number,
    dto: UpdateInsumoDto,
    idEmpresa?: number | null,
  ) {
    const result = await this.model.actualizarInsumo(id, dto, idEmpresa);
    return mapSingleResult(result, `Insumo con ID ${id} no encontrado`);
  }

  async toggleInsumo(
    id: number,
    idUsuarioAuditoria?: number,
    idEmpresa?: number | null,
  ) {
    const result = await this.model.toggleInsumo(
      id,
      idUsuarioAuditoria,
      idEmpresa,
    );
    return mapDeleteResult(result, `Insumo con ID ${id} no encontrado`);
  }

  /* ------------------------------ Gasto del día ---------------------------- */

  async listarDias(
    filtros: FiltroDiasDto,
    idEmpresa: number | null,
    idSucursal: number,
  ) {
    const result = await this.model.listarDias(filtros, idEmpresa, idSucursal);
    return mapListResult(result, filtros);
  }

  /* -------------------------------- Compras -------------------------------- */

  async registrarCompra(dto: RegistrarCompraDto, idSucursal: number) {
    const result = await this.model.registrarCompra(dto, idSucursal);
    const registro = mapSingleResult(
      result,
      'No se pudo registrar la compra',
    ) as {
      id?: number;
      comprobante?: string;
      total?: number | string;
    };
    this.notificaciones
      .emitir({
        canal: 'gastos-diarios',
        titulo: 'Compra registrada',
        mensaje: `Se registró la compra ${registro.comprobante ?? ''} por S/ ${Number(registro.total ?? 0).toFixed(2)}.`,
        severidad: 'info',
        ruta: RutasNotificacion.gastosDiarios(),
        idReferencia: registro.id ?? null,
        idSucursal,
      })
      ?.catch(() => undefined);
    // Una compra con inventario mueve stock: la alerta de mínimo sale al instante.
    void this.notificaciones.despachar();
    return registro;
  }

  async listarCompras(
    fecha: string,
    idSucursal: number,
    idEmpresa: number | null,
  ) {
    const result = await this.model.listarCompras(fecha, idSucursal, idEmpresa);
    return mapSingleResult(result, 'No se pudieron listar las compras');
  }

  async turnosCandidatos(
    fecha: string,
    idSucursal: number,
    idUsuario: number | null,
  ) {
    const result = await this.model.turnosCandidatos(
      fecha,
      idSucursal,
      idUsuario,
    );
    return result?.registros ?? [];
  }

  async obtenerCompra(
    id: number,
    idEmpresa: number | null,
    idSucursal: number,
  ) {
    const result = await this.model.obtenerCompra(id, idEmpresa, idSucursal);
    return mapSingleResult(result, `Compra con ID ${id} no encontrada`);
  }

  async anularCompra(
    id: number,
    motivo: string | undefined,
    idUsuarioAuditoria: number | undefined,
    idSucursal: number,
  ) {
    const result = await this.model.anularCompra(
      id,
      motivo,
      idUsuarioAuditoria,
      idSucursal,
    );
    return mapSingleResult(result, `Compra con ID ${id} no encontrada`);
  }

  async reporteDia(filtros: FiltroReporteDiaDto) {
    const result = await this.model.reporteDia(filtros);

    if (!result?.registro) {
      throw new NotFoundException('No se pudo generar el reporte del día');
    }

    return result.registro;
  }
}

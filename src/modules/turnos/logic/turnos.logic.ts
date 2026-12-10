import {
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  mapDeleteResult,
  mapListResult,
  mapSingleResult,
} from '../../../common/helpers/auth-response.helper';
import {
  AbrirTurnoDto,
  CerrarTurnoDto,
  CreateMovimientoDto,
  ESTADO_TURNO,
  FiltroTurnosDto,
  GuardarArqueoDto,
  ReabrirTurnoDto,
} from '../dto/turnos.dto';
import { TurnosModel } from '../models/turnos.model';
import { NotificacionesLogic } from '../../notificaciones/logic/notificaciones.logic';
import { RutasNotificacion } from '../../notificaciones/constants/rutas-notificacion';

/** Código del rol administrador en auth_rol. */
export const CODIGO_ROL_ADMIN = 'ADMIN';

type UsuarioRoles = {
  es_super_admin?: boolean;
  roles?: { codigo: string }[] | null;
};

/** Administrador: superadministrador o con el rol ADMIN activo. */
export function esAdministrador(usuario: UsuarioRoles | null | undefined) {
  return Boolean(
    usuario?.es_super_admin ||
    usuario?.roles?.some((rol) => rol.codigo === CODIGO_ROL_ADMIN),
  );
}

export function mensajeCierreNoAutorizado(nombreCajero?: string | null) {
  const cajero = nombreCajero?.trim() || 'el cajero que la abrió';
  return `Solo ${cajero}, quien abrió esta caja, o un administrador puede cerrarla.`;
}

@Injectable()
export class TurnosLogic {
  constructor(
    private readonly turnosModel: TurnosModel,
    private readonly notificaciones: NotificacionesLogic,
  ) {}

  async listar(filtros: FiltroTurnosDto, idSucursal: number) {
    const result = await this.turnosModel.listar(filtros, idSucursal);
    return mapListResult(result, filtros);
  }

  async obtenerPorId(id: number, idSucursal: number) {
    const result = await this.turnosModel.obtenerPorId(id, idSucursal);
    return mapSingleResult(result, `Turno con ID ${id} no encontrado`);
  }

  /**
   * Devuelve el turno abierto del cajero, o `null` si no tiene ninguno.
   *
   * Acá NO uso `mapSingleResult` a propósito: ese helper lanza un 404 cuando no
   * hay registro, y en este caso "no tiene turno abierto" no es un error, es la
   * respuesta normal cuando el cajero recién llega. La pantalla necesita
   * distinguir las dos cosas para saber si muestra el panel del turno o el
   * formulario de apertura.
   */
  async obtenerAbiertoPorCajero(idCajero: number, idSucursal: number) {
    const result = await this.turnosModel.obtenerAbiertoPorCajero(
      idCajero,
      idSucursal,
    );
    return { registro: result?.registro ?? null };
  }

  /**
   * Turno contra el que se registran cobros, pagos y gastos: basta una caja
   * abierta, no hace falta que la haya abierto el usuario. Igual que arriba,
   * `null` no es un error: significa que no hay caja abierta.
   */
  async obtenerVigente(idUsuario: number, idSucursal: number) {
    const result = await this.turnosModel.obtenerVigente(idUsuario, idSucursal);
    return { registro: result?.registro ?? null };
  }

  async resumen(id: number, idSucursal: number) {
    const result = await this.turnosModel.resumen(id, idSucursal);

    if (!result?.registro) {
      throw new NotFoundException(`Turno con ID ${id} no encontrado`);
    }

    return result.registro;
  }

  async abrir(dto: AbrirTurnoDto, idSucursal: number) {
    const result = await this.turnosModel.abrir(
      dto.id_caja,
      dto.id_cajero,
      dto.monto_apertura ?? 0,
      dto.observacion ?? null,
      dto.idUsuarioAuditoria,
      idSucursal,
    );
    return mapSingleResult(result, 'No se pudo abrir el turno');
  }

  /**
   * Una caja abierta solo la cierra el cajero del turno o un administrador
   * (aunque no sea su turno). Lo mismo vale para el arqueo, que es parte del
   * cierre: si no, otro usuario podría pisar el conteo antes de recibir el 403.
   * Igual con un turno en corrección: su recierre y su nuevo arqueo.
   * Un turno ya cerrado pasa: la función SQL responde que ya fue cerrado.
   */
  private async validarCierre(
    idTurno: number,
    idUsuario: number | undefined,
    idSucursal: number,
  ) {
    const result = await this.turnosModel.obtenerPorId(idTurno, idSucursal);
    const turno = result?.registro as {
      id_cajero: number;
      nombre_cajero?: string | null;
      estado_turno: number;
    } | null;

    if (!turno) {
      throw new NotFoundException(`Turno con ID ${idTurno} no encontrado`);
    }

    if (
      Number(turno.estado_turno) === ESTADO_TURNO.CERRADO ||
      (idUsuario != null && Number(turno.id_cajero) === Number(idUsuario))
    ) {
      return;
    }

    const usuario =
      idUsuario != null
        ? (await this.turnosModel.obtenerUsuario(idUsuario))?.registro
        : null;

    if (!esAdministrador(usuario)) {
      throw new ForbiddenException(
        mensajeCierreNoAutorizado(turno.nombre_cajero),
      );
    }
  }

  async cerrar(id: number, dto: CerrarTurnoDto, idSucursal: number) {
    await this.validarCierre(id, dto.idUsuarioAuditoria, idSucursal);
    const result = await this.turnosModel.cerrar(id, dto, idSucursal);
    const registro = mapSingleResult(
      result,
      `Turno con ID ${id} no encontrado`,
    );
    const turno = registro as {
      nombre_caja?: string;
      nombre_cajero?: string;
      monto_diferencia?: number | string | null;
    };
    const caja = turno?.nombre_caja ?? 'un turno de caja';
    const diferencia = Number(turno?.monto_diferencia ?? 0);
    // Un descuadre se avisa como alerta; un cierre cuadrado, como información.
    this.notificaciones
      .emitir(
        diferencia !== 0
          ? {
              canal: 'caja',
              titulo:
                diferencia < 0
                  ? 'Faltante al cerrar caja'
                  : 'Sobrante al cerrar caja',
              mensaje: `${caja}: diferencia de S/ ${Math.abs(diferencia).toFixed(2)}${turno?.nombre_cajero ? ` (${turno.nombre_cajero})` : ''}.`,
              severidad: 'warning',
              ruta: RutasNotificacion.turno(id),
              idReferencia: id,
              idSucursal,
            }
          : {
              canal: 'caja',
              titulo: 'Turno cerrado',
              mensaje: `Se cerró ${caja} sin diferencias.`,
              severidad: 'info',
              ruta: RutasNotificacion.turno(id),
              idReferencia: id,
              idSucursal,
            },
      )
      ?.catch(() => undefined);
    return registro;
  }

  async registrarMovimiento(
    idTurno: number,
    dto: CreateMovimientoDto,
    idSucursal: number,
  ) {
    const result = await this.turnosModel.registrarMovimiento(
      idTurno,
      dto,
      idSucursal,
    );
    return mapSingleResult(result, 'No se pudo registrar el movimiento');
  }

  async listarMovimientos(idTurno: number, idSucursal: number) {
    return await this.turnosModel.listarMovimientos(idTurno, idSucursal);
  }

  async anularMovimiento(
    id: number,
    idUsuarioAuditoria: number | undefined,
    idSucursal: number,
  ) {
    const result = await this.turnosModel.anularMovimiento(
      id,
      idUsuarioAuditoria,
      idSucursal,
    );
    return mapDeleteResult(
      result,
      `Movimiento con ID ${id} no encontrado o ya anulado`,
    );
  }

  /**
   * Reabre un turno cerrado en "En corrección" para registrar una compra
   * olvidada de su fecha; después se ajusta el arqueo y se vuelve a cerrar.
   */
  async reabrir(id: number, dto: ReabrirTurnoDto, idSucursal: number) {
    const result = await this.turnosModel.reabrir(
      id,
      dto.motivo,
      dto.idUsuarioAuditoria,
      idSucursal,
    );
    return mapSingleResult(result, 'No se pudo reabrir el turno');
  }

  async listarReaperturas(idTurno: number, idSucursal: number) {
    const result = await this.turnosModel.listarReaperturas(
      idTurno,
      idSucursal,
    );
    return result?.registros ?? [];
  }

  async guardarArqueo(
    idTurno: number,
    dto: GuardarArqueoDto,
    idSucursal: number,
  ) {
    await this.validarCierre(idTurno, dto.idUsuarioAuditoria, idSucursal);
    const result = await this.turnosModel.guardarArqueo(
      idTurno,
      dto.detalle,
      dto.idUsuarioAuditoria,
      idSucursal,
    );
    return mapSingleResult(result, `Turno con ID ${idTurno} no encontrado`);
  }
}

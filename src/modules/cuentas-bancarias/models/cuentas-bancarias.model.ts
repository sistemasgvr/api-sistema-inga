import { Injectable } from '@nestjs/common';
import {
  AuthDeleteResult,
  AuthListResult,
  AuthSingleResult,
} from '../../../common/interfaces/auth-db.interface';
import { DatabaseService } from '../../../database/database.service';
import {
  CreateCuentaBancariaDto,
  CreateMovimientoBancarioDto,
  FiltroMovimientosBancariosDto,
} from '../dto/cuentas-bancarias.dto';

export type ListaCuentas = {
  registros: unknown[];
  total: number;
  medios_sin_cuenta: number[];
};

/** Solo traduce a las funciones `ban_*`; las reglas viven en la base. */
@Injectable()
export class CuentasBancariasModel {
  constructor(private readonly db: DatabaseService) {}

  listar(idEmpresa: number) {
    return this.db.callFunctionJson<ListaCuentas>('ban_listar_cuentas', [
      idEmpresa,
    ]);
  }

  obtener(id: number, idEmpresa: number) {
    return this.db.callFunctionJson<AuthSingleResult>('ban_obtener_cuenta', [
      id,
      idEmpresa,
    ]);
  }

  guardar(
    id: number | null,
    dto: CreateCuentaBancariaDto,
    idUsuario: number,
    idEmpresa: number,
  ) {
    return this.db.callFunctionJson<AuthSingleResult>('ban_guardar_cuenta', [
      id,
      JSON.stringify(dto),
      idUsuario,
      idEmpresa,
    ]);
  }

  desactivar(id: number, idUsuario: number, idEmpresa: number) {
    return this.db.callFunctionJson<AuthDeleteResult>('ban_desactivar_cuenta', [
      id,
      idUsuario,
      idEmpresa,
    ]);
  }

  listarMovimientos(
    id: number,
    filtros: FiltroMovimientosBancariosDto,
    idEmpresa: number,
  ) {
    return this.db.callFunctionJson<AuthListResult & { error?: string }>(
      'ban_listar_movimientos',
      [
        id,
        idEmpresa,
        filtros.limite ?? 10,
        filtros.offset ?? 0,
        filtros.fecha_desde ?? null,
        filtros.fecha_hasta ?? null,
        filtros.tipo_movimiento ?? null,
        filtros.medio_pago ?? null,
      ],
    );
  }

  registrarMovimiento(
    id: number,
    dto: CreateMovimientoBancarioDto,
    idUsuario: number,
    idEmpresa: number,
  ) {
    return this.db.callFunctionJson<AuthSingleResult>(
      'ban_registrar_movimiento_manual',
      [id, JSON.stringify(dto), idUsuario, idEmpresa],
    );
  }

  anularMovimiento(
    id: number,
    idMovimiento: number,
    idUsuario: number,
    idEmpresa: number,
  ) {
    return this.db.callFunctionJson<AuthDeleteResult>(
      'ban_anular_movimiento_manual',
      [id, idMovimiento, idUsuario, idEmpresa],
    );
  }
}

import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  mapDeleteResult,
  mapListResult,
  mapSingleResult,
} from '../../../common/helpers/auth-response.helper';
import {
  CreateCuentaBancariaDto,
  CreateMovimientoBancarioDto,
  FiltroMovimientosBancariosDto,
} from '../dto/cuentas-bancarias.dto';
import { CuentasBancariasModel } from '../models/cuentas-bancarias.model';

const NO_EXISTE = 'La cuenta bancaria no existe o está inactiva';

/** Las cuentas son de una empresa: sin ella en la sesión no se opera. */
function conEmpresa(idEmpresa: number | null): number {
  if (!idEmpresa) {
    throw new BadRequestException(
      'Elige una empresa para ver sus cuentas bancarias',
    );
  }
  return idEmpresa;
}

@Injectable()
export class CuentasBancariasLogic {
  constructor(private readonly model: CuentasBancariasModel) {}

  async listar(idEmpresa: number | null) {
    const { registros, medios_sin_cuenta } = await this.model.listar(
      conEmpresa(idEmpresa),
    );
    return { registros, medios_sin_cuenta };
  }

  async obtener(id: number, idEmpresa: number | null) {
    const result = await this.model.obtener(id, conEmpresa(idEmpresa));
    return mapSingleResult(result, NO_EXISTE);
  }

  async guardar(
    id: number | null,
    dto: CreateCuentaBancariaDto,
    idUsuario: number,
    idEmpresa: number | null,
  ) {
    const result = await this.model.guardar(
      id,
      dto,
      idUsuario,
      conEmpresa(idEmpresa),
    );
    return mapSingleResult(result, NO_EXISTE);
  }

  async desactivar(id: number, idUsuario: number, idEmpresa: number | null) {
    const result = await this.model.desactivar(
      id,
      idUsuario,
      conEmpresa(idEmpresa),
    );
    return mapDeleteResult(result, NO_EXISTE);
  }

  async listarMovimientos(
    id: number,
    filtros: FiltroMovimientosBancariosDto,
    idEmpresa: number | null,
  ) {
    const result = await this.model.listarMovimientos(
      id,
      filtros,
      conEmpresa(idEmpresa),
    );
    if (result.error) throw new NotFoundException(result.error);
    return mapListResult(result, filtros);
  }

  async registrarMovimiento(
    id: number,
    dto: CreateMovimientoBancarioDto,
    idUsuario: number,
    idEmpresa: number | null,
  ) {
    const result = await this.model.registrarMovimiento(
      id,
      dto,
      idUsuario,
      conEmpresa(idEmpresa),
    );
    return mapSingleResult(result);
  }

  async anularMovimiento(
    id: number,
    idMovimiento: number,
    idUsuario: number,
    idEmpresa: number | null,
  ) {
    const result = await this.model.anularMovimiento(
      id,
      idMovimiento,
      idUsuario,
      conEmpresa(idEmpresa),
    );
    return mapDeleteResult(result, 'El movimiento no existe');
  }
}

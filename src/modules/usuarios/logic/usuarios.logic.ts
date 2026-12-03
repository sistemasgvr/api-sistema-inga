import {
  Injectable,
  ConflictException,
  BadRequestException,
  InternalServerErrorException,
  NotFoundException,
} from '@nestjs/common';
import {
  mapActivateResult,
  mapDeleteResult,
  mapListResult,
  mapSingleResult,
} from '../../../common/helpers/auth-response.helper';
import { CreateUsuarioDto, UpdateUsuarioDto } from '../dto/usuarios.dto';
import { FiltroUsuarioDto } from '../dto/filtros-usuario.dto';
import { UsuariosModel } from '../models/usuarios.model';

@Injectable()
export class UsuariosLogic {
  constructor(private readonly usuariosModel: UsuariosModel) {}

  trabajadoresDisponibles(idEmpresa: number | null) {
    return this.usuariosModel.trabajadoresDisponibles(undefined, idEmpresa);
  }

  async trabajadorDisponible(id: number, idEmpresa: number | null) {
    const [trabajador] = await this.usuariosModel.trabajadoresDisponibles(
      id,
      idEmpresa,
    );
    if (!trabajador)
      throw new NotFoundException(
        'El trabajador ya tiene usuario, está inactivo o no tiene correo.',
      );
    return trabajador;
  }

  async listar(filtros: FiltroUsuarioDto, idEmpresa?: number | null) {
    const result = await this.usuariosModel.listar(filtros, idEmpresa);
    return mapListResult(result, filtros);
  }

  async obtenerPorId(id: number, idEmpresa?: number | null) {
    const result = await this.usuariosModel.obtenerPorId(id, idEmpresa);
    return mapSingleResult(result, `Usuario con ID ${id} no encontrado`);
  }

  async crear(dto: CreateUsuarioDto) {
    try {
      const passwordHash = await UsuariosModel.hashPassword(dto.password);
      const pinHash = dto.pin ? UsuariosModel.hashPin(dto.pin) : null;

      const result = await this.usuariosModel.crear(
        dto.username,
        dto.idTrabajador,
        passwordHash,
        pinHash,
        dto.rolesIds ?? [],
        dto.idUsuarioAuditoria,
        dto.sucursalesIds ?? null,
        dto.idSucursalPredeterminada ?? null,
      );
      return mapSingleResult(result, 'No se pudo crear el usuario');
    } catch (error: any) {
      this.handleDatabaseException(error);
    }
  }

  async actualizar(
    id: number,
    dto: UpdateUsuarioDto,
    idEmpresa?: number | null,
  ) {
    try {
      const passwordHash = dto.password
        ? await UsuariosModel.hashPassword(dto.password)
        : null;

      const pinHash = dto.pin ? UsuariosModel.hashPin(dto.pin) : null;

      const result = await this.usuariosModel.actualizar(
        id,
        dto.username ?? null,
        passwordHash,
        pinHash,
        dto.rolesIds ?? null,
        dto.idUsuarioAuditoria,
        dto.sucursalesIds ?? null,
        dto.idSucursalPredeterminada ?? null,
        idEmpresa,
      );
      return mapSingleResult(result, `Usuario con ID ${id} no encontrado`);
    } catch (error: any) {
      this.handleDatabaseException(error);
    }
  }

  async eliminar(
    id: number,
    idUsuarioAuditoria?: number,
    idEmpresa?: number | null,
  ) {
    try {
      const result = await this.usuariosModel.eliminar(
        id,
        idUsuarioAuditoria,
        idEmpresa,
      );
      return mapDeleteResult(
        result,
        `Usuario con ID ${id} no encontrado o ya desactivado`,
      );
    } catch (error: any) {
      this.handleDatabaseException(error);
    }
  }

  async activar(
    id: number,
    idUsuarioAuditoria?: number,
    idEmpresa?: number | null,
  ) {
    try {
      const result = await this.usuariosModel.activar(
        id,
        idUsuarioAuditoria,
        idEmpresa,
      );
      return mapActivateResult(
        result,
        `Usuario con ID ${id} no encontrado o ya activo`,
      );
    } catch (error: any) {
      this.handleDatabaseException(error);
    }
  }

  private handleDatabaseException(error: any): never {
    if (error?.status && typeof error.getStatus === 'function') {
      throw error;
    }

    const rawMessage = error?.message || '';

    // Dos altas simultáneas con el mismo PIN: la valida el índice único.
    if (
      error?.code === '23505' &&
      rawMessage.includes('uq_auth_usuario_pin_hash')
    ) {
      throw new ConflictException(
        'El PIN ya se encuentra registrado por otro usuario. Elija otro PIN.',
      );
    }

    if (error?.code === 'P0001' || rawMessage) {
      const cleanMessage = rawMessage.replace(/^error:\s*/i, '').trim();

      if (cleanMessage.toLowerCase().includes('ya se encuentra registrado')) {
        throw new ConflictException(cleanMessage);
      }

      throw new BadRequestException(
        cleanMessage || 'Error al procesar la solicitud',
      );
    }

    throw new InternalServerErrorException(
      'Error interno al procesar la solicitud',
    );
  }
}

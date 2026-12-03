import { Injectable, UnauthorizedException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService, JwtSignOptions } from '@nestjs/jwt';
import * as bcrypt from 'bcrypt';
import { randomUUID } from 'crypto';
import { AuthCloseResult } from '../../../common/interfaces/auth-db.interface';
import type { AuthenticatedUser } from '../../../common/interfaces/authenticated-user.interface';
import { mapSingleResult } from '../../../common/helpers/auth-response.helper';
import { LoginDto } from '../dto/login.dto';
import { LoginModel } from '../models/login.model';
import { huellaPin } from '../../../common/helpers/pin.helper';
import { LimiteIntentos } from './limite-intentos';

@Injectable()
export class LoginLogic {
  /** 5 PIN fallidos desde una IP la bloquean 5 minutos. */
  private readonly limitePin = new LimiteIntentos(5, 5 * 60_000);

  constructor(
    private readonly loginModel: LoginModel,
    private readonly jwtService: JwtService,
    private readonly configService: ConfigService,
  ) {}

  async login(dto: LoginDto) {
    const usuario = dto.pin
      ? await this.validarPin(dto.pin, dto.ip ?? 'desconocida')
      : await this.validarPassword(dto.email, dto.password);

    const token = await this.jwtService.signAsync(
      {
        sub: usuario.id,
        email: usuario.email,
        username: usuario.username,
        jti: randomUUID(),
      },
      dto.rememberMe
        ? {
            expiresIn: this.configService.get<string>(
              'jwt.rememberExpiresIn',
            ) as JwtSignOptions['expiresIn'],
          }
        : undefined,
    );

    // La sesión en BD vence junto con el token; si no, cortaría antes a "Recordarme".
    const { exp } = this.jwtService.decode<{ exp: number }>(token);

    const sesionResult = await this.loginModel.crearSesion(
      usuario.id,
      token,
      dto.ip ?? null,
      dto.userAgent ?? null,
      new Date(exp * 1000).toISOString(),
    );

    const permisosResult = await this.loginModel.obtenerPermisosUsuario(
      usuario.id,
    );

    const { password_hash: _, pin_hash: __, ...usuarioSinClaves } = usuario;

    return {
      token,
      sesionId: sesionResult.id_sesion,
      usuario: {
        ...usuarioSinClaves,
        // Empresa y sucursales permitidas vienen en usuarioSinClaves; la activa, de la sesión.
        id_sucursal_activa: sesionResult.id_sucursal_activa ?? null,
        permisos: permisosResult.permisos ?? [],
      },
    };
  }

  private async validarPassword(email?: string, password?: string) {
    const usuario = email
      ? (await this.loginModel.obtenerUsuarioPorLogin(email)).registro
      : null;
    const valida =
      !!usuario &&
      !!password &&
      (await bcrypt.compare(password, usuario.password_hash));
    if (!valida) throw new UnauthorizedException('Credenciales inválidas');
    return usuario;
  }

  /**
   * El PIN identifica por sí solo al usuario (es único). Con 4 a 6 dígitos y sin
   * correo, cualquier PIN de cualquier usuario sirve: se limitan los fallos por IP.
   */
  private async validarPin(pin: string, ip: string) {
    this.limitePin.verificar(ip);
    const usuario = (await this.loginModel.obtenerUsuarioPorPin(huellaPin(pin)))
      .registro;
    if (!usuario) {
      this.limitePin.registrarFallo(ip);
      throw new UnauthorizedException('PIN incorrecto');
    }
    this.limitePin.limpiar(ip);
    return usuario;
  }

  /** Usuario de la sesión con sus sucursales permitidas (para refrescar el front). */
  async sesion(user: AuthenticatedUser) {
    return {
      ...user,
      sucursales: (await this.loginModel.sucursalesUsuario(user.id)) ?? [],
    };
  }

  /** Cambia la sucursal en la que trabaja la sesión actual. */
  async cambiarSucursal(user: AuthenticatedUser, idSucursal: number) {
    const sucursal = mapSingleResult(
      await this.loginModel.cambiarSucursal(
        user.sesion.id,
        user.id,
        idSucursal,
      ),
      'La sucursal no existe',
    );
    return { id_sucursal_activa: sucursal.id, sucursal };
  }

  async logout(idSesion: number, idUsuario: number): Promise<AuthCloseResult> {
    const result = await this.loginModel.cerrarSesion(idSesion, idUsuario);

    if (!result.cerrada) {
      throw new UnauthorizedException('No se pudo cerrar la sesión');
    }

    return result;
  }
}

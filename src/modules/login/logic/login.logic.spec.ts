import { JwtService } from '@nestjs/jwt';
import { ConfigService } from '@nestjs/config';
import * as bcrypt from 'bcrypt';
import { LoginLogic } from './login.logic';
import { LoginModel } from '../models/login.model';
import { huellaPin } from '../../../common/helpers/pin.helper';

describe('LoginLogic.login', () => {
  const exp = 1_900_000_000;

  function crear() {
    const loginModel = {
      obtenerUsuarioPorLogin: jest.fn().mockResolvedValue({
        registro: {
          id: 1,
          email: 'a@b.pe',
          username: 'a',
          password_hash: bcrypt.hashSync('123456', 4),
        },
      }),
      crearSesion: jest
        .fn()
        .mockResolvedValue({ id_sesion: 9, id_sucursal_activa: 2 }),
      obtenerPermisosUsuario: jest.fn().mockResolvedValue({ permisos: [] }),
    };
    const jwtService = {
      signAsync: jest.fn().mockResolvedValue('token'),
      decode: jest.fn().mockReturnValue({ exp }),
    };
    const config = { get: jest.fn().mockReturnValue('30d') };
    const logic = new LoginLogic(
      loginModel as unknown as LoginModel,
      jwtService as unknown as JwtService,
      config as unknown as ConfigService,
    );
    return { logic, loginModel, jwtService };
  }

  it('con Recordarme firma el token con la duración larga', async () => {
    const { logic, jwtService } = crear();
    await logic.login({
      email: 'a@b.pe',
      password: '123456',
      rememberMe: true,
    });
    expect(jwtService.signAsync).toHaveBeenCalledWith(expect.anything(), {
      expiresIn: '30d',
    });
  });

  it('sin Recordarme usa la duración por defecto del módulo', async () => {
    const { logic, jwtService } = crear();
    await logic.login({ email: 'a@b.pe', password: '123456' });
    expect(jwtService.signAsync).toHaveBeenCalledWith(
      expect.anything(),
      undefined,
    );
  });

  it('la sesión en base de datos vence junto con el token', async () => {
    const { logic, loginModel } = crear();
    await logic.login({
      email: 'a@b.pe',
      password: '123456',
      rememberMe: true,
    });
    expect(loginModel.crearSesion).toHaveBeenCalledWith(
      1,
      'token',
      null,
      null,
      new Date(exp * 1000).toISOString(),
    );
  });
});

describe('LoginLogic.login con PIN (sin correo)', () => {
  beforeAll(() => {
    process.env.PIN_SECRET = 'secreto-de-prueba-pin';
  });

  function crear() {
    const usuario = {
      id: 1,
      email: 'a@b.pe',
      username: 'a',
      password_hash: bcrypt.hashSync('123456', 4),
      pin_hash: huellaPin('4321'),
    };
    const loginModel = {
      obtenerUsuarioPorLogin: jest.fn(),
      obtenerUsuarioPorPin: jest.fn((hash: string) =>
        Promise.resolve({
          registro: hash === usuario.pin_hash ? usuario : null,
        }),
      ),
      crearSesion: jest
        .fn()
        .mockResolvedValue({ id_sesion: 9, id_sucursal_activa: 2 }),
      obtenerPermisosUsuario: jest.fn().mockResolvedValue({ permisos: [] }),
    };
    const jwtService = {
      signAsync: jest.fn().mockResolvedValue('token'),
      decode: jest.fn().mockReturnValue({ exp: 1_900_000_000 }),
    };
    const config = { get: jest.fn().mockReturnValue('30d') };
    const logic = new LoginLogic(
      loginModel as unknown as LoginModel,
      jwtService as unknown as JwtService,
      config as unknown as ConfigService,
    );
    return { logic, loginModel };
  }

  it('ingresa solo con el PIN, buscando por su huella (nunca el PIN en claro)', async () => {
    const { logic, loginModel } = crear();
    const r = await logic.login({ pin: '4321', ip: '1.1.1.1' });
    expect(r.token).toBe('token');
    expect(r.usuario).not.toHaveProperty('pin_hash');
    expect(loginModel.obtenerUsuarioPorPin).toHaveBeenCalledWith(
      huellaPin('4321'),
    );
    expect(loginModel.obtenerUsuarioPorLogin).not.toHaveBeenCalled();
  });

  it('rechaza un PIN que no pertenece a nadie', async () => {
    const { logic } = crear();
    await expect(logic.login({ pin: '0000', ip: '1.1.1.1' })).rejects.toThrow(
      'PIN incorrecto',
    );
  });

  it('bloquea la IP tras 5 PIN fallidos, incluso con el PIN correcto', async () => {
    const { logic } = crear();
    for (let i = 0; i < 5; i++) {
      await expect(logic.login({ pin: '0000', ip: '2.2.2.2' })).rejects.toThrow(
        'PIN incorrecto',
      );
    }
    await expect(logic.login({ pin: '4321', ip: '2.2.2.2' })).rejects.toThrow(
      'Demasiados intentos',
    );
    // Otra IP no queda afectada.
    await expect(
      logic.login({ pin: '4321', ip: '3.3.3.3' }),
    ).resolves.toHaveProperty('token', 'token');
  });

  it('la huella depende del secreto y del PIN', () => {
    expect(huellaPin('4321')).toHaveLength(64);
    expect(huellaPin('4321')).not.toBe(huellaPin('4322'));
  });
});

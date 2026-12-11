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
import { ApiOperation, ApiTags } from '@nestjs/swagger';
import { PermisoBanderas } from '../../../common/constants/permiso-banderas';
import { Permisos } from '../../../common/decorators/permisos.decorator';
import { EmpresaSesion } from '../../../common/decorators/sesion-empresa.decorator';
import { UsuarioAuditoria } from '../../../common/decorators/usuario-auditoria.decorator';
import {
  CreateCuentaBancariaDto,
  CreateMovimientoBancarioDto,
  FiltroMovimientosBancariosDto,
  UpdateCuentaBancariaDto,
} from '../dto/cuentas-bancarias.dto';
import { CuentasBancariasLogic } from '../logic/cuentas-bancarias.logic';

@ApiTags('Cuentas bancarias')
@Controller('cuentas-bancarias')
export class CuentasBancariasController {
  constructor(private readonly logic: CuentasBancariasLogic) {}

  @Get()
  @Permisos(PermisoBanderas.BANCOS_LISTAR)
  @ApiOperation({ summary: 'Cuentas con su saldo y medios sin cuenta' })
  listar(@EmpresaSesion() idEmpresa: number | null) {
    return this.logic.listar(idEmpresa);
  }

  @Get(':id')
  @Permisos(PermisoBanderas.BANCOS_LISTAR)
  @ApiOperation({ summary: 'Una cuenta con su saldo' })
  obtener(
    @Param('id', ParseIntPipe) id: number,
    @EmpresaSesion() idEmpresa: number | null,
  ) {
    return this.logic.obtener(id, idEmpresa);
  }

  @Post()
  @Permisos(PermisoBanderas.BANCOS_ADMINISTRAR)
  @ApiOperation({ summary: 'Crear una cuenta' })
  crear(
    @Body() dto: CreateCuentaBancariaDto,
    @UsuarioAuditoria() idUsuario: number,
    @EmpresaSesion() idEmpresa: number | null,
  ) {
    return this.logic.guardar(null, dto, idUsuario, idEmpresa);
  }

  @Patch(':id')
  @Permisos(PermisoBanderas.BANCOS_ADMINISTRAR)
  @ApiOperation({ summary: 'Editar, vincular medios y cambiar la comisión' })
  actualizar(
    @Param('id', ParseIntPipe) id: number,
    @Body() dto: UpdateCuentaBancariaDto,
    @UsuarioAuditoria() idUsuario: number,
    @EmpresaSesion() idEmpresa: number | null,
  ) {
    return this.logic.guardar(id, dto, idUsuario, idEmpresa);
  }

  @Delete(':id')
  @Permisos(PermisoBanderas.BANCOS_ADMINISTRAR)
  @ApiOperation({ summary: 'Desactivar una cuenta sin medios vinculados' })
  desactivar(
    @Param('id', ParseIntPipe) id: number,
    @UsuarioAuditoria() idUsuario: number,
    @EmpresaSesion() idEmpresa: number | null,
  ) {
    return this.logic.desactivar(id, idUsuario, idEmpresa);
  }

  @Get(':id/movimientos')
  @Permisos(PermisoBanderas.BANCOS_LISTAR)
  @ApiOperation({ summary: 'Detalle de la cuenta con saldo corrido' })
  listarMovimientos(
    @Param('id', ParseIntPipe) id: number,
    @Query() filtros: FiltroMovimientosBancariosDto,
    @EmpresaSesion() idEmpresa: number | null,
  ) {
    return this.logic.listarMovimientos(id, filtros, idEmpresa);
  }

  @Post(':id/movimientos')
  @Permisos(PermisoBanderas.BANCOS_MOVER)
  @ApiOperation({ summary: 'Registrar un abono o retiro manual' })
  registrarMovimiento(
    @Param('id', ParseIntPipe) id: number,
    @Body() dto: CreateMovimientoBancarioDto,
    @UsuarioAuditoria() idUsuario: number,
    @EmpresaSesion() idEmpresa: number | null,
  ) {
    return this.logic.registrarMovimiento(id, dto, idUsuario, idEmpresa);
  }

  @Delete(':id/movimientos/:idMovimiento')
  @Permisos(PermisoBanderas.BANCOS_MOVER)
  @ApiOperation({ summary: 'Anular un abono o retiro manual' })
  anularMovimiento(
    @Param('id', ParseIntPipe) id: number,
    @Param('idMovimiento', ParseIntPipe) idMovimiento: number,
    @UsuarioAuditoria() idUsuario: number,
    @EmpresaSesion() idEmpresa: number | null,
  ) {
    return this.logic.anularMovimiento(id, idMovimiento, idUsuario, idEmpresa);
  }
}

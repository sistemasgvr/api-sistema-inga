import { InventarioModule } from './modules/inventario/inventario.module';
import { TiposProductoModule } from './modules/tipos-producto/tipos-producto.module';
import { Module } from '@nestjs/common';
import { PedidosModule } from './modules/pedidos/pedidos.module';
import { ListasModule } from './modules/listas/listas.module';
import { SalonModule } from './modules/salon/salon.module';
import { APP_GUARD } from '@nestjs/core';
import { DatabaseModule } from './database/database.module';
import databaseConfig from './config/database.config';
import jwtConfig from './config/jwt.config';
import { ConfigModule } from '@nestjs/config';
import { envValidationSchema } from './config/env.validation';
import { LoginModule } from './modules/login/login.module';
import { UsuariosModule } from './modules/usuarios/usuarios.module';
import { RolesModule } from './modules/roles/roles.module';
import { PermisosModule } from './modules/permisos/permisos.module';
import { CategoriasProductoModule } from './modules/categorias-producto/categorias-producto.module';
import { JwtAuthGuard } from './common/guards/jwt-auth.guard';
import { SubCategoriasProductoModule } from './modules/subcategorias-producto/subcategorias-producto.module';
import { RecetasProductoModule } from './modules/recetas-producto/recetas-producto.module';
import { AdicionalesProductoModule } from './modules/adicionales-producto/adicionales-producto.module';
import { ProductosModule } from './modules/productos/productos.module';
import { AlmacenesModule } from './modules/almacenes/almacenes.module';
import { EstacionesModule } from './modules/estaciones/estaciones.module';
import { SucursalesModule } from './modules/sucursales/sucursales.module';
import { SupabaseStorageModule } from './integrations/supabase-storage/supabase-storage.module';
import { PersonasModule } from './modules/personas/personas.module';
import { ConveniosModule } from './modules/convenios/convenios.module';
import { CajasModule } from './modules/cajas/cajas.module';
import { TurnosModule } from './modules/turnos/turnos.module';
import { PlanillaModule } from './modules/planilla/planilla.module';
import { GastosAdministrativosModule } from './modules/gastos-administrativos/gastos-administrativos.module';
import { CuentasPorCobrarModule } from './modules/cuentas-por-cobrar/cuentas-por-cobrar.module';
import { CuentasBancariasModule } from './modules/cuentas-bancarias/cuentas-bancarias.module';
import { CuentasPorPagarModule } from './modules/cuentas-por-pagar/cuentas-por-pagar.module';
import { GastosDiariosModule } from './modules/gastos-diarios/gastos-diarios.module';
import { VentasModule } from './modules/ventas/ventas.module';
import { ReportesModule } from './modules/reportes/reportes.module';
import { NotificacionesModule } from './modules/notificaciones/notificaciones.module';
import { EmpresaModule } from './modules/empresa/empresa.module';
import { SunatModule } from './modules/sunat/sunat.module';

@Module({
  imports: [
    ConfigModule.forRoot({
      isGlobal: true,
      load: [databaseConfig, jwtConfig],
      validationSchema: envValidationSchema, 
      validationOptions: {
        allowUnknown: true,
        abortEarly: false,
      },
    }),
    LoginModule,
    DatabaseModule,
    SupabaseStorageModule,
    UsuariosModule,
    RolesModule,
    PermisosModule,
    CategoriasProductoModule,
    SubCategoriasProductoModule,
    RecetasProductoModule,
    ProductosModule,
    AdicionalesProductoModule,
    AlmacenesModule,
    EstacionesModule,
    SucursalesModule,
    // Maestro de personas: lo dejo al final para que agregar módulos nuevos
    // siempre sea añadir una línea acá abajo y el conflicto de merge sea mínimo.
    ConveniosModule,
    PersonasModule,
    // M11 - Caja y turnos.
    CajasModule,
    TurnosModule,
    // M17 - Planilla.
    PlanillaModule,
    // M16 - Gastos administrativos.
    GastosAdministrativosModule,
    // M15 - Cuentas por pagar a proveedores.
    CuentasBancariasModule,
    CuentasPorPagarModule,
    CuentasPorCobrarModule,
    // M14 - Gastos diarios operativos.
    GastosDiariosModule,
    SalonModule,
    ListasModule,
    PedidosModule,
    InventarioModule,
    TiposProductoModule,
    // Ventas: pedidos cobrados, reimpresión, cambio de pago y reemisión.
    VentasModule,
    // Dashboard gerencial y reportería (solo lectura).
    ReportesModule,
    // Notificaciones en tiempo real.
    NotificacionesModule,
    // Datos de la empresa para tickets y facturación electrónica.
    EmpresaModule,
    // Facturación electrónica SUNAT vía APIsPERU.
    SunatModule,
  ],
  controllers: [],
  providers: [
    {
      provide: APP_GUARD,
      useClass: JwtAuthGuard,
    },
  ],
})
export class AppModule {}

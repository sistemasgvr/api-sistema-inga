SET TIME ZONE 'America/Lima';

-- -----------------------------------------------------------------------------
-- Auditoría: fecha_modificacion automática
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_set_fecha_modificacion()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.fecha_modificacion := CLOCK_TIMESTAMP();
    RETURN NEW;
END;
$$;

-- =============================================================================
-- MÓDULO AUTH (roles primero; usuario va después de gen_sucursal)
-- =============================================================================

-- Utilidad: roles del sistema (admin, cajero, mozo, chef, barman).
CREATE TABLE IF NOT EXISTS auth_rol (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    codigo                  VARCHAR(50)  NOT NULL,
    nombre                  VARCHAR(100) NOT NULL,
    descripcion             VARCHAR(255),
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_auth_rol_codigo UNIQUE (codigo)
);

-- Utilidad: permisos por módulo para autorizar acciones en el API.
CREATE TABLE IF NOT EXISTS auth_permiso (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    codigo                  VARCHAR(80)  NOT NULL,
    nombre                  VARCHAR(100) NOT NULL,
    descripcion             VARCHAR(255),
    modulo                  VARCHAR(50)  NOT NULL,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_auth_permiso_codigo UNIQUE (codigo)
);

-- Utilidad: qué permisos tiene cada rol.
CREATE TABLE IF NOT EXISTS auth_rol_permiso (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_rol                  BIGINT       NOT NULL,
    id_permiso              BIGINT       NOT NULL,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_auth_rol_permiso UNIQUE (id_rol, id_permiso),
    CONSTRAINT fk_rol_perm_rol FOREIGN KEY (id_rol) REFERENCES auth_rol (id),
    CONSTRAINT fk_rol_perm_permiso FOREIGN KEY (id_permiso) REFERENCES auth_permiso (id)
);

-- =============================================================================
-- MÓDULO GENERAL
-- =============================================================================

-- Utilidad: cabecera de catálogos (tipos, estados, medios de pago, etc.).
CREATE TABLE IF NOT EXISTS gen_lista (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    codigo                  VARCHAR(50)  NOT NULL,
    nombre                  VARCHAR(100) NOT NULL,
    descripcion             VARCHAR(255),
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_gen_lista_codigo UNIQUE (codigo)
);

-- Utilidad: valores de cada catálogo (código, nombre y entero usado en las tablas).
CREATE TABLE IF NOT EXISTS gen_lista_opcion (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_lista                BIGINT       NOT NULL,
    codigo                  VARCHAR(50)  NOT NULL,
    nombre                  VARCHAR(100) NOT NULL,
    descripcion             VARCHAR(255),
    valor_entero            INTEGER,
    orden                   INTEGER      NOT NULL DEFAULT 0,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_gen_lista_opcion UNIQUE (id_lista, codigo),
    CONSTRAINT fk_lista_opcion_lista FOREIGN KEY (id_lista) REFERENCES gen_lista (id)
);

-- Utilidad: contado o crédito (quincena / 30 días) para compras y convenios.
CREATE TABLE IF NOT EXISTS gen_condicion_pago (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    codigo                  VARCHAR(50)  NOT NULL,
    nombre                  VARCHAR(100) NOT NULL,
    dias_credito            INTEGER      NOT NULL DEFAULT 0,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_gen_condicion_pago UNIQUE (codigo)
);

-- Utilidad: país (ubigeo / facturación).
CREATE TABLE IF NOT EXISTS gen_pais (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre                  VARCHAR(100) NOT NULL,
    codigo_iso              VARCHAR(10)  NOT NULL,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_gen_pais_iso UNIQUE (codigo_iso)
);

-- Utilidad: departamento del ubigeo Perú.
CREATE TABLE IF NOT EXISTS gen_departamento (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_pais                 BIGINT       NOT NULL,
    nombre                  VARCHAR(100) NOT NULL,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_departamento_pais FOREIGN KEY (id_pais) REFERENCES gen_pais (id)
);

-- Utilidad: provincia del ubigeo Perú.
CREATE TABLE IF NOT EXISTS gen_provincia (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_departamento         BIGINT       NOT NULL,
    nombre                  VARCHAR(100) NOT NULL,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_provincia_departamento FOREIGN KEY (id_departamento) REFERENCES gen_departamento (id)
);

-- Utilidad: distrito y código ubigeo para empresa, sucursal y personas.
CREATE TABLE IF NOT EXISTS gen_distrito (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_provincia            BIGINT       NOT NULL,
    codigo_ubigeo           VARCHAR(6),
    nombre                  VARCHAR(100) NOT NULL,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_distrito_provincia FOREIGN KEY (id_provincia) REFERENCES gen_provincia (id)
);

-- Utilidad: razón social y RUC del restaurante (Inga).
CREATE TABLE IF NOT EXISTS gen_empresa (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ruc                     VARCHAR(11)  NOT NULL,
    razon_social            VARCHAR(255) NOT NULL,
    nombre_comercial        VARCHAR(255),
    direccion               TEXT,
    id_distrito             BIGINT,
    telefono                VARCHAR(20),
    email                   VARCHAR(100),
    logo_url                TEXT,
    logo_ticket             TEXT,
    tasa_igv                NUMERIC(5, 2) NOT NULL DEFAULT 18,
    modo_entrega_directa    SMALLINT     NOT NULL DEFAULT 0,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_gen_empresa_ruc UNIQUE (ruc),
    CONSTRAINT ck_gen_empresa_tasa_igv CHECK (tasa_igv BETWEEN 0 AND 100),
    CONSTRAINT ck_gen_empresa_modo_entrega CHECK (modo_entrega_directa IN (0, 1)),
    CONSTRAINT fk_empresa_distrito FOREIGN KEY (id_distrito) REFERENCES gen_distrito (id)
);
ALTER TABLE gen_empresa
    ADD COLUMN IF NOT EXISTS modo_entrega_directa SMALLINT NOT NULL DEFAULT 0;
DO $mig$ BEGIN
    ALTER TABLE gen_empresa
        ADD CONSTRAINT ck_gen_empresa_modo_entrega
        CHECK (modo_entrega_directa IN (0, 1));
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;

-- Utilidad: local físico; hoy uno, preparado para más sedes.
CREATE TABLE IF NOT EXISTS gen_sucursal (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_empresa              BIGINT       NOT NULL,
    codigo                  VARCHAR(50)  NOT NULL,
    nombre                  VARCHAR(100) NOT NULL,
    direccion               TEXT,
    telefono                VARCHAR(20),
    id_distrito             BIGINT,
    es_principal            BOOLEAN      NOT NULL DEFAULT FALSE,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_gen_sucursal_codigo UNIQUE (id_empresa, codigo),
    CONSTRAINT fk_sucursal_empresa FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id),
    CONSTRAINT fk_sucursal_distrito FOREIGN KEY (id_distrito) REFERENCES gen_distrito (id)
);

-- Utilidad: usuarios que entran al sistema (login, PIN de mozo).
CREATE TABLE IF NOT EXISTS auth_usuario (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_trabajador           BIGINT NOT NULL,
    username                VARCHAR(80)  NOT NULL,
    password_hash           VARCHAR(255) NOT NULL,
    pin_hash                VARCHAR(255),
    es_super_admin          BOOLEAN NOT NULL DEFAULT FALSE,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_auth_usuario_username UNIQUE (username),
    CONSTRAINT ck_auth_usuario_estado CHECK (estado IN (0, 1))
);
--SIN SUBIR A PRODUCCION

-- El PIN identifica al usuario en el login: su huella (HMAC) es única.
CREATE UNIQUE INDEX IF NOT EXISTS uq_auth_usuario_pin_hash
    ON auth_usuario (pin_hash)
    WHERE pin_hash IS NOT NULL;

-- Auditoría: FK a auth_usuario (tablas creadas antes por dependencia circular con sucursal).
DO $mig$ BEGIN
    ALTER TABLE auth_rol ADD CONSTRAINT fk_auth_rol_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE auth_rol ADD CONSTRAINT fk_auth_rol_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE auth_permiso ADD CONSTRAINT fk_auth_permiso_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE auth_permiso ADD CONSTRAINT fk_auth_permiso_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE auth_rol_permiso ADD CONSTRAINT fk_auth_rol_permiso_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE auth_rol_permiso ADD CONSTRAINT fk_auth_rol_permiso_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE gen_lista ADD CONSTRAINT fk_gen_lista_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE gen_lista ADD CONSTRAINT fk_gen_lista_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE gen_lista_opcion ADD CONSTRAINT fk_gen_lista_opcion_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE gen_lista_opcion ADD CONSTRAINT fk_gen_lista_opcion_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE gen_condicion_pago ADD CONSTRAINT fk_gen_condicion_pago_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE gen_condicion_pago ADD CONSTRAINT fk_gen_condicion_pago_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE gen_pais ADD CONSTRAINT fk_gen_pais_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE gen_pais ADD CONSTRAINT fk_gen_pais_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE gen_departamento ADD CONSTRAINT fk_gen_departamento_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE gen_departamento ADD CONSTRAINT fk_gen_departamento_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE gen_provincia ADD CONSTRAINT fk_gen_provincia_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE gen_provincia ADD CONSTRAINT fk_gen_provincia_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE gen_distrito ADD CONSTRAINT fk_gen_distrito_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE gen_distrito ADD CONSTRAINT fk_gen_distrito_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE gen_empresa ADD CONSTRAINT fk_gen_empresa_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE gen_empresa ADD CONSTRAINT fk_gen_empresa_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE gen_sucursal ADD CONSTRAINT fk_gen_sucursal_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    ALTER TABLE gen_sucursal ADD CONSTRAINT fk_gen_sucursal_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;

-- Utilidad: roles asignados a cada usuario.
CREATE TABLE IF NOT EXISTS auth_usuario_rol (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_usuario              BIGINT       NOT NULL,
    id_rol                  BIGINT       NOT NULL,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_auth_usuario_rol UNIQUE (id_usuario, id_rol),
    CONSTRAINT fk_usr_rol_usuario FOREIGN KEY (id_usuario) REFERENCES auth_usuario (id),
    CONSTRAINT fk_usr_rol_rol FOREIGN KEY (id_rol) REFERENCES auth_rol (id),
    CONSTRAINT fk_auth_usuario_rol_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_auth_usuario_rol_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Utilidad: sesiones activas (refresh token, IP, cierre).
CREATE TABLE IF NOT EXISTS auth_sesion (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_usuario              BIGINT       NOT NULL,
    refresh_token_hash      VARCHAR(512) NOT NULL,
    ip                      VARCHAR(45),
    user_agent              VARCHAR(255),
    fecha_inicio            TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_expiracion        TIMESTAMPTZ  NOT NULL,
    fecha_fin               TIMESTAMPTZ,
    id_sucursal_activa      BIGINT,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_sesion_usuario FOREIGN KEY (id_usuario) REFERENCES auth_usuario (id),
    CONSTRAINT fk_auth_sesion_sucursal FOREIGN KEY (id_sucursal_activa) REFERENCES gen_sucursal (id)
);

-- tipo_almacen (gen_lista ALMACEN_TIPO):
--   1 CRUDO          almacén físico de insumos a granel (Inga tiene 2)
--   2 PRODUCCION_COCINA  stock recetario de platos (presas, salsas, porciones)
--   3 PRODUCCION_BARRA   stock recetario de tragos (onzas) y botellas de vino
-- Utilidad: almacenes crudos (2 físicos) y de producción (cocina / barra).
CREATE TABLE IF NOT EXISTS gen_almacen (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_sucursal             BIGINT       NOT NULL,
    nombre                  VARCHAR(100) NOT NULL,
    descripcion             VARCHAR(255),
    tipo_almacen            SMALLINT     NOT NULL,
    es_principal            BOOLEAN      NOT NULL DEFAULT FALSE,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_almacen_sucursal FOREIGN KEY (id_sucursal) REFERENCES gen_sucursal (id),
    CONSTRAINT fk_gen_almacen_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_gen_almacen_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Estaciones de impresión / KDS: COCINA, BARRA, CAJA
-- Utilidad: impresoras/KDS: cocina (platos), caja (bebidas + boletas), barra (tragos).
CREATE TABLE IF NOT EXISTS gen_estacion (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_sucursal             BIGINT,
    nombre                  VARCHAR(100) NOT NULL,
    tipo_estacion           SMALLINT     NOT NULL,
    impresora_nombre        VARCHAR(100),
    impresora_ip            VARCHAR(45),
    usa_kds                 BOOLEAN      NOT NULL DEFAULT FALSE,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    es_caja_principal       BOOLEAN      NOT NULL DEFAULT FALSE,
    -- Ancho del rollo en mm: define las columnas del ticket (58 → 32, 80 → 48).
    ancho_papel             SMALLINT     NOT NULL DEFAULT 80,
    CONSTRAINT ck_estacion_ancho_papel CHECK (ancho_papel IN (58, 80)),
    CONSTRAINT fk_estacion_sucursal FOREIGN KEY (id_sucursal) REFERENCES gen_sucursal (id),
    CONSTRAINT fk_gen_estacion_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_gen_estacion_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Utilidad: series y correlativos de pedidos, salidas, comprobantes, etc.
-- La numeración de comprobantes es por empresa (RUC), compartida entre sus
-- sucursales. id_sucursal queda solo como dato histórico.
CREATE TABLE IF NOT EXISTS gen_correlativo (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_sucursal             BIGINT,
    id_empresa              BIGINT       NOT NULL,
    tipo_documento          SMALLINT     NOT NULL,
    serie                   VARCHAR(10)  NOT NULL,
    ultimo_numero           BIGINT       NOT NULL DEFAULT 0,
    longitud                INTEGER      NOT NULL DEFAULT 8,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_gen_correlativo_empresa UNIQUE (id_empresa, tipo_documento, serie),
    CONSTRAINT fk_correlativo_sucursal FOREIGN KEY (id_sucursal) REFERENCES gen_sucursal (id),
    CONSTRAINT fk_gen_correlativo_empresa FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id),
    CONSTRAINT fk_gen_correlativo_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_gen_correlativo_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Utilidad: cuentas bancarias de la empresa (depósitos, pagos a proveedores).
CREATE TABLE IF NOT EXISTS gen_cuenta_bancaria (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_empresa              BIGINT       NOT NULL,
    banco                   SMALLINT     NOT NULL,
    tipo_cuenta             SMALLINT     NOT NULL,
    numero_cuenta           VARCHAR(50)  NOT NULL,
    cci                     VARCHAR(50),
    titular                 VARCHAR(255),
    moneda                  SMALLINT     NOT NULL DEFAULT 1,
    es_principal            BOOLEAN      NOT NULL DEFAULT FALSE,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_cuenta_bancaria_empresa FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id),
    CONSTRAINT fk_gen_cuenta_bancaria_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_gen_cuenta_bancaria_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Credenciales SUNAT / PSE: guardar cifradas en el API, no en texto plano.
-- Utilidad: facturación electrónica vía APIsPERU (token de emisión, SOL y certificado cifrados).
-- id_ambiente: 1 beta, 2 producción. Plazos: días desde la emisión para enviar a SUNAT.
CREATE TABLE IF NOT EXISTS gen_configuracion_sunat (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_empresa              BIGINT       NOT NULL,
    proveedor_ose           VARCHAR(80),
    usuario_sol_cifrado     TEXT,
    clave_sol_cifrada       TEXT,
    certificado_cifrado     TEXT,
    token_emision_cifrado   TEXT,
    clave_certificado_cifrada TEXT,
    certificado_titular     VARCHAR(255),
    certificado_vence       TIMESTAMPTZ,
    dias_limite_envio_boleta  SMALLINT   NOT NULL DEFAULT 3,
    dias_limite_envio_factura SMALLINT   NOT NULL DEFAULT 7,
    id_ambiente             SMALLINT     NOT NULL DEFAULT 1,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_gen_config_sunat_empresa UNIQUE (id_empresa),
    CONSTRAINT ck_gen_config_sunat_dias CHECK (dias_limite_envio_boleta BETWEEN 0 AND 30 AND dias_limite_envio_factura BETWEEN 0 AND 30),
    CONSTRAINT fk_config_sunat_empresa FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id),
    CONSTRAINT fk_gen_configuracion_sunat_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_gen_configuracion_sunat_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Utilidad: certificado y clave de firma QZ Tray (una sola fila).
CREATE TABLE IF NOT EXISTS gen_qz_configuracion (
    id                      SMALLINT     PRIMARY KEY DEFAULT 1 CHECK (id = 1),
    certificado             TEXT         NOT NULL,
    clave_privada           TEXT         NOT NULL,
    actualizado             TIMESTAMPTZ  NOT NULL DEFAULT now()
);
-- La clave solo debe ser accesible por el rol del backend.
REVOKE ALL ON gen_qz_configuracion FROM PUBLIC;
ALTER TABLE gen_qz_configuracion ENABLE ROW LEVEL SECURITY;

-- =============================================================================
-- CLIENTES / PROVEEDORES / CONSORCIO
-- =============================================================================

-- Convenio de crédito (GVR, 4G, ApuSalud, Jurisconta, ...)
-- Utilidad: empresas del consorcio con crédito (GVR, 4G, ApuSalud, Jurisconta).
CREATE TABLE IF NOT EXISTS cli_convenio (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre                  VARCHAR(150) NOT NULL,
    id_condicion_pago       BIGINT       NOT NULL,
    limite_credito          NUMERIC(12, 2) NOT NULL DEFAULT 0,
    corte_quincenal         BOOLEAN      NOT NULL DEFAULT TRUE,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_convenio_condicion FOREIGN KEY (id_condicion_pago) REFERENCES gen_condicion_pago (id),
    CONSTRAINT fk_cli_convenio_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_cli_convenio_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Utilidad: clientes, proveedores y consumidores a crédito (ej. Billy Reaño).
CREATE TABLE IF NOT EXISTS cli_persona (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    tipo_persona            SMALLINT     NOT NULL,
    tipo_documento          SMALLINT,
    num_documento           VARCHAR(20),
    razon_social            VARCHAR(255),
    nombres                 VARCHAR(100),
    apellido_paterno        VARCHAR(100),
    apellido_materno        VARCHAR(100),
    direccion               VARCHAR(255),
    id_distrito             BIGINT,
    telefono                VARCHAR(20),
    email                   VARCHAR(100),
    es_cliente              BOOLEAN      NOT NULL DEFAULT FALSE,
    es_proveedor            BOOLEAN      NOT NULL DEFAULT FALSE,
    id_convenio             BIGINT,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_cli_persona_doc UNIQUE (tipo_documento, num_documento),
    CONSTRAINT fk_persona_distrito FOREIGN KEY (id_distrito) REFERENCES gen_distrito (id),
    CONSTRAINT fk_persona_convenio FOREIGN KEY (id_convenio) REFERENCES cli_convenio (id),
    CONSTRAINT fk_cli_persona_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_cli_persona_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Utilidad: direcciones extra de una persona (delivery futuro).
CREATE TABLE IF NOT EXISTS cli_persona_direccion (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_persona              BIGINT       NOT NULL,
    etiqueta                VARCHAR(50)  NOT NULL,
    direccion               VARCHAR(255) NOT NULL,
    id_distrito             BIGINT,
    referencia              VARCHAR(255),
    es_principal            BOOLEAN      NOT NULL DEFAULT FALSE,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_direccion_persona FOREIGN KEY (id_persona) REFERENCES cli_persona (id),
    CONSTRAINT fk_direccion_distrito FOREIGN KEY (id_distrito) REFERENCES gen_distrito (id),
    CONSTRAINT fk_cli_persona_direccion_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_cli_persona_direccion_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- =============================================================================
-- PRODUCTOS, UNIDADES, CARTA, RECETARIO
-- =============================================================================

-- Utilidad: unidades (kg, g, oz, dash, presa, pote, botella, saco, damajuana).
CREATE TABLE IF NOT EXISTS pro_unidad_medida (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    codigo                  VARCHAR(20)  NOT NULL,
    codigo_sunat            VARCHAR(10),
    nombre                  VARCHAR(50)  NOT NULL,
    simbolo                 VARCHAR(10),
    es_fraccionable         BOOLEAN      NOT NULL DEFAULT TRUE,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_pro_um_codigo UNIQUE (codigo),
    CONSTRAINT fk_pro_um_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_pro_um_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- factor: 1 unidad_origen = factor unidades_destino (botella 750 ml = 25.3605 oz)
-- Utilidad: pasar de caja→botella, botella→onzas, kg→g, damajuana→ml.
CREATE TABLE IF NOT EXISTS pro_unidad_conversion (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_unidad_origen        BIGINT       NOT NULL,
    id_unidad_destino       BIGINT       NOT NULL,
    factor                  NUMERIC(18, 8) NOT NULL,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_pro_um_conversion UNIQUE (id_unidad_origen, id_unidad_destino),
    CONSTRAINT ck_pro_um_conversion_factor CHECK (factor > 0),
    CONSTRAINT fk_conv_origen FOREIGN KEY (id_unidad_origen) REFERENCES pro_unidad_medida (id),
    CONSTRAINT fk_conv_destino FOREIGN KEY (id_unidad_destino) REFERENCES pro_unidad_medida (id),
    CONSTRAINT fk_pro_conv_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_pro_conv_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Utilidad: agrupación de carta (entradas, fondos, tragos, etc.).
CREATE TABLE IF NOT EXISTS pro_categoria (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre                  VARCHAR(100) NOT NULL,
    descripcion             VARCHAR(255),
    es_carta                BOOLEAN      NOT NULL DEFAULT FALSE,
    orden                   INTEGER      NOT NULL DEFAULT 0,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_pro_cat_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_pro_cat_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Utilidad: subgrupo dentro de la categoría.
CREATE TABLE IF NOT EXISTS pro_subcategoria (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_categoria            BIGINT       NOT NULL,
    nombre                  VARCHAR(100) NOT NULL,
    orden                   INTEGER      NOT NULL DEFAULT 0,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_subcategoria_categoria FOREIGN KEY (id_categoria) REFERENCES pro_categoria (id),
    CONSTRAINT fk_pro_subcat_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_pro_subcat_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- tipo_producto (PRODUCTO_TIPO):
--   1 INSUMO_CRUDO
--   2 INSUMO_PROCESADO   ← receta consume esto
--   3 PLATO_CARTA
--   4 PLATO_MENU
--   5 TRAGO
--   6 BEBIDA_UNITARIA    vino botella, gaseosa, agua
--   7 ADICIONAL
-- Utilidad: tipos de producto y qué permite cada uno (venta, receta, estación, stock inicial).
CREATE TABLE IF NOT EXISTS pro_tipo_producto (
    id                      SMALLINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    nombre                  VARCHAR(150) NOT NULL CHECK (length(trim(nombre)) > 0),
    permite_venta           BOOLEAN      NOT NULL DEFAULT FALSE,
    requiere_receta         BOOLEAN      NOT NULL DEFAULT FALSE,
    requiere_estacion       BOOLEAN      NOT NULL DEFAULT FALSE,
    permite_stock_inicial   BOOLEAN      NOT NULL DEFAULT TRUE,
    estado                  SMALLINT     NOT NULL DEFAULT 1 CHECK (estado IN (0, 1)),
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP
);

--SIN SUBIR A PRODUCCION

-- Único solo entre tipos activos: un tipo dado de baja libera su nombre.
CREATE UNIQUE INDEX IF NOT EXISTS ux_pro_tipo_producto_nombre ON pro_tipo_producto (lower(trim(nombre))) WHERE estado = 1;

-- Utilidad: ítem único: crudo, procesado, plato, menú, trago, botella o adicional.
CREATE TABLE IF NOT EXISTS pro_producto (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    --SIN SUBIR A PRODUCCION

    -- Categoría obligatoria; subcategoría opcional (de esa misma categoría).
    id_categoria            BIGINT       NOT NULL,
    id_subcategoria         BIGINT,
    id_unidad_medida        BIGINT       NOT NULL,
    id_estacion             BIGINT,
    id_almacen_stock        BIGINT,
    nombre                  VARCHAR(150) NOT NULL,
    descripcion             TEXT,
    tipo_producto           SMALLINT     NOT NULL,
    precio_venta            NUMERIC(12, 2) NOT NULL DEFAULT 0,
    costo_receta_calculado  NUMERIC(12, 4) NOT NULL DEFAULT 0,
    afecto_igv              BOOLEAN      NOT NULL DEFAULT TRUE,
    controla_stock          BOOLEAN      NOT NULL DEFAULT FALSE,
    disponible_venta        BOOLEAN      NOT NULL DEFAULT TRUE,
    tiempo_prep_min         INTEGER,
    imagen_url              VARCHAR(255),
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_producto_categoria FOREIGN KEY (id_categoria) REFERENCES pro_categoria (id),
    CONSTRAINT fk_producto_subcategoria FOREIGN KEY (id_subcategoria) REFERENCES pro_subcategoria (id),
    CONSTRAINT fk_producto_unidad FOREIGN KEY (id_unidad_medida) REFERENCES pro_unidad_medida (id),
    CONSTRAINT fk_producto_estacion FOREIGN KEY (id_estacion) REFERENCES gen_estacion (id),
    CONSTRAINT fk_producto_almacen_stock FOREIGN KEY (id_almacen_stock) REFERENCES gen_almacen (id),
    CONSTRAINT fk_pro_prod_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_pro_prod_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- NOT VALID permite cargar los tipos históricos antes de validar.
DO $mig$ BEGIN
    ALTER TABLE pro_producto ADD CONSTRAINT fk_pro_producto_tipo FOREIGN KEY (tipo_producto) REFERENCES pro_tipo_producto (id) NOT VALID;
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;

COMMENT ON COLUMN pro_producto.id_almacen_stock IS
    'Almacén donde vive el stock de este ítem (crudo, cocina o barra).';
COMMENT ON COLUMN pro_producto.controla_stock IS
    'TRUE para ingredientes, productos directos y platos terminados. La receta se consume al producir; la entrega descuenta el terminado.';

-- Cabecera de receta (versionable). Una vigente por producto vendible.
-- Utilidad: receta vigente de un plato o trago (versionable).
CREATE TABLE IF NOT EXISTS pro_receta (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_producto             BIGINT       NOT NULL,
    version                 INTEGER      NOT NULL DEFAULT 1,
    nombre                  VARCHAR(150),
    rendimiento_porciones   NUMERIC(10, 2) NOT NULL DEFAULT 1,
    vigente                 BOOLEAN      NOT NULL DEFAULT TRUE,
    observacion             TEXT,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_pro_receta_version UNIQUE (id_producto, version),
    CONSTRAINT fk_receta_producto FOREIGN KEY (id_producto) REFERENCES pro_producto (id),
    CONSTRAINT fk_pro_receta_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_pro_receta_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_pro_receta_vigente
    ON pro_receta (id_producto)
    WHERE vigente = TRUE AND estado = 1;

-- Utilidad: insumos y cantidades de la receta (gramos, onzas, presas, potes).
CREATE TABLE IF NOT EXISTS pro_receta_insumo (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_receta               BIGINT       NOT NULL,
    id_producto_insumo      BIGINT       NOT NULL,
    cantidad                NUMERIC(14, 4) NOT NULL,
    id_unidad_medida        BIGINT       NOT NULL,
    porcentaje_merma        NUMERIC(5, 2) NOT NULL DEFAULT 0,
    es_opcional             BOOLEAN      NOT NULL DEFAULT FALSE,
    grupo_sustitucion       INTEGER,
    orden                   INTEGER      NOT NULL DEFAULT 0,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_receta_insumo_cant CHECK (cantidad > 0),
    CONSTRAINT fk_receta_insumo_receta FOREIGN KEY (id_receta) REFERENCES pro_receta (id),
    CONSTRAINT fk_receta_insumo_producto FOREIGN KEY (id_producto_insumo) REFERENCES pro_producto (id),
    CONSTRAINT fk_receta_insumo_um FOREIGN KEY (id_unidad_medida) REFERENCES pro_unidad_medida (id),
    CONSTRAINT fk_pro_rec_ins_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_pro_rec_ins_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

COMMENT ON COLUMN pro_receta_insumo.grupo_sustitucion IS
    'Misma clave = alternativas (pesca del día: toyo / otro pescado). Se descuenta uno al vender.';

-- Utilidad: extras del plato (precio y, si aplica, insumo extra a descontar).
CREATE TABLE IF NOT EXISTS pro_adicional (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_producto             BIGINT       NOT NULL,
    nombre                  VARCHAR(100) NOT NULL,
    precio_adicional        NUMERIC(12, 2) NOT NULL DEFAULT 0,
    id_producto_insumo      BIGINT,
    cantidad_insumo         NUMERIC(14, 4) NOT NULL DEFAULT 0,
    id_unidad_medida        BIGINT,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_adicional_producto FOREIGN KEY (id_producto) REFERENCES pro_producto (id),
    CONSTRAINT fk_adicional_insumo FOREIGN KEY (id_producto_insumo) REFERENCES pro_producto (id),
    CONSTRAINT fk_adicional_um FOREIGN KEY (id_unidad_medida) REFERENCES pro_unidad_medida (id),
    CONSTRAINT fk_pro_adic_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_pro_adic_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Menú del día / carta activa (porciones vendibles hoy, PDF/QR posterior)
-- Utilidad: carta/menú de un día (base para PDF o QR).
CREATE TABLE IF NOT EXISTS ven_menu_dia (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_sucursal             BIGINT       NOT NULL,
    fecha                   DATE         NOT NULL,
    tipo_menu               SMALLINT     NOT NULL DEFAULT 1,
    observacion             VARCHAR(255),
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_ven_menu_dia UNIQUE (id_sucursal, fecha, tipo_menu),
    CONSTRAINT fk_menu_dia_sucursal FOREIGN KEY (id_sucursal) REFERENCES gen_sucursal (id),
    CONSTRAINT fk_ven_menu_dia_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_ven_menu_dia_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Utilidad: platos del día, precio y cuántas porciones se pueden vender.
CREATE TABLE IF NOT EXISTS ven_menu_dia_item (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_menu_dia             BIGINT       NOT NULL,
    id_producto             BIGINT       NOT NULL,
    precio_venta            NUMERIC(12, 2),
    porciones_disponibles   NUMERIC(14, 4),
    activo                  BOOLEAN      NOT NULL DEFAULT TRUE,
    orden                   INTEGER      NOT NULL DEFAULT 0,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_ven_menu_dia_item UNIQUE (id_menu_dia, id_producto),
    CONSTRAINT fk_menu_item_menu FOREIGN KEY (id_menu_dia) REFERENCES ven_menu_dia (id),
    CONSTRAINT fk_menu_item_producto FOREIGN KEY (id_producto) REFERENCES pro_producto (id),
    CONSTRAINT fk_ven_menu_dia_item_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_ven_menu_dia_item_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- =============================================================================
-- INVENTARIO: stock, kardex, salidas de almacén, traslados, ajustes
-- =============================================================================

-- Utilidad: stock actual, mínimo y costo promedio por producto y almacén.
CREATE TABLE IF NOT EXISTS alm_producto_stock (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_almacen              BIGINT       NOT NULL,
    id_producto             BIGINT       NOT NULL,
    stock_actual            NUMERIC(14, 4) NOT NULL DEFAULT 0,
    stock_minimo            NUMERIC(14, 4) NOT NULL DEFAULT 0,
    stock_reservado         NUMERIC(14, 4) NOT NULL DEFAULT 0,
    costo_promedio          NUMERIC(12, 4) NOT NULL DEFAULT 0,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion BIGINT NOT NULL,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_alm_stock UNIQUE (id_almacen, id_producto),
    CONSTRAINT ck_alm_stock_no_neg CHECK (stock_actual >= 0),
    CONSTRAINT ck_alm_stock_reserva CHECK (stock_minimo >= 0 AND costo_promedio >= 0 AND stock_reservado >= 0 AND stock_reservado <= stock_actual),
    CONSTRAINT fk_stock_almacen FOREIGN KEY (id_almacen) REFERENCES gen_almacen (id),
    CONSTRAINT fk_stock_producto FOREIGN KEY (id_producto) REFERENCES pro_producto (id),
    CONSTRAINT fk_alm_stock_creador FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id),
    CONSTRAINT fk_alm_producto_stock_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS alm_movimiento (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  codigo VARCHAR(80) NOT NULL UNIQUE,
  fecha_movimiento TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  id_tipo_movimiento BIGINT NOT NULL REFERENCES gen_lista_opcion(id),
  id_motivo_movimiento BIGINT NOT NULL REFERENCES gen_lista_opcion(id),
  estado SMALLINT NOT NULL DEFAULT 1 CHECK(estado IN (1,2,3)),
  documento_tipo VARCHAR(40),
  documento_id BIGINT,
  id_movimiento_referencia BIGINT REFERENCES alm_movimiento(id),
  observacion TEXT,
  fecha_confirmacion TIMESTAMPTZ,
  id_usuario_creacion BIGINT NOT NULL REFERENCES auth_usuario(id),
  id_usuario_modificacion BIGINT REFERENCES auth_usuario(id),
  fecha_creacion TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  fecha_modificacion TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CHECK(btrim(codigo) <> ''),
  CHECK((documento_tipo IS NULL AND documento_id IS NULL) OR
    (documento_tipo IS NOT NULL AND documento_id IS NOT NULL AND documento_id > 0)),
  CHECK(id_movimiento_referencia IS NULL OR id_movimiento_referencia <> id),
  CHECK((estado=2 AND fecha_confirmacion IS NOT NULL) OR (estado<>2 AND fecha_confirmacion IS NULL))
);

CREATE TABLE IF NOT EXISTS alm_movimiento_detalle (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_movimiento BIGINT NOT NULL REFERENCES alm_movimiento(id),
  numero_linea INTEGER NOT NULL CHECK(numero_linea > 0),
  id_producto BIGINT NOT NULL REFERENCES pro_producto(id),
  id_almacen BIGINT NOT NULL REFERENCES gen_almacen(id),
  id_unidad_medida BIGINT NOT NULL REFERENCES pro_unidad_medida(id),
  cantidad NUMERIC(14,4) NOT NULL CHECK(cantidad > 0),
  signo SMALLINT NOT NULL CHECK(signo IN (-1,1)),
  stock_anterior NUMERIC(14,4) CHECK(stock_anterior >= 0),
  stock_nuevo NUMERIC(14,4) CHECK(stock_nuevo >= 0),
  costo_unitario NUMERIC(12,4) CHECK(costo_unitario >= 0),
  observacion TEXT,
  id_usuario_creacion BIGINT NOT NULL REFERENCES auth_usuario(id),
  id_usuario_modificacion BIGINT REFERENCES auth_usuario(id),
  fecha_creacion TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  fecha_modificacion TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE(id_movimiento,numero_linea),
  CHECK((stock_anterior IS NULL AND stock_nuevo IS NULL) OR
    (stock_anterior IS NOT NULL AND stock_nuevo IS NOT NULL AND stock_nuevo=stock_anterior+cantidad*signo))
);
CREATE INDEX IF NOT EXISTS ix_alm_mov_fecha ON alm_movimiento(fecha_movimiento,id);
CREATE INDEX IF NOT EXISTS ix_alm_mov_documento ON alm_movimiento(documento_tipo,documento_id);
CREATE INDEX IF NOT EXISTS ix_alm_mov_det_stock ON alm_movimiento_detalle(id_almacen,id_producto,id_movimiento);


-- Requerimiento del chef (crudo). NO entra al recetario.
-- Ej.: "8 patos enteros ~3.2 kg, arroz, arveja, loche, culantro".
-- Utilidad: pedido de crudo del chef (8 patos, arroz, etc.). No entra al recetario.
CREATE TABLE IF NOT EXISTS prod_requerimiento (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_sucursal             BIGINT       NOT NULL,
    codigo                  VARCHAR(50)  NOT NULL,
    fecha_necesaria         DATE         NOT NULL,
    id_solicitante          BIGINT,
    observacion             TEXT,
    estado_requerimiento    SMALLINT     NOT NULL DEFAULT 1,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_prod_requerimiento_codigo UNIQUE (codigo),
    CONSTRAINT fk_req_sucursal FOREIGN KEY (id_sucursal) REFERENCES gen_sucursal (id),
    CONSTRAINT fk_req_solicitante FOREIGN KEY (id_solicitante) REFERENCES auth_usuario (id),
    CONSTRAINT fk_prod_requerimiento_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_prod_requerimiento_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Utilidad: líneas del requerimiento (producto crudo, cantidad, nota de peso).
CREATE TABLE IF NOT EXISTS prod_requerimiento_detalle (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_requerimiento        BIGINT       NOT NULL,
    id_producto             BIGINT       NOT NULL,
    cantidad                NUMERIC(14, 4) NOT NULL,
    id_unidad_medida        BIGINT       NOT NULL,
    nota                    VARCHAR(255),
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_req_det_req FOREIGN KEY (id_requerimiento) REFERENCES prod_requerimiento (id),
    CONSTRAINT fk_req_det_producto FOREIGN KEY (id_producto) REFERENCES pro_producto (id),
    CONSTRAINT fk_req_det_um FOREIGN KEY (id_unidad_medida) REFERENCES pro_unidad_medida (id),
    CONSTRAINT fk_prod_requerimiento_detalle_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_prod_requerimiento_detalle_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- =============================================================================
-- PRODUCCIÓN: consumo de receta e ingreso del producto terminado
-- La preparación declara la cantidad terminada; sus dos movimientos se confirman juntos.
-- =============================================================================

-- Utilidad: ingreso al recetario de lo ya porcionado (45 presas, 30 potes, N onzas).
CREATE TABLE IF NOT EXISTS prod_orden (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_sucursal             BIGINT       NOT NULL,
    id_almacen_destino      BIGINT       NOT NULL,
    id_requerimiento        BIGINT,
    codigo                  VARCHAR(50)  NOT NULL,
    tipo_produccion         SMALLINT     NOT NULL,
    fecha_produccion        DATE         NOT NULL DEFAULT CURRENT_DATE,
    observacion             TEXT,
    estado_orden            SMALLINT     NOT NULL DEFAULT 1,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion BIGINT NOT NULL,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    tipo_preparacion        VARCHAR(20)  NOT NULL DEFAULT 'ANTICIPADA' CHECK (tipo_preparacion IN ('ANTICIPADA', 'POR_PEDIDO')),
    -- FK a ven_pedido_detalle: se agrega después de crear esa tabla.
    id_pedido_detalle       BIGINT,
    CONSTRAINT uq_prod_orden_codigo UNIQUE (codigo),
    CONSTRAINT fk_prod_sucursal FOREIGN KEY (id_sucursal) REFERENCES gen_sucursal (id),
    CONSTRAINT fk_prod_almacen FOREIGN KEY (id_almacen_destino) REFERENCES gen_almacen (id),
    CONSTRAINT fk_prod_requerimiento FOREIGN KEY (id_requerimiento) REFERENCES prod_requerimiento (id),
    CONSTRAINT fk_prod_orden_creador FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id),
    CONSTRAINT fk_prod_orden_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Utilidad: cada insumo procesado que entra a stock de cocina o barra.
CREATE TABLE IF NOT EXISTS prod_orden_detalle (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_orden                BIGINT       NOT NULL,
    id_producto             BIGINT       NOT NULL,
    cantidad                NUMERIC(14, 4) NOT NULL,
    id_unidad_medida        BIGINT       NOT NULL,
    costo_unitario          NUMERIC(12, 4),
    nota_rendimiento        VARCHAR(255),
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion BIGINT NOT NULL,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    id_receta               BIGINT       REFERENCES pro_receta (id),
    CONSTRAINT fk_prod_det_orden FOREIGN KEY (id_orden) REFERENCES prod_orden (id),
    CONSTRAINT fk_prod_det_producto FOREIGN KEY (id_producto) REFERENCES pro_producto (id),
    CONSTRAINT fk_prod_det_um FOREIGN KEY (id_unidad_medida) REFERENCES pro_unidad_medida (id),
    CONSTRAINT fk_prod_det_creador FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id),
    CONSTRAINT fk_prod_orden_detalle_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

COMMENT ON COLUMN prod_orden_detalle.nota_rendimiento IS
    'Observación del rendimiento real de la preparación.';

-- =============================================================================
-- COMPRAS
-- =============================================================================

-- Utilidad: compra semanal a proveedor (ingreso a almacén crudo).
CREATE TABLE IF NOT EXISTS com_compra (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_proveedor            BIGINT       NOT NULL,
    id_almacen_destino      BIGINT       NOT NULL,
    id_condicion_pago       BIGINT       NOT NULL,
    tipo_comprobante        SMALLINT     NOT NULL,
    serie_comprobante       VARCHAR(10)  NOT NULL,
    num_comprobante         VARCHAR(20)  NOT NULL,
    fecha_emision           DATE         NOT NULL,
    fecha_recepcion         TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    monto_subtotal          NUMERIC(12, 2) NOT NULL DEFAULT 0,
    monto_igv               NUMERIC(12, 2) NOT NULL DEFAULT 0,
    monto_total             NUMERIC(12, 2) NOT NULL DEFAULT 0,
    estado_compra           SMALLINT     NOT NULL DEFAULT 1,
    observacion             TEXT,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_com_compra_comp UNIQUE (id_proveedor, tipo_comprobante, serie_comprobante, num_comprobante),
    CONSTRAINT fk_compra_proveedor FOREIGN KEY (id_proveedor) REFERENCES cli_persona (id),
    CONSTRAINT fk_compra_almacen FOREIGN KEY (id_almacen_destino) REFERENCES gen_almacen (id),
    CONSTRAINT fk_compra_condicion FOREIGN KEY (id_condicion_pago) REFERENCES gen_condicion_pago (id),
    CONSTRAINT fk_com_compra_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_com_compra_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Utilidad: líneas de compra; aquí se convierte caja/saco/damajuana a UM de stock.
CREATE TABLE IF NOT EXISTS com_compra_detalle (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_compra               BIGINT       NOT NULL,
    id_producto             BIGINT       NOT NULL,
    cantidad                NUMERIC(14, 4) NOT NULL,
    id_unidad_medida        BIGINT       NOT NULL,
    cantidad_base           NUMERIC(14, 4),
    id_unidad_base          BIGINT,
    costo_unitario          NUMERIC(12, 4) NOT NULL,
    monto_subtotal          NUMERIC(12, 2) NOT NULL DEFAULT 0,
    se_ingresa_kardex       BOOLEAN      NOT NULL DEFAULT TRUE,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_compra_det_compra FOREIGN KEY (id_compra) REFERENCES com_compra (id),
    CONSTRAINT fk_compra_det_producto FOREIGN KEY (id_producto) REFERENCES pro_producto (id),
    CONSTRAINT fk_compra_det_um FOREIGN KEY (id_unidad_medida) REFERENCES pro_unidad_medida (id),
    CONSTRAINT fk_compra_det_um_base FOREIGN KEY (id_unidad_base) REFERENCES pro_unidad_medida (id),
    CONSTRAINT fk_com_compra_detalle_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_com_compra_detalle_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

COMMENT ON COLUMN com_compra_detalle.cantidad_base IS
    'Cantidad ya convertida a UM de stock (caja 12 botellas → N onzas, o se deja en botellas).';

-- =============================================================================
-- CAJA
-- =============================================================================

-- Utilidad: caja física del local.
CREATE TABLE IF NOT EXISTS caj_caja (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_sucursal             BIGINT       NOT NULL,
    nombre                  VARCHAR(100) NOT NULL,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_caja_sucursal FOREIGN KEY (id_sucursal) REFERENCES gen_sucursal (id),
    CONSTRAINT fk_caj_caja_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_caj_caja_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Utilidad: turno de cajero (apertura, arqueo, cierre y diferencia).
CREATE TABLE IF NOT EXISTS caj_turno (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_caja                 BIGINT       NOT NULL,
    id_cajero               BIGINT       NOT NULL,
    monto_apertura          NUMERIC(12, 2) NOT NULL DEFAULT 0,
    fecha_apertura          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    monto_cierre_sistema    NUMERIC(12, 2) NOT NULL DEFAULT 0,
    monto_cierre_declarado  NUMERIC(12, 2),
    monto_diferencia        NUMERIC(12, 2),
    fecha_cierre            TIMESTAMPTZ,
    estado_turno            SMALLINT     NOT NULL DEFAULT 1,
    observacion             VARCHAR(255),
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_turno_caja FOREIGN KEY (id_caja) REFERENCES caj_caja (id),
    CONSTRAINT fk_turno_cajero FOREIGN KEY (id_cajero) REFERENCES auth_usuario (id),
    CONSTRAINT fk_caj_turno_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_caj_turno_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_caj_turno_abierto
    ON caj_turno (id_caja)
    WHERE estado_turno = 1 AND estado = 1;

-- Utilidad: conteo de billetes y monedas al cerrar.
CREATE TABLE IF NOT EXISTS caj_arqueo_detalle (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_turno                BIGINT       NOT NULL,
    denominacion            NUMERIC(12, 2) NOT NULL,
    cantidad                INTEGER      NOT NULL DEFAULT 0,
    monto_subtotal          NUMERIC(12, 2) NOT NULL DEFAULT 0,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_arqueo_turno FOREIGN KEY (id_turno) REFERENCES caj_turno (id),
    CONSTRAINT fk_caj_arqueo_detalle_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_caj_arqueo_detalle_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Reaperturas de turnos para corrección (TURNO_ESTADO 3): cierre anterior,
-- motivo y, al recerrar, el cierre nuevo. Ver caj_reabrir_turno.
CREATE TABLE IF NOT EXISTS caj_turno_reapertura (
    id                              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_turno                        BIGINT         NOT NULL,
    motivo                          VARCHAR(255)   NOT NULL,
    monto_cierre_sistema_anterior   NUMERIC(12, 2),
    monto_cierre_declarado_anterior NUMERIC(12, 2),
    monto_diferencia_anterior       NUMERIC(12, 2),
    fecha_cierre_anterior           TIMESTAMPTZ,
    id_usuario_reapertura           BIGINT,
    fecha_reapertura                TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    monto_cierre_sistema_nuevo      NUMERIC(12, 2),
    monto_cierre_declarado_nuevo    NUMERIC(12, 2),
    monto_diferencia_nuevo          NUMERIC(12, 2),
    fecha_recierre                  TIMESTAMPTZ,
    id_usuario_recierre             BIGINT,
    estado                          SMALLINT       NOT NULL DEFAULT 1,
    id_usuario_creacion             BIGINT,
    id_usuario_modificacion         BIGINT,
    fecha_creacion                  TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion              TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_caj_turno_reapertura_turno FOREIGN KEY (id_turno) REFERENCES caj_turno (id),
    CONSTRAINT fk_caj_turno_reapertura_usr_reapertura FOREIGN KEY (id_usuario_reapertura) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_caj_turno_reapertura_usr_recierre FOREIGN KEY (id_usuario_recierre) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_caj_turno_reapertura_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_caj_turno_reapertura_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);
CREATE INDEX IF NOT EXISTS ix_caj_turno_reapertura_turno
    ON caj_turno_reapertura (id_turno);
-- Una sola reapertura sin recerrar por turno.
CREATE UNIQUE INDEX IF NOT EXISTS uq_caj_turno_reapertura_abierta
    ON caj_turno_reapertura (id_turno)
    WHERE fecha_recierre IS NULL AND estado = 1;

-- Conteo por denominaciones que tenía el turno al reabrirse
-- (caj_guardar_arqueo reemplaza el de caj_arqueo_detalle).
CREATE TABLE IF NOT EXISTS caj_arqueo_detalle_reapertura (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_reapertura           BIGINT         NOT NULL,
    denominacion            NUMERIC(12, 2) NOT NULL,
    cantidad                INTEGER        NOT NULL DEFAULT 0,
    monto_subtotal          NUMERIC(12, 2) NOT NULL DEFAULT 0,
    estado                  SMALLINT       NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_caj_arqueo_reapertura FOREIGN KEY (id_reapertura) REFERENCES caj_turno_reapertura (id),
    CONSTRAINT fk_caj_arqueo_detalle_reapertura_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_caj_arqueo_detalle_reapertura_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);
CREATE INDEX IF NOT EXISTS ix_caj_arqueo_detalle_reapertura
    ON caj_arqueo_detalle_reapertura (id_reapertura);

-- Utilidad: ingresos/egresos de caja que no son una venta (gastos, retiros).
CREATE TABLE IF NOT EXISTS caj_movimiento (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_turno                BIGINT       NOT NULL,
    tipo_movimiento         SMALLINT     NOT NULL,
    monto                   NUMERIC(12, 2) NOT NULL,
    motivo                  VARCHAR(255) NOT NULL,
    id_usuario_autoriza     BIGINT,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_caj_mov_monto CHECK (monto > 0),
    CONSTRAINT fk_caj_mov_turno FOREIGN KEY (id_turno) REFERENCES caj_turno (id),
    CONSTRAINT fk_caj_mov_autoriza FOREIGN KEY (id_usuario_autoriza) REFERENCES auth_usuario (id),
    CONSTRAINT fk_caj_movimiento_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_caj_movimiento_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- =============================================================================
-- SALÓN, PEDIDOS, COMANDAS, PAGOS, COMPROBANTES
-- =============================================================================

-- Utilidad: zonas del salón (piso, terraza, etc.).
CREATE TABLE IF NOT EXISTS ven_salon (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_sucursal             BIGINT       NOT NULL,
    codigo                  VARCHAR(50)  NOT NULL,
    nombre                  VARCHAR(100) NOT NULL,
    posicion_x              NUMERIC(10,2) NOT NULL DEFAULT 0,
    posicion_y              NUMERIC(10,2) NOT NULL DEFAULT 0,
    ancho                   NUMERIC(10,2) NOT NULL DEFAULT 200,
    alto                    NUMERIC(10,2) NOT NULL DEFAULT 150,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_ven_salon UNIQUE (id_sucursal, codigo),
    CONSTRAINT fk_salon_sucursal FOREIGN KEY (id_sucursal) REFERENCES gen_sucursal (id),
    CONSTRAINT fk_ven_salon_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_ven_salon_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- estado_mesa: 1 libre, 2 ocupada, 3 por_cobrar, 4 inhabilitada
-- Utilidad: mesas (libre, ocupada, por cobrar).
CREATE TABLE IF NOT EXISTS ven_mesa (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_salon                BIGINT       NOT NULL,
    codigo                  VARCHAR(20)  NOT NULL,
    capacidad_personas      INTEGER      NOT NULL DEFAULT 2,
    estado_mesa             SMALLINT     NOT NULL DEFAULT 1,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_ven_mesa UNIQUE (id_salon, codigo),
    CONSTRAINT fk_mesa_salon FOREIGN KEY (id_salon) REFERENCES ven_salon (id),
    CONSTRAINT fk_ven_mesa_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_ven_mesa_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- tipo_pedido: 1 mesa, 2 para_llevar, 3 delivery
-- estado_pedido: 1 abierto, 2 comandado, 3 por_cobrar, 4 pagado, 5 anulado
-- Utilidad: cuenta abierta de la mesa (o para llevar): totales y estado.
CREATE TABLE IF NOT EXISTS ven_pedido (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_sucursal             BIGINT       NOT NULL,
    id_mesa                 BIGINT,
    id_mozo                 BIGINT       NOT NULL,
    id_turno                BIGINT,
    id_persona              BIGINT,
    id_convenio             BIGINT,
    tipo_pedido             SMALLINT     NOT NULL DEFAULT 1,
    codigo                  VARCHAR(50)  NOT NULL,
    num_comensales          INTEGER      NOT NULL DEFAULT 1,
    monto_subtotal          NUMERIC(12, 2) NOT NULL DEFAULT 0,
    monto_descuento         NUMERIC(12, 2) NOT NULL DEFAULT 0,
    monto_igv               NUMERIC(12, 2) NOT NULL DEFAULT 0,
    monto_total             NUMERIC(12, 2) NOT NULL DEFAULT 0,
    monto_pagado            NUMERIC(12, 2) NOT NULL DEFAULT 0,
    estado_pedido           SMALLINT     NOT NULL DEFAULT 1,
    fecha_apertura          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_cierre            TIMESTAMPTZ,
    observacion             TEXT,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    tasa_igv                NUMERIC(5, 2) NOT NULL DEFAULT 18 CHECK (tasa_igv BETWEEN 0 AND 100),
    motivo_anulacion        TEXT,
    id_usuario_autoriza     BIGINT       REFERENCES auth_usuario (id),
    CONSTRAINT uq_ven_pedido_codigo UNIQUE (codigo),
    CONSTRAINT fk_pedido_sucursal FOREIGN KEY (id_sucursal) REFERENCES gen_sucursal (id),
    CONSTRAINT fk_pedido_mesa FOREIGN KEY (id_mesa) REFERENCES ven_mesa (id),
    CONSTRAINT fk_pedido_mozo FOREIGN KEY (id_mozo) REFERENCES auth_usuario (id),
    CONSTRAINT fk_pedido_turno FOREIGN KEY (id_turno) REFERENCES caj_turno (id),
    CONSTRAINT fk_pedido_persona FOREIGN KEY (id_persona) REFERENCES cli_persona (id),
    CONSTRAINT fk_pedido_convenio FOREIGN KEY (id_convenio) REFERENCES cli_convenio (id),
    CONSTRAINT fk_ven_pedido_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_ven_pedido_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Comanda = lote enviado a una estación (cocina / barra / caja)
-- Utilidad: lote enviado a una impresora (cocina, barra o caja).
CREATE TABLE IF NOT EXISTS ven_comanda (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_pedido               BIGINT       NOT NULL,
    id_estacion             BIGINT       NOT NULL,
    numero                  INTEGER      NOT NULL,
    estado_comanda          SMALLINT     NOT NULL DEFAULT 1,
    fecha_envio             TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_impresion         TIMESTAMPTZ,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_ven_comanda UNIQUE (id_pedido, id_estacion, numero),
    CONSTRAINT fk_comanda_pedido FOREIGN KEY (id_pedido) REFERENCES ven_pedido (id),
    CONSTRAINT fk_comanda_estacion FOREIGN KEY (id_estacion) REFERENCES gen_estacion (id),
    CONSTRAINT fk_ven_comanda_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_ven_comanda_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- tipo_linea: 1 normal, 2 cortesia, 3 anulado
-- estado_preparacion: 1 pendiente, 2 enviado, 3 en_prep, 4 listo, 5 entregado, 6 anulado
-- Utilidad: cada plato/trago pedido; al enviarse se descuenta la receta.
CREATE TABLE IF NOT EXISTS ven_pedido_detalle (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_pedido               BIGINT       NOT NULL,
    id_comanda              BIGINT,
    id_producto             BIGINT       NOT NULL,
    id_receta               BIGINT,
    cantidad                NUMERIC(14, 4) NOT NULL,
    precio_unitario         NUMERIC(12, 2) NOT NULL,
    monto_descuento         NUMERIC(12, 2) NOT NULL DEFAULT 0,
    monto_subtotal          NUMERIC(12, 2) NOT NULL,
    tipo_linea              SMALLINT     NOT NULL DEFAULT 1,
    estado_preparacion      SMALLINT     NOT NULL DEFAULT 1,
    observacion             TEXT,
    stock_descontado        BOOLEAN      NOT NULL DEFAULT FALSE,
    id_usuario_autoriza     BIGINT,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    afecto_igv              BOOLEAN      NOT NULL DEFAULT TRUE,
    insumos_seleccionados   BIGINT[]     NOT NULL DEFAULT '{}',
    motivo_anulacion        TEXT,
    -- La reserva pertenece a la línea; alm_producto_stock.stock_reservado guarda el total.
    cantidad_reservada      NUMERIC(14, 4) NOT NULL DEFAULT 0,
    cantidad_entregada      NUMERIC(14, 4) NOT NULL DEFAULT 0,
    cantidad_cancelada      NUMERIC(14, 4) NOT NULL DEFAULT 0,
    id_almacen_reserva      BIGINT       REFERENCES gen_almacen (id),
    CONSTRAINT ck_pedido_det_cant CHECK (cantidad > 0),
    CONSTRAINT ck_pedido_cantidades_inventario CHECK (
        cantidad_reservada >= 0 AND cantidad_entregada >= 0 AND cantidad_cancelada >= 0
        AND cantidad_reservada + cantidad_entregada + cantidad_cancelada <= cantidad
        AND (cantidad_reservada = 0 OR id_almacen_reserva IS NOT NULL)),
    CONSTRAINT fk_pdet_pedido FOREIGN KEY (id_pedido) REFERENCES ven_pedido (id),
    CONSTRAINT fk_pdet_comanda FOREIGN KEY (id_comanda) REFERENCES ven_comanda (id),
    CONSTRAINT fk_pdet_producto FOREIGN KEY (id_producto) REFERENCES pro_producto (id),
    CONSTRAINT fk_pdet_receta FOREIGN KEY (id_receta) REFERENCES pro_receta (id),
    CONSTRAINT fk_pdet_autoriza FOREIGN KEY (id_usuario_autoriza) REFERENCES auth_usuario (id),
    CONSTRAINT fk_ven_pedido_detalle_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_ven_pedido_detalle_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Utilidad: adicionales elegidos en esa línea (con o sin extra de stock).
CREATE TABLE IF NOT EXISTS ven_pedido_detalle_adicional (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_pedido_detalle       BIGINT       NOT NULL,
    id_adicional            BIGINT       NOT NULL,
    precio_adicional        NUMERIC(12, 2) NOT NULL DEFAULT 0,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_pdet_adic_detalle FOREIGN KEY (id_pedido_detalle) REFERENCES ven_pedido_detalle (id),
    CONSTRAINT fk_pdet_adic_adicional FOREIGN KEY (id_adicional) REFERENCES pro_adicional (id),
    CONSTRAINT fk_ven_pedido_detalle_adicional_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_ven_pedido_detalle_adicional_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- tipo_comprobante: 1 boleta, 2 factura, 3 nota_venta, 4 nota_credito
-- tipo_detalle: 1 detallado, 2 por_consumo
-- Utilidad: boleta/factura (detallado o por consumo) e impresión en caja.
CREATE TABLE IF NOT EXISTS ven_comprobante (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_empresa              BIGINT       NOT NULL,
    id_pedido               BIGINT       NOT NULL,
    id_persona              BIGINT,
    id_comprobante_origen   BIGINT,
    tipo_comprobante        SMALLINT     NOT NULL,
    tipo_detalle            SMALLINT     NOT NULL DEFAULT 1,
    receptor_tipo_doc       SMALLINT,
    receptor_num_doc        VARCHAR(20),
    receptor_razon_social   VARCHAR(255),
    serie                   VARCHAR(10)  NOT NULL,
    correlativo             VARCHAR(20)  NOT NULL,
    fecha_emision           TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    monto_gravado           NUMERIC(12, 2) NOT NULL DEFAULT 0,
    monto_exonerado         NUMERIC(12, 2) NOT NULL DEFAULT 0,
    monto_igv               NUMERIC(12, 2) NOT NULL DEFAULT 0,
    monto_total             NUMERIC(12, 2) NOT NULL DEFAULT 0,
    hash_qr                 VARCHAR(255),
    ruta_pdf                VARCHAR(255),
    ruta_xml                VARCHAR(255),
    estado_sunat            SMALLINT     NOT NULL DEFAULT 1,
    sunat_mensaje           TEXT,
    fecha_limite_envio      DATE,
    forma_envio             SMALLINT,
    codigo_respuesta_sunat  VARCHAR(10),
    observaciones_sunat     TEXT,
    ruta_cdr                TEXT,
    ruta_pdf_a4             TEXT,
    intentos_envio          INTEGER      NOT NULL DEFAULT 0,
    fecha_envio_sunat       TIMESTAMPTZ,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_ven_comprobante_empresa UNIQUE (id_empresa, serie, correlativo, tipo_comprobante),
    CONSTRAINT fk_ven_comprobante_empresa FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id),
    CONSTRAINT fk_comp_pedido FOREIGN KEY (id_pedido) REFERENCES ven_pedido (id),
    CONSTRAINT fk_comp_persona FOREIGN KEY (id_persona) REFERENCES cli_persona (id),
    CONSTRAINT fk_comp_origen FOREIGN KEY (id_comprobante_origen) REFERENCES ven_comprobante (id),
    CONSTRAINT fk_ven_comprobante_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_ven_comprobante_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Utilidad: snapshot de ítems del comprobante (SUNAT / PDF).
CREATE TABLE IF NOT EXISTS ven_comprobante_detalle (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_comprobante          BIGINT       NOT NULL,
    id_pedido_detalle       BIGINT,
    descripcion             VARCHAR(255) NOT NULL,
    cantidad                NUMERIC(14, 4) NOT NULL,
    unidad                  VARCHAR(20),
    precio_unitario         NUMERIC(12, 2) NOT NULL,
    monto_total             NUMERIC(12, 2) NOT NULL,
    id_producto             BIGINT,
    unidad_sunat            VARCHAR(5)     NOT NULL DEFAULT 'NIU',
    tipo_afectacion_igv     VARCHAR(2)     NOT NULL DEFAULT '10',
    tasa_igv                NUMERIC(5, 2)  NOT NULL DEFAULT 18,
    valor_unitario          NUMERIC(22, 10),
    precio_unitario_igv     NUMERIC(22, 10),
    monto_base_igv          NUMERIC(12, 2),
    monto_igv               NUMERIC(12, 2),
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_comp_det_comp FOREIGN KEY (id_comprobante) REFERENCES ven_comprobante (id),
    CONSTRAINT fk_comp_det_pdet FOREIGN KEY (id_pedido_detalle) REFERENCES ven_pedido_detalle (id)
);

-- Utilidad: resúmenes diarios (RC, tipo_lote 1) y comunicaciones de baja (RA, tipo_lote 2) enviados a SUNAT.
CREATE TABLE IF NOT EXISTS ven_sunat_lote (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_empresa              BIGINT       NOT NULL,
    tipo_lote               SMALLINT     NOT NULL,
    fecha_documentos        DATE         NOT NULL,
    fecha_envio             DATE         NOT NULL,
    correlativo             INTEGER      NOT NULL,
    identificador           VARCHAR(30)  NOT NULL,
    ticket                  VARCHAR(60),
    estado_sunat            SMALLINT     NOT NULL DEFAULT 1,
    codigo_respuesta_sunat  VARCHAR(10),
    sunat_mensaje           TEXT,
    ruta_xml                TEXT,
    ruta_cdr                TEXT,
    intentos_consulta       INTEGER      NOT NULL DEFAULT 0,
    fecha_consulta          TIMESTAMPTZ,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_ven_sunat_lote_tipo CHECK (tipo_lote IN (1, 2)),
    CONSTRAINT uq_ven_sunat_lote_empresa UNIQUE (id_empresa, tipo_lote, fecha_envio, correlativo),
    CONSTRAINT fk_ven_sunat_lote_empresa FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id),
    CONSTRAINT fk_ven_sunat_lote_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_ven_sunat_lote_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Utilidad: comprobantes de cada resumen o baja. estado_item: 1 adicionar, 3 anular (catálogo 19).
CREATE TABLE IF NOT EXISTS ven_sunat_lote_detalle (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_lote                 BIGINT       NOT NULL,
    id_comprobante          BIGINT       NOT NULL,
    estado_item             SMALLINT     NOT NULL DEFAULT 1,
    motivo                  VARCHAR(100),
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_ven_sunat_lote_detalle UNIQUE (id_lote, id_comprobante),
    CONSTRAINT fk_ven_sunat_lote_det_lote FOREIGN KEY (id_lote) REFERENCES ven_sunat_lote (id),
    CONSTRAINT fk_ven_sunat_lote_det_comp FOREIGN KEY (id_comprobante) REFERENCES ven_comprobante (id)
);

-- Utilidad: bitácora de llamadas a APIsPERU (sin archivos en base64).
CREATE TABLE IF NOT EXISTS ven_comprobante_sunat_log (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_comprobante          BIGINT,
    id_lote                 BIGINT,
    operacion               VARCHAR(30)  NOT NULL,
    exito                   BOOLEAN      NOT NULL,
    codigo                  VARCHAR(20),
    mensaje                 TEXT,
    respuesta               JSONB,
    id_usuario              BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_ven_comp_sunat_log_comp FOREIGN KEY (id_comprobante) REFERENCES ven_comprobante (id),
    CONSTRAINT fk_ven_comp_sunat_log_lote FOREIGN KEY (id_lote) REFERENCES ven_sunat_lote (id),
    CONSTRAINT fk_ven_comp_sunat_log_usr FOREIGN KEY (id_usuario) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Pago cuelga del PEDIDO (no del comprobante). Permite mixto y crédito sin boleta aún.
-- medio_pago: 1 efectivo, 2 yape, 3 tarjeta, 4 credito
-- Utilidad: cobro del pedido: efectivo, Yape, Visa y/o crédito consorcio (mixto).
CREATE TABLE IF NOT EXISTS ven_pago (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_pedido               BIGINT       NOT NULL,
    id_turno                BIGINT       NOT NULL,
    id_comprobante          BIGINT,
    id_persona              BIGINT,
    id_convenio             BIGINT,
    medio_pago              SMALLINT     NOT NULL,
    monto                   NUMERIC(12, 2) NOT NULL,
    monto_recibido          NUMERIC(12, 2),
    vuelto                  NUMERIC(12, 2) NOT NULL DEFAULT 0,
    num_operacion           VARCHAR(50),
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_pago_monto CHECK (monto > 0),
    CONSTRAINT fk_pago_pedido FOREIGN KEY (id_pedido) REFERENCES ven_pedido (id),
    CONSTRAINT fk_pago_turno FOREIGN KEY (id_turno) REFERENCES caj_turno (id),
    CONSTRAINT fk_pago_persona FOREIGN KEY (id_persona) REFERENCES cli_persona (id),
    CONSTRAINT fk_pago_convenio FOREIGN KEY (id_convenio) REFERENCES cli_convenio (id),
    CONSTRAINT fk_pago_comprobante FOREIGN KEY (id_comprobante) REFERENCES ven_comprobante (id),
    CONSTRAINT fk_ven_pago_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_ven_pago_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

COMMENT ON COLUMN ven_pedido_detalle.afecto_igv IS
    'Regla comercial de pedidos: true = precio incluye IGV; false = se agrega IGV. Copia del producto al agregar.';

DO $mig$ BEGIN
    ALTER TABLE prod_orden ADD CONSTRAINT prod_orden_id_pedido_detalle_fkey FOREIGN KEY (id_pedido_detalle) REFERENCES ven_pedido_detalle (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;

-- Utilidad: ingredientes apartados al comandar para las unidades sin plato preparado.
CREATE TABLE IF NOT EXISTS ven_pedido_reserva_insumo (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_pedido_detalle       BIGINT       NOT NULL REFERENCES ven_pedido_detalle (id),
    id_producto             BIGINT       NOT NULL REFERENCES pro_producto (id),
    id_almacen              BIGINT       NOT NULL REFERENCES gen_almacen (id),
    cantidad                NUMERIC(14, 4) NOT NULL CHECK (cantidad >= 0),
    id_usuario_creacion     BIGINT       NOT NULL REFERENCES auth_usuario (id),
    id_usuario_modificacion BIGINT       REFERENCES auth_usuario (id),
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    -- Sub-plato del que sale el ingrediente (NULL = componente directo de la línea).
    id_producto_origen      BIGINT       REFERENCES pro_producto (id),
    es_preparado            BOOLEAN      NOT NULL DEFAULT FALSE
);
CREATE INDEX IF NOT EXISTS ix_ven_reserva_insumo_stock ON ven_pedido_reserva_insumo (id_almacen, id_producto) WHERE cantidad > 0;
CREATE UNIQUE INDEX IF NOT EXISTS uq_ven_reserva_insumo_origen
    ON ven_pedido_reserva_insumo (id_pedido_detalle, id_producto, id_almacen, (COALESCE(id_producto_origen, 0)));

-- Utilidad: comandas rechazadas por falta de insumos (aviso a cocina).
CREATE TABLE IF NOT EXISTS ven_aviso_cocina (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_sucursal             BIGINT       NOT NULL REFERENCES gen_sucursal (id),
    id_pedido               BIGINT       NOT NULL REFERENCES ven_pedido (id),
    estaciones              BIGINT[]     NOT NULL DEFAULT '{}',
    mensaje                 TEXT         NOT NULL CHECK (btrim(mensaje) <> ''),
    faltantes               JSONB        NOT NULL CHECK (jsonb_typeof(faltantes) = 'array'),
    estado                  SMALLINT     NOT NULL DEFAULT 1 CHECK (estado IN (1, 2)),
    fecha_atencion          TIMESTAMPTZ,
    id_usuario_atencion     BIGINT       REFERENCES auth_usuario (id),
    id_usuario_creacion     BIGINT       NOT NULL REFERENCES auth_usuario (id),
    id_usuario_modificacion BIGINT       REFERENCES auth_usuario (id),
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CHECK ((estado = 2) = (fecha_atencion IS NOT NULL AND id_usuario_atencion IS NOT NULL))
);
CREATE INDEX IF NOT EXISTS ix_ven_aviso_cocina_pendiente ON ven_aviso_cocina (id_sucursal, fecha_creacion) WHERE estado = 1;

-- Utilidad: cola de impresión de comandas, precuentas y comprobantes.
CREATE TABLE IF NOT EXISTS ven_impresion_trabajo (
    id_comanda              BIGINT       PRIMARY KEY REFERENCES ven_comanda (id),
    id_estacion             BIGINT       NOT NULL REFERENCES gen_estacion (id),
    contenido               JSONB        NOT NULL,
    estado                  TEXT         NOT NULL DEFAULT 'pendiente'
        CHECK (estado IN ('pendiente', 'procesando', 'enviado', 'revision')),
    propietario             UUID,
    intentos                INTEGER      NOT NULL DEFAULT 0,
    error                   TEXT,
    actualizado             TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    -- PDF archivado en Supabase Storage (ruta dentro del bucket).
    ruta_pdf                TEXT
);
CREATE INDEX IF NOT EXISTS ix_impresion_pendientes ON ven_impresion_trabajo (id_estacion, id_comanda) WHERE estado = 'pendiente';

-- Encola la comanda al COMMIT: los detalles ya tienen su id_comanda y quedan congelados.
CREATE OR REPLACE FUNCTION ven_encolar_impresion()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE pedido JSONB;
BEGIN
  pedido := (ven_obtener_pedido(NEW.id_pedido)::JSONB)->'registro';
  INSERT INTO ven_impresion_trabajo(id_comanda,id_estacion,contenido)
  SELECT NEW.id,NEW.id_estacion,jsonb_build_object(
    'id',NEW.id::TEXT,'numero',NEW.numero,'pedido',pedido->>'codigo',
    'mesa',pedido->>'codigo_mesa','mozo',pedido->>'nombre_mozo',
    'tipo_pedido',pedido->'tipo_pedido','observacion',pedido->>'observacion',
    'fecha',NEW.fecha_envio,'estacion',e.nombre,
    'items',COALESCE((SELECT jsonb_agg(x) FROM jsonb_array_elements(pedido->'items') x
      WHERE x->>'id_comanda' = NEW.id::TEXT),'[]'::JSONB))
  FROM gen_estacion e WHERE e.id=NEW.id_estacion
  ON CONFLICT(id_comanda) DO NOTHING;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS tr_encolar_impresion ON ven_comanda;
CREATE CONSTRAINT TRIGGER tr_encolar_impresion AFTER INSERT ON ven_comanda
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION ven_encolar_impresion();

-- =============================================================================
-- KDS
-- =============================================================================

    -- Utilidad: ticket en pantalla de cocina/barra (tiempos y estado de preparación).
    CREATE TABLE IF NOT EXISTS kds_ticket (
        id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
        id_comanda              BIGINT       NOT NULL,
        id_pedido_detalle       BIGINT       NOT NULL,
        id_estacion             BIGINT       NOT NULL,
        estado_kds              SMALLINT     NOT NULL DEFAULT 1,
        fecha_envio             TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
        fecha_inicio            TIMESTAMPTZ,
        fecha_listo             TIMESTAMPTZ,
        tiempo_prep_min         INTEGER,
        alerta_tiempo           BOOLEAN      NOT NULL DEFAULT FALSE,
        estado                  SMALLINT     NOT NULL DEFAULT 1,
        id_usuario_creacion     BIGINT,
        id_usuario_modificacion BIGINT,
        fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
        fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
        CONSTRAINT fk_kds_comanda FOREIGN KEY (id_comanda) REFERENCES ven_comanda (id),
        CONSTRAINT fk_kds_detalle FOREIGN KEY (id_pedido_detalle) REFERENCES ven_pedido_detalle (id),
        CONSTRAINT fk_kds_estacion FOREIGN KEY (id_estacion) REFERENCES gen_estacion (id),
        CONSTRAINT fk_kds_ticket_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
        CONSTRAINT fk_kds_ticket_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
    );

    -- =============================================================================
    -- CXC — crédito consorcio (Billy Reaño / GVR / 4G / etc.)
-- =============================================================================

-- Utilidad: cuenta por cobrar: consumo y pagos a quincena/fin de mes por persona.
CREATE TABLE IF NOT EXISTS cxc_movimiento (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_persona              BIGINT       NOT NULL,
    id_convenio             BIGINT,
    id_pedido               BIGINT,
    id_pago                 BIGINT,
    id_turno                BIGINT,
    tipo_movimiento         SMALLINT     NOT NULL,
    monto                   NUMERIC(12, 2) NOT NULL,
    saldo_resultante        NUMERIC(12, 2) NOT NULL,
    medio_pago              SMALLINT,
    anio                    SMALLINT     NOT NULL,
    mes                     SMALLINT     NOT NULL,
    quincena                SMALLINT     NOT NULL,
    observacion             VARCHAR(255),
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_cxc_tipo CHECK (tipo_movimiento IN (1, 2, 3)),
    CONSTRAINT ck_cxc_mes CHECK (mes BETWEEN 1 AND 12),
    CONSTRAINT ck_cxc_quincena CHECK (quincena IN (1, 2)),
    CONSTRAINT fk_cxc_persona FOREIGN KEY (id_persona) REFERENCES cli_persona (id),
    CONSTRAINT fk_cxc_convenio FOREIGN KEY (id_convenio) REFERENCES cli_convenio (id),
    CONSTRAINT fk_cxc_pedido FOREIGN KEY (id_pedido) REFERENCES ven_pedido (id),
    CONSTRAINT fk_cxc_pago FOREIGN KEY (id_pago) REFERENCES ven_pago (id),
    CONSTRAINT fk_cxc_movimiento_turno FOREIGN KEY (id_turno) REFERENCES caj_turno (id),
    CONSTRAINT fk_cxc_movimiento_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_cxc_movimiento_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

COMMENT ON COLUMN cxc_movimiento.tipo_movimiento IS '1 cargo (consumo), 2 abono (pago / descuento planilla), 3 ajuste';
COMMENT ON COLUMN cxc_movimiento.quincena IS '1 = días 1-15, 2 = días 16-fin. Reporte a quincena y a fin de mes.';
COMMENT ON COLUMN cxc_movimiento.medio_pago IS
    'Solo en abonos. Catalogo MEDIO_PAGO: 1 efectivo, 2 yape, 5 transferencia. Solo el efectivo afecta el cajon.';
COMMENT ON COLUMN cxc_movimiento.id_turno IS
    'Turno de caja donde entro el abono. Obligatorio si medio_pago = 1 (efectivo), para que el cuadre del dia cierre.';


-- =============================================================================
-- PLANILLA (M17)
-- =============================================================================
-- Alcance deliberadamente mínimo. El cliente fue explícito en la Reunión 2:
-- "registrar trabajadores, registrar pagos de planilla, nada más. O sea, serían
-- solamente pagos". NO es un módulo de RRHH: no hay contratos, ni asistencia,
-- ni cálculo de aportes.
--
-- Su propósito real es que el gasto de planilla entre al cuadre de caja y al
-- cálculo de rentabilidad del dashboard.
--
-- Por qué una tabla propia y no reusar cli_persona: un trabajador es personal
-- interno, no un cliente ni un proveedor. Mezclarlos ensuciaría los buscadores
-- de compras (M14) y de cobro a crédito (M12), que filtran por es_cliente /
-- es_proveedor. Tampoco reuso auth_usuario porque no todo trabajador entra al
-- sistema: el personal de cocina cobra planilla y nunca abre sesión.

-- Utilidad: personal que cobra planilla. Mínimo por diseño.
CREATE TABLE IF NOT EXISTS pla_trabajador (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_empresa              BIGINT       NOT NULL,
    id_sucursal             BIGINT,
    nombres                 VARCHAR(100) NOT NULL,
    apellidos               VARCHAR(100) NOT NULL,
    email                   VARCHAR(255),
    telefono                VARCHAR(20),
    num_documento           VARCHAR(20),
    puesto                  VARCHAR(100),
    sueldo_referencial      NUMERIC(12, 2) NOT NULL DEFAULT 0,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_pla_trabajador_doc UNIQUE (num_documento),
    CONSTRAINT ck_pla_trabajador_sueldo CHECK (sueldo_referencial >= 0),
    CONSTRAINT fk_pla_trabajador_empresa FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id),
    CONSTRAINT fk_pla_trabajador_sucursal FOREIGN KEY (id_sucursal) REFERENCES gen_sucursal (id),
    CONSTRAINT fk_pla_trabajador_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_pla_trabajador_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_pla_trabajador_email ON pla_trabajador (LOWER(email)) WHERE email IS NOT NULL;
DO $mig$ BEGIN
    ALTER TABLE auth_usuario ADD CONSTRAINT fk_auth_usuario_trabajador FOREIGN KEY (id_trabajador) REFERENCES pla_trabajador(id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;

-- Bases creadas antes de multiempresa: la vista necesita estas columnas.
ALTER TABLE pla_trabajador ADD COLUMN IF NOT EXISTS id_empresa BIGINT;
ALTER TABLE auth_sesion ADD COLUMN IF NOT EXISTS id_sucursal_activa BIGINT;

CREATE OR REPLACE VIEW auth_usuario_datos AS
SELECT u.id, u.username, u.password_hash, u.pin_hash, u.es_super_admin,
       u.estado, u.fecha_creacion, u.fecha_modificacion, u.id_trabajador,
       t.nombres, t.apellidos, t.email, t.telefono,
       t.id_sucursal AS id_sucursal_default, t.estado AS estado_trabajador,
       t.id_empresa
FROM auth_usuario u
JOIN pla_trabajador t ON t.id = u.id_trabajador;

-- Utilidad: sucursales en las que puede trabajar cada usuario (todas de su empresa).
CREATE TABLE IF NOT EXISTS auth_usuario_sucursal (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_usuario              BIGINT       NOT NULL,
    id_sucursal             BIGINT       NOT NULL,
    es_predeterminada       BOOLEAN      NOT NULL DEFAULT FALSE,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_auth_usuario_sucursal UNIQUE (id_usuario, id_sucursal),
    CONSTRAINT fk_auth_usuario_sucursal_usuario FOREIGN KEY (id_usuario) REFERENCES auth_usuario (id),
    CONSTRAINT fk_auth_usuario_sucursal_sucursal FOREIGN KEY (id_sucursal) REFERENCES gen_sucursal (id),
    CONSTRAINT fk_auth_usuario_sucursal_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_auth_usuario_sucursal_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_auth_usuario_sucursal_predeterminada
    ON auth_usuario_sucursal (id_usuario)
    WHERE es_predeterminada AND estado = 1;
CREATE INDEX IF NOT EXISTS ix_pla_trabajador_empresa ON pla_trabajador (id_empresa);


COMMENT ON COLUMN pla_trabajador.sueldo_referencial IS
    'Monto habitual de la quincena. Solo sugiere el importe al registrar el pago; el pago real puede diferir.';
COMMENT ON COLUMN pla_trabajador.num_documento IS
    'Opcional. Unico cuando se informa: evita duplicar al mismo trabajador.';

-- Utilidad: cada pago de planilla. Inga paga dos veces al mes: dia 2 y dia 17.
CREATE TABLE IF NOT EXISTS pla_pago (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_trabajador           BIGINT       NOT NULL,
    id_turno                BIGINT,
    fecha_pago              DATE         NOT NULL,
    anio                    SMALLINT     NOT NULL,
    mes                     SMALLINT     NOT NULL,
    quincena                SMALLINT     NOT NULL,
    monto                   NUMERIC(12, 2) NOT NULL,
    medio_pago              SMALLINT     NOT NULL DEFAULT 1,
    observacion             VARCHAR(255),
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_pla_pago_monto CHECK (monto > 0),
    CONSTRAINT ck_pla_pago_mes CHECK (mes BETWEEN 1 AND 12),
    CONSTRAINT ck_pla_pago_quincena CHECK (quincena IN (1, 2)),
    CONSTRAINT fk_pla_pago_trabajador FOREIGN KEY (id_trabajador) REFERENCES pla_trabajador (id),
    CONSTRAINT fk_pla_pago_turno FOREIGN KEY (id_turno) REFERENCES caj_turno (id),
    CONSTRAINT fk_pla_pago_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_pla_pago_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Un trabajador no puede tener dos pagos de la misma quincena.
-- Es indice parcial (no constraint) porque solo aplica a los pagos vigentes:
-- si uno se anula (estado = 0) debe poder registrarse el corregido.
CREATE UNIQUE INDEX IF NOT EXISTS uq_pla_pago_quincena
    ON pla_pago (id_trabajador, anio, mes, quincena)
    WHERE estado = 1;

COMMENT ON COLUMN pla_pago.quincena IS
    '1 = primera quincena (se paga el dia 17), 2 = segunda (se paga el dia 2 del mes siguiente).';
COMMENT ON COLUMN pla_pago.medio_pago IS
    'Catalogo MEDIO_PAGO: 1 efectivo, 2 yape, 5 transferencia. Solo el efectivo afecta el cajon.';
COMMENT ON COLUMN pla_pago.id_turno IS
    'Turno de caja contra el que se pago. Obligatorio en la practica si medio_pago = 1 (efectivo), para que el cuadre cierre.';


-- =============================================================================
-- GASTOS ADMINISTRATIVOS (M16)
-- =============================================================================
-- Reemplaza la seccion de gastos administrativos del "Excel de flujo de caja
-- mensual". Son los gastos que NO tienen que ver con preparar comida: alquiler,
-- luz, agua, internet, arreglos del local, utiles de oficina.
--
-- Deliberadamente simple. El cliente pidio: "solo clasificar el gasto e ingresar
-- el monto, sin un flujo complejo".
--
-- NO confundir con el modulo de Gastos Diarios Operativos (M14): aquel registra
-- la compra de insumos del dia y puede generar deuda a proveedor. Este es el
-- gasto de estructura del negocio, mensual y sin proveedor a credito.

-- Utilidad: categoria de gasto administrativo. Fijo o variable, con subcategorias.
CREATE TABLE IF NOT EXISTS gad_categoria (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_categoria_padre      BIGINT,
    nombre                  VARCHAR(100) NOT NULL,
    tipo_gasto              SMALLINT     NOT NULL DEFAULT 1,
    orden                   INTEGER      NOT NULL DEFAULT 0,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_gad_categoria_tipo CHECK (tipo_gasto IN (1, 2)),
    CONSTRAINT fk_gad_categoria_padre FOREIGN KEY (id_categoria_padre) REFERENCES gad_categoria (id),
    CONSTRAINT fk_gad_categoria_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_gad_categoria_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

COMMENT ON COLUMN gad_categoria.tipo_gasto IS
    '1 = FIJO (se repite cada mes: alquiler, luz, internet), 2 = VARIABLE (puntual: arreglos, utiles).';
COMMENT ON COLUMN gad_categoria.id_categoria_padre IS
    'Autorreferencia para subcategorias. NULL = categoria raiz. Solo admito un nivel de anidacion.';

-- Utilidad: cada gasto administrativo registrado.
CREATE TABLE IF NOT EXISTS gad_gasto (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_categoria            BIGINT       NOT NULL,
    id_sucursal             BIGINT,
    id_turno                BIGINT,
    id_persona              BIGINT,
    concepto                VARCHAR(255) NOT NULL,
    monto                   NUMERIC(12, 2) NOT NULL,
    fecha_gasto             DATE         NOT NULL,
    anio                    SMALLINT     NOT NULL,
    mes                     SMALLINT     NOT NULL,
    medio_pago              SMALLINT     NOT NULL DEFAULT 1,
    num_comprobante         VARCHAR(50),
    observacion             VARCHAR(255),
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_gad_gasto_monto CHECK (monto > 0),
    CONSTRAINT ck_gad_gasto_mes CHECK (mes BETWEEN 1 AND 12),
    CONSTRAINT fk_gad_gasto_categoria FOREIGN KEY (id_categoria) REFERENCES gad_categoria (id),
    CONSTRAINT fk_gad_gasto_sucursal FOREIGN KEY (id_sucursal) REFERENCES gen_sucursal (id),
    CONSTRAINT fk_gad_gasto_turno FOREIGN KEY (id_turno) REFERENCES caj_turno (id),
    CONSTRAINT fk_gad_gasto_persona FOREIGN KEY (id_persona) REFERENCES cli_persona (id),
    CONSTRAINT fk_gad_gasto_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_gad_gasto_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

COMMENT ON COLUMN gad_gasto.anio IS
    'Periodo contable, derivado de fecha_gasto. Lo guardo denormalizado para agrupar por mes sin funciones de fecha en cada consulta.';
COMMENT ON COLUMN gad_gasto.medio_pago IS
    'Catalogo MEDIO_PAGO: 1 efectivo, 2 yape, 5 transferencia. Solo el efectivo afecta el cajon.';
COMMENT ON COLUMN gad_gasto.id_turno IS
    'Turno de caja contra el que se pago. Obligatorio si medio_pago = 1 (efectivo), para que el cuadre del dia cierre.';
COMMENT ON COLUMN gad_gasto.id_persona IS
    'Proveedor del servicio, opcional. Util para agrupar los recibos de un mismo proveedor (ej. la inmobiliaria del alquiler).';

CREATE INDEX IF NOT EXISTS ix_gad_gasto_periodo ON gad_gasto (anio, mes, estado);
CREATE INDEX IF NOT EXISTS ix_gad_gasto_categoria ON gad_gasto (id_categoria, estado);


-- =============================================================================
-- CXP - CUENTAS POR PAGAR A PROVEEDORES (M15)
-- =============================================================================
-- Espejo de cxc_movimiento: alla el consorcio le debe a Inga, aca Inga le debe
-- a sus proveedores. Inga trabaja con 4 proveedores a credito fijos (pollo,
-- pescado, verduras y carnes) y les abona semanalmente.
--
-- Mantengo la misma forma que cxc_movimiento a proposito (tipo_movimiento,
-- monto, saldo_resultante, periodo) para que quien entienda uno entienda el
-- otro sin releer. Las dos diferencias son deliberadas:
--
--   1. NO uso 'quincena'. El corte de CxC es quincenal porque se descuenta de
--      planilla; el de proveedores es SEMANAL. Por eso guardo 'semana' en su
--      lugar, para poder agrupar los abonos como realmente se hacen.
--
--   2. Agrego id_gasto_diario. Cuando M14 registre una compra a credito,
--      generara aqui el cargo automatico y esa columna lo enlaza. Queda NULL
--      mientras M14 no exista y para los cargos que se carguen a mano.

-- Utilidad: movimientos de deuda con proveedores (cargos y abonos).
CREATE TABLE IF NOT EXISTS cxp_movimiento (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_persona              BIGINT       NOT NULL,
    id_gasto_diario         BIGINT,
    id_turno                BIGINT,
    tipo_movimiento         SMALLINT     NOT NULL,
    monto                   NUMERIC(12, 2) NOT NULL,
    saldo_resultante        NUMERIC(12, 2) NOT NULL,
    medio_pago              SMALLINT,
    fecha_movimiento        DATE         NOT NULL,
    anio                    SMALLINT     NOT NULL,
    mes                     SMALLINT     NOT NULL,
    semana                  SMALLINT     NOT NULL,
    num_comprobante         VARCHAR(50),
    observacion             VARCHAR(255),
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_cxp_tipo CHECK (tipo_movimiento IN (1, 2, 3)),
    CONSTRAINT ck_cxp_monto CHECK (monto > 0),
    CONSTRAINT ck_cxp_mes CHECK (mes BETWEEN 1 AND 12),
    CONSTRAINT ck_cxp_semana CHECK (semana BETWEEN 1 AND 53),
    CONSTRAINT fk_cxp_movimiento_persona FOREIGN KEY (id_persona) REFERENCES cli_persona (id),
    CONSTRAINT fk_cxp_movimiento_turno FOREIGN KEY (id_turno) REFERENCES caj_turno (id),
    CONSTRAINT fk_cxp_movimiento_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_cxp_movimiento_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

COMMENT ON COLUMN cxp_movimiento.tipo_movimiento IS
    '1 cargo (compra a credito: aumenta lo que debemos), 2 abono (pago al proveedor: reduce), 3 ajuste.';
COMMENT ON COLUMN cxp_movimiento.saldo_resultante IS
    'Saldo del proveedor despues de aplicar este movimiento. Lo calcula el backend, nunca llega del front.';
COMMENT ON COLUMN cxp_movimiento.semana IS
    'Semana ISO del anio (1-53). El corte con proveedores es semanal, no quincenal como en CxC.';
COMMENT ON COLUMN cxp_movimiento.id_gasto_diario IS
    'Enlace al gasto de M14 que genero el cargo automatico. NULL en cargos cargados a mano y mientras M14 no exista.';
COMMENT ON COLUMN cxp_movimiento.medio_pago IS
    'Solo en abonos. Catalogo MEDIO_PAGO: 1 efectivo, 2 yape, 5 transferencia.';
COMMENT ON COLUMN cxp_movimiento.id_turno IS
    'Turno de caja del abono. Obligatorio si medio_pago = 1 (efectivo), para que el cuadre del dia cierre.';

CREATE INDEX IF NOT EXISTS ix_cxp_movimiento_persona ON cxp_movimiento (id_persona, estado);
CREATE INDEX IF NOT EXISTS ix_cxp_movimiento_periodo ON cxp_movimiento (anio, mes, estado);


-- =============================================================================
-- GASTOS DIARIOS OPERATIVOS (M14)
-- =============================================================================
-- Reemplaza el Excel de "Egresos Caja Dia y Noche" y la hoja fisica de
-- "Requerimiento Diario". Es el registro agil de las compras del dia ligadas a
-- la cocina: muchos items chicos y variados, sin comprobante formal.
--
-- NO confundir con com_compra (la compra formal semanal a proveedor, con
-- comprobante y condicion de pago, que ingresa stock al almacen crudo). Este
-- modulo existe para el CUADRE DE CAJA del dia, no para mover inventario.
--
-- Por que una lista maestra propia (gdo_insumo) y no pro_producto:
-- el cliente pidio que estos items NO tengan unidad de medida fija ("Sal" se
-- compra en kg un dia y en paquete otro). pro_producto exige id_unidad_medida
-- obligatorio y ademas es el catalogo de la carta, con precio de venta,
-- estacion y control de stock. Mezclarlos ensuciaria el buscador de la carta
-- con 200 insumos que nunca se venden.

-- Utilidad: categorias de la hoja fisica de requerimiento diario.
CREATE TABLE IF NOT EXISTS gdo_categoria (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    codigo                  VARCHAR(50)  NOT NULL,
    nombre                  VARCHAR(100) NOT NULL,
    orden                   INTEGER      NOT NULL DEFAULT 0,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_gdo_categoria_codigo UNIQUE (codigo),
    CONSTRAINT fk_gdo_categoria_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_gdo_categoria_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Utilidad: lista maestra de insumos frecuentes. Sin unidad de medida fija.
CREATE TABLE IF NOT EXISTS gdo_insumo (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_categoria            BIGINT       NOT NULL,
    id_proveedor_habitual   BIGINT,
    nombre                  VARCHAR(150) NOT NULL,
    precio_referencial      NUMERIC(12, 2) NOT NULL DEFAULT 0,
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_gdo_insumo_nombre UNIQUE (id_categoria, nombre),
    CONSTRAINT ck_gdo_insumo_precio CHECK (precio_referencial >= 0),
    CONSTRAINT fk_gdo_insumo_categoria FOREIGN KEY (id_categoria) REFERENCES gdo_categoria (id),
    CONSTRAINT fk_gdo_insumo_proveedor FOREIGN KEY (id_proveedor_habitual) REFERENCES cli_persona (id),
    CONSTRAINT fk_gdo_insumo_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_gdo_insumo_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

COMMENT ON TABLE gdo_insumo IS
    'Lista maestra de insumos frecuentes del dia a dia. Sin unidad de medida fija: se elige al registrar cada compra.';
COMMENT ON COLUMN gdo_insumo.precio_referencial IS
    'Ultimo precio pagado o precio habitual. Solo sugiere el importe al registrar; el precio real puede variar cada dia.';
COMMENT ON COLUMN gdo_insumo.id_proveedor_habitual IS
    'A quien se le suele comprar. Al marcar la linea como credito, se preselecciona este proveedor.';

-- Utilidad: cabecera del gasto diario. Una por dia y sucursal.
CREATE TABLE IF NOT EXISTS gdo_gasto_dia (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_sucursal             BIGINT,
    id_turno                BIGINT,
    fecha_gasto             DATE         NOT NULL,
    anio                    SMALLINT     NOT NULL,
    mes                     SMALLINT     NOT NULL,
    total_efectivo          NUMERIC(12, 2) NOT NULL DEFAULT 0,
    total_yape              NUMERIC(12, 2) NOT NULL DEFAULT 0,
    total_credito           NUMERIC(12, 2) NOT NULL DEFAULT 0,
    total_general           NUMERIC(12, 2) NOT NULL DEFAULT 0,
    observacion             VARCHAR(255),
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_gdo_dia_mes CHECK (mes BETWEEN 1 AND 12),
    CONSTRAINT fk_gdo_dia_sucursal FOREIGN KEY (id_sucursal) REFERENCES gen_sucursal (id),
    CONSTRAINT fk_gdo_dia_turno FOREIGN KEY (id_turno) REFERENCES caj_turno (id),
    CONSTRAINT fk_gdo_dia_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_gdo_dia_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Un solo registro de gasto por dia y sucursal. Indice parcial (no constraint)
-- porque solo aplica a los vigentes: si uno se anula, debe poder rehacerse.
CREATE UNIQUE INDEX IF NOT EXISTS uq_gdo_gasto_dia
    ON gdo_gasto_dia (fecha_gasto, COALESCE(id_sucursal, 0))
    WHERE estado = 1;

COMMENT ON TABLE gdo_gasto_dia IS
    'Cabecera del dia: agrupa todas las compras rapidas de esa jornada. Replica la hoja diaria de egresos.';
COMMENT ON COLUMN gdo_gasto_dia.total_efectivo IS
    'Totales denormalizados, recalculados por el backend en cada cambio de linea. Evitan re-sumar el detalle en cada consulta del listado.';

-- Utilidad: cada item comprado en el dia.
CREATE TABLE IF NOT EXISTS gdo_gasto_detalle (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_gasto_dia            BIGINT       NOT NULL,
    id_insumo               BIGINT,
    id_producto             BIGINT,
    id_almacen              BIGINT,
    id_alm_movimiento       BIGINT,
    id_unidad_medida        BIGINT,
    id_proveedor            BIGINT,
    id_cxp_movimiento       BIGINT,
    id_turno                BIGINT,
    cantidad                NUMERIC(14, 4) NOT NULL,
    precio_unitario         NUMERIC(12, 2) NOT NULL,
    subtotal                NUMERIC(12, 2) NOT NULL,
    forma_pago              SMALLINT     NOT NULL DEFAULT 1,
    observacion             VARCHAR(255),
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_gdo_detalle_cantidad CHECK (cantidad > 0),
    CONSTRAINT ck_gdo_detalle_precio CHECK (precio_unitario >= 0),
    CONSTRAINT ck_gdo_detalle_forma CHECK (forma_pago IN (1, 2, 3)),
    CONSTRAINT ck_gdo_detalle_item CHECK (
        (id_insumo IS NOT NULL AND id_producto IS NULL AND id_almacen IS NULL)
        OR (id_insumo IS NULL AND id_producto IS NOT NULL AND id_almacen IS NOT NULL)
    ),
    CONSTRAINT fk_gdo_detalle_dia FOREIGN KEY (id_gasto_dia) REFERENCES gdo_gasto_dia (id),
    CONSTRAINT fk_gdo_detalle_insumo FOREIGN KEY (id_insumo) REFERENCES gdo_insumo (id),
    CONSTRAINT fk_gdo_detalle_producto FOREIGN KEY (id_producto) REFERENCES pro_producto (id),
    CONSTRAINT fk_gdo_detalle_almacen FOREIGN KEY (id_almacen) REFERENCES gen_almacen (id),
    CONSTRAINT fk_gdo_detalle_alm_movimiento FOREIGN KEY (id_alm_movimiento) REFERENCES alm_movimiento (id),
    CONSTRAINT fk_gdo_detalle_unidad FOREIGN KEY (id_unidad_medida) REFERENCES pro_unidad_medida (id),
    CONSTRAINT fk_gdo_detalle_proveedor FOREIGN KEY (id_proveedor) REFERENCES cli_persona (id),
    CONSTRAINT fk_gdo_detalle_cxp FOREIGN KEY (id_cxp_movimiento) REFERENCES cxp_movimiento (id),
    CONSTRAINT fk_gdo_detalle_turno FOREIGN KEY (id_turno) REFERENCES caj_turno (id),
    CONSTRAINT fk_gdo_detalle_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_gdo_detalle_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

COMMENT ON COLUMN gdo_gasto_detalle.id_producto IS
    'Producto del inventario comprado. Excluye a id_insumo: si viene, la compra ingresa stock al almacen.';
COMMENT ON COLUMN gdo_gasto_detalle.id_almacen IS
    'Almacen donde entra el stock. Solo en lineas de producto de inventario.';
COMMENT ON COLUMN gdo_gasto_detalle.id_alm_movimiento IS
    'Entrada de inventario (motivo COMPRA) generada por la linea. Permite revertirla si la linea se anula.';
COMMENT ON COLUMN gdo_gasto_detalle.forma_pago IS
    '1 contado efectivo (sale del cajon), 2 contado Yape, 3 credito (genera deuda al proveedor en CxP).';
COMMENT ON COLUMN gdo_gasto_detalle.id_proveedor IS
    'Obligatorio cuando forma_pago = 3: la deuda tiene que quedar a nombre de alguien.';
COMMENT ON COLUMN gdo_gasto_detalle.id_cxp_movimiento IS
    'Cargo generado en CxP cuando la linea es a credito. Permite revertirlo si la linea se anula.';
COMMENT ON COLUMN gdo_gasto_detalle.id_turno IS
    'Turno de caja al que se imputa la compra al contado (efectivo o Yape). NULL en compras a credito.';
COMMENT ON COLUMN gdo_gasto_detalle.id_unidad_medida IS
    'Se elige al momento de la compra, no viene del insumo: el mismo producto se compra en kg un dia y en paquete otro.';

CREATE INDEX IF NOT EXISTS ix_gdo_detalle_dia ON gdo_gasto_detalle (id_gasto_dia, estado);
CREATE INDEX IF NOT EXISTS ix_gdo_detalle_turno ON gdo_gasto_detalle (id_turno) WHERE id_turno IS NOT NULL;
CREATE INDEX IF NOT EXISTS ix_gdo_gasto_dia_fecha ON gdo_gasto_dia (fecha_gasto DESC, estado);

-- =============================================================================
-- NOTIFICACIONES
-- =============================================================================

-- Utilidad: historial de notificaciones enviadas por canal.
CREATE TABLE IF NOT EXISTS notificaciones (
    id                      UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    canal                   VARCHAR(40)  NOT NULL,
    titulo                  VARCHAR(120) NOT NULL,
    mensaje                 TEXT         NOT NULL,
    severidad               VARCHAR(10)  NOT NULL DEFAULT 'info',
    ruta                    VARCHAR(255) NOT NULL,
    id_referencia           BIGINT,
    creada_en               TIMESTAMPTZ  NOT NULL DEFAULT now(),
    ids_usuario_destino     BIGINT[],
    emitida_en              TIMESTAMPTZ,
    clave_unica             VARCHAR(160),
    datos                   JSONB
);
-- Destinatarios (NULL = todo el canal), outbox de avisos generados en SQL e idempotencia.
ALTER TABLE notificaciones ADD COLUMN IF NOT EXISTS ids_usuario_destino BIGINT[];
ALTER TABLE notificaciones ADD COLUMN IF NOT EXISTS emitida_en TIMESTAMPTZ;
ALTER TABLE notificaciones ADD COLUMN IF NOT EXISTS clave_unica VARCHAR(160);
ALTER TABLE notificaciones ADD COLUMN IF NOT EXISTS datos JSONB;

-- Utilidad: qué usuario leyó cada notificación.
CREATE TABLE IF NOT EXISTS notificacion_lectura (
    id_notificacion         UUID         NOT NULL REFERENCES notificaciones (id) ON DELETE CASCADE,
    id_usuario              BIGINT       NOT NULL,
    leida_en                TIMESTAMPTZ  NOT NULL DEFAULT now(),
    PRIMARY KEY (id_notificacion, id_usuario)
);

CREATE INDEX IF NOT EXISTS idx_notificaciones_canal_creada ON notificaciones (canal, creada_en DESC);
CREATE INDEX IF NOT EXISTS idx_notificacion_lectura_usuario ON notificacion_lectura (id_usuario);
CREATE INDEX IF NOT EXISTS idx_notificaciones_pendientes ON notificaciones (creada_en) WHERE emitida_en IS NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_notificaciones_clave ON notificaciones (clave_unica) WHERE clave_unica IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_notificaciones_creada ON notificaciones (creada_en);

-- Utilidad: último nivel avisado del stock consolidado de cada producto (0 normal, 1 bajo, 2 agotado).
CREATE TABLE IF NOT EXISTS alm_alerta_stock_estado (
    id_producto             BIGINT       PRIMARY KEY REFERENCES pro_producto (id) ON DELETE CASCADE,
    nivel                   SMALLINT     NOT NULL DEFAULT 0,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT ck_alm_alerta_stock_nivel CHECK (nivel IN (0, 1, 2))
);

-- =============================================================================
-- ÍNDICES
-- =============================================================================

CREATE INDEX IF NOT EXISTS ix_auth_sesion_usuario ON auth_sesion (id_usuario, estado);
CREATE UNIQUE INDEX IF NOT EXISTS uq_auth_usuario_trabajador ON auth_usuario (id_trabajador);
CREATE UNIQUE INDEX IF NOT EXISTS uq_estacion_caja_principal ON gen_estacion (id_sucursal) WHERE es_caja_principal AND estado = 1;
-- Si hay mesas con pedidos duplicados, corregir esos datos antes de ejecutar.
CREATE UNIQUE INDEX IF NOT EXISTS uq_ven_pedido_mesa_en_curso ON ven_pedido (id_mesa)
    WHERE id_mesa IS NOT NULL AND estado = 1 AND estado_pedido IN (1, 2, 3);
CREATE INDEX IF NOT EXISTS ix_cli_persona_convenio ON cli_persona (id_convenio) WHERE id_convenio IS NOT NULL;
CREATE INDEX IF NOT EXISTS ix_pro_producto_tipo ON pro_producto (tipo_producto, estado);
CREATE INDEX IF NOT EXISTS ix_pro_producto_nombre ON pro_producto (nombre);
CREATE INDEX IF NOT EXISTS ix_receta_insumo_receta ON pro_receta_insumo (id_receta);
CREATE INDEX IF NOT EXISTS ix_ven_mesa_estado ON ven_mesa (estado_mesa) WHERE estado = 1;
CREATE INDEX IF NOT EXISTS ix_ven_pedido_estado ON ven_pedido (id_sucursal, estado_pedido, fecha_apertura DESC);
CREATE INDEX IF NOT EXISTS ix_ven_pedido_persona ON ven_pedido (id_persona, fecha_apertura DESC);
CREATE INDEX IF NOT EXISTS ix_ven_pedido_det_pedido ON ven_pedido_detalle (id_pedido);
CREATE INDEX IF NOT EXISTS ix_ven_pago_pedido ON ven_pago (id_pedido);
CREATE INDEX IF NOT EXISTS ix_ven_pago_medio_fecha ON ven_pago (medio_pago, fecha_creacion);
CREATE INDEX IF NOT EXISTS ix_ven_comp_emision ON ven_comprobante (fecha_emision DESC);
CREATE INDEX IF NOT EXISTS ix_ven_comp_sunat_pendiente ON ven_comprobante (estado_sunat, fecha_limite_envio)
  WHERE estado = 1 AND tipo_comprobante IN (1, 2);
CREATE INDEX IF NOT EXISTS ix_ven_sunat_lote_det_comp ON ven_sunat_lote_detalle (id_comprobante);
CREATE INDEX IF NOT EXISTS ix_ven_comp_sunat_log_comp ON ven_comprobante_sunat_log (id_comprobante, id DESC);
CREATE INDEX IF NOT EXISTS ix_cxc_persona_periodo ON cxc_movimiento (id_persona, anio, mes, quincena);
CREATE INDEX IF NOT EXISTS ix_cxc_convenio_periodo ON cxc_movimiento (id_convenio, anio, mes, quincena);
CREATE INDEX IF NOT EXISTS ix_cxc_movimiento_turno ON cxc_movimiento (id_turno) WHERE id_turno IS NOT NULL;
CREATE INDEX IF NOT EXISTS ix_prod_req_fecha ON prod_requerimiento (id_sucursal, fecha_necesaria DESC);
CREATE INDEX IF NOT EXISTS ix_prod_orden_fecha ON prod_orden (id_sucursal, fecha_produccion DESC);
CREATE INDEX IF NOT EXISTS ix_com_compra_fecha ON com_compra (fecha_emision DESC);
CREATE INDEX IF NOT EXISTS ix_kds_estacion_estado ON kds_ticket (id_estacion, estado_kds);

-- =============================================================================
-- VISTAS DE OPERACIÓN / DASHBOARD
-- =============================================================================

CREATE OR REPLACE VIEW vw_alm_kardex AS
SELECT d.id, m.id AS id_movimiento, m.codigo, m.fecha_movimiento, m.fecha_confirmacion,
    t.codigo AS tipo_movimiento, o.codigo AS motivo, d.id_producto, p.nombre AS producto,
    d.id_almacen, a.nombre AS almacen, d.id_unidad_medida, u.simbolo AS unidad,
    CASE WHEN d.signo = 1 THEN d.cantidad ELSE 0 END AS entrada,
    CASE WHEN d.signo = -1 THEN d.cantidad ELSE 0 END AS salida,
    d.stock_anterior, d.stock_nuevo AS saldo, d.costo_unitario, m.documento_tipo, m.documento_id,
    m.observacion, m.id_usuario_creacion, m.id_usuario_modificacion
FROM alm_movimiento m
JOIN alm_movimiento_detalle d ON d.id_movimiento = m.id
JOIN gen_lista_opcion t ON t.id = m.id_tipo_movimiento
JOIN gen_lista_opcion o ON o.id = m.id_motivo_movimiento
JOIN pro_producto p ON p.id = d.id_producto
JOIN gen_almacen a ON a.id = d.id_almacen
JOIN pro_unidad_medida u ON u.id = d.id_unidad_medida
WHERE m.estado = 2;

DROP VIEW IF EXISTS vw_stock_alerta;
CREATE OR REPLACE VIEW vw_stock_alerta AS
SELECT
    s.id,
    a.id_sucursal,
    a.tipo_almacen,
    a.nombre AS almacen,
    p.nombre AS producto,
    p.tipo_producto,
    s.stock_actual,
    s.stock_minimo,
    (s.stock_actual <= s.stock_minimo) AS alerta_activa,
    um.simbolo AS um
FROM alm_producto_stock s
JOIN gen_almacen a ON a.id = s.id_almacen
JOIN pro_producto p ON p.id = s.id_producto
JOIN pro_unidad_medida um ON um.id = p.id_unidad_medida
WHERE s.estado = 1
  AND p.controla_stock = TRUE
  AND s.stock_actual <= s.stock_minimo;

-- =============================================================================
-- MULTIEMPRESA FASE 3: catálogos por empresa (mismo bloque que la migración
-- 20261101_multiempresa_fase3.sql; re-ejecutable). Incluye las vistas de saldos.
-- =============================================================================
-- ---------------------------------------------------------------------------
-- auth_rol: roles propios de cada empresa (NULL = global del sistema)
-- ---------------------------------------------------------------------------
ALTER TABLE auth_rol ADD COLUMN IF NOT EXISTS id_empresa BIGINT;
UPDATE auth_rol r
SET id_empresa = NULL
WHERE r.id_empresa IS NULL;
DO $mig$ BEGIN
    ALTER TABLE auth_rol
        ADD CONSTRAINT fk_auth_rol_empresa
        FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
ALTER TABLE auth_rol DROP CONSTRAINT IF EXISTS uq_auth_rol_codigo;
DO $mig$ BEGIN
    ALTER TABLE auth_rol
        ADD CONSTRAINT uq_auth_rol_empresa_codigo
        UNIQUE (id_empresa, codigo);
EXCEPTION WHEN duplicate_object THEN NULL;
          WHEN duplicate_table THEN NULL;
END $mig$;

-- ---------------------------------------------------------------------------
-- gen_qz_configuracion: certificado por empresa (se mantiene fila única global
-- como respaldo; la columna permite filtrar por empresa cuando se multiplique)
-- ---------------------------------------------------------------------------
ALTER TABLE gen_qz_configuracion ADD COLUMN IF NOT EXISTS id_empresa BIGINT;
UPDATE gen_qz_configuracion
SET id_empresa = (SELECT e.id FROM gen_empresa e WHERE e.estado = 1 ORDER BY e.id LIMIT 1)
WHERE id_empresa IS NULL
  AND (SELECT COUNT(*) FROM gen_empresa e WHERE e.estado = 1) = 1;
DO $mig$ BEGIN
    ALTER TABLE gen_qz_configuracion
        ADD CONSTRAINT fk_gen_qz_configuracion_empresa
        FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;

-- ---------------------------------------------------------------------------
-- cli_convenio
-- ---------------------------------------------------------------------------
ALTER TABLE cli_convenio ADD COLUMN IF NOT EXISTS id_empresa BIGINT;
UPDATE cli_convenio c
SET id_empresa = COALESCE(
    (SELECT t.id_empresa
       FROM auth_usuario u JOIN pla_trabajador t ON t.id = u.id_trabajador
      WHERE u.id = c.id_usuario_creacion),
    (SELECT e.id FROM gen_empresa e WHERE e.estado = 1 ORDER BY e.id LIMIT 1)
)
WHERE c.id_empresa IS NULL
  AND (SELECT COUNT(*) FROM gen_empresa e WHERE e.estado = 1) = 1;
DO $mig$ BEGIN
    ALTER TABLE cli_convenio
        ADD CONSTRAINT fk_cli_convenio_empresa
        FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM cli_convenio WHERE id_empresa IS NULL) THEN
        ALTER TABLE cli_convenio ALTER COLUMN id_empresa SET NOT NULL;
    END IF;
END $mig$;

-- ---------------------------------------------------------------------------
-- cli_persona (clientes y proveedores)
-- ---------------------------------------------------------------------------
ALTER TABLE cli_persona ADD COLUMN IF NOT EXISTS id_empresa BIGINT;
UPDATE cli_persona p
SET id_empresa = COALESCE(
    (SELECT t.id_empresa
       FROM auth_usuario u JOIN pla_trabajador t ON t.id = u.id_trabajador
      WHERE u.id = p.id_usuario_creacion),
    (SELECT e.id FROM gen_empresa e WHERE e.estado = 1 ORDER BY e.id LIMIT 1)
)
WHERE p.id_empresa IS NULL
  AND (SELECT COUNT(*) FROM gen_empresa e WHERE e.estado = 1) = 1;
-- Respaldo: si hay varias empresas y sin creador, queda NULL (se asigna manualmente).
DO $mig$ BEGIN
    ALTER TABLE cli_persona
        ADD CONSTRAINT fk_cli_persona_empresa
        FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
ALTER TABLE cli_persona DROP CONSTRAINT IF EXISTS uq_cli_persona_doc;
DO $mig$ BEGIN
    ALTER TABLE cli_persona
        ADD CONSTRAINT uq_cli_persona_empresa_doc
        UNIQUE (id_empresa, tipo_documento, num_documento);
EXCEPTION WHEN duplicate_object THEN NULL;
          WHEN duplicate_table THEN NULL;
END $mig$;

-- Cliente genérico por empresa (boletas sin DNI y notas de venta).
DO $mig$ DECLARE
    r RECORD;
BEGIN
    FOR r IN SELECT id FROM gen_empresa LOOP
        IF NOT EXISTS (
            SELECT 1 FROM cli_persona
            WHERE id_empresa = r.id AND tipo_documento = 1 AND num_documento = '00000000'
        ) THEN
            INSERT INTO cli_persona (id_empresa, tipo_persona, tipo_documento, num_documento, razon_social, nombres, es_cliente, estado)
            VALUES (r.id, 1, 1, '00000000', 'CLIENTES VARIOS', 'CLIENTES VARIOS', TRUE, 1);
        END IF;
    END LOOP;
END $mig$;

-- ---------------------------------------------------------------------------
-- pro_categoria
-- ---------------------------------------------------------------------------
ALTER TABLE pro_categoria ADD COLUMN IF NOT EXISTS id_empresa BIGINT;
UPDATE pro_categoria c
SET id_empresa = COALESCE(
    (SELECT t.id_empresa
       FROM auth_usuario u JOIN pla_trabajador t ON t.id = u.id_trabajador
      WHERE u.id = c.id_usuario_creacion),
    (SELECT e.id FROM gen_empresa e WHERE e.estado = 1 ORDER BY e.id LIMIT 1)
)
WHERE c.id_empresa IS NULL
  AND (SELECT COUNT(*) FROM gen_empresa e WHERE e.estado = 1) = 1;
DO $mig$ BEGIN
    ALTER TABLE pro_categoria
        ADD CONSTRAINT fk_pro_categoria_empresa
        FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pro_categoria WHERE id_empresa IS NULL) THEN
        ALTER TABLE pro_categoria ALTER COLUMN id_empresa SET NOT NULL;
    END IF;
END $mig$;

-- ---------------------------------------------------------------------------
-- pro_subcategoria
-- ---------------------------------------------------------------------------
ALTER TABLE pro_subcategoria ADD COLUMN IF NOT EXISTS id_empresa BIGINT;
UPDATE pro_subcategoria s
SET id_empresa = COALESCE(
    (SELECT t.id_empresa
       FROM auth_usuario u JOIN pla_trabajador t ON t.id = u.id_trabajador
      WHERE u.id = s.id_usuario_creacion),
    c.id_empresa
)
FROM pro_categoria c
WHERE c.id = s.id_categoria
  AND s.id_empresa IS NULL;
UPDATE pro_subcategoria s
SET id_empresa = (SELECT e.id FROM gen_empresa e WHERE e.estado = 1 ORDER BY e.id LIMIT 1)
WHERE s.id_empresa IS NULL
  AND (SELECT COUNT(*) FROM gen_empresa e WHERE e.estado = 1) = 1;
DO $mig$ BEGIN
    ALTER TABLE pro_subcategoria
        ADD CONSTRAINT fk_pro_subcategoria_empresa
        FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pro_subcategoria WHERE id_empresa IS NULL) THEN
        ALTER TABLE pro_subcategoria ALTER COLUMN id_empresa SET NOT NULL;
    END IF;
END $mig$;

-- ---------------------------------------------------------------------------
-- pro_tipo_producto
-- ---------------------------------------------------------------------------
ALTER TABLE pro_tipo_producto ADD COLUMN IF NOT EXISTS id_empresa BIGINT;
UPDATE pro_tipo_producto t
SET id_empresa = COALESCE(
    (SELECT tt.id_empresa
       FROM auth_usuario u JOIN pla_trabajador tt ON tt.id = u.id_trabajador
      WHERE u.id = t.id_usuario_creacion),
    (SELECT e.id FROM gen_empresa e WHERE e.estado = 1 ORDER BY e.id LIMIT 1)
)
WHERE t.id_empresa IS NULL
  AND (SELECT COUNT(*) FROM gen_empresa e WHERE e.estado = 1) = 1;
DO $mig$ BEGIN
    ALTER TABLE pro_tipo_producto
        ADD CONSTRAINT fk_pro_tipo_producto_empresa
        FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;

-- ---------------------------------------------------------------------------
-- pro_producto
-- ---------------------------------------------------------------------------
ALTER TABLE pro_producto ADD COLUMN IF NOT EXISTS id_empresa BIGINT;
UPDATE pro_producto p
SET id_empresa = COALESCE(
    (SELECT t.id_empresa
       FROM auth_usuario u JOIN pla_trabajador t ON t.id = u.id_trabajador
      WHERE u.id = p.id_usuario_creacion),
    sc.id_empresa
)
FROM pro_subcategoria sc
WHERE sc.id = p.id_subcategoria
  AND p.id_empresa IS NULL;
UPDATE pro_producto p
SET id_empresa = (SELECT e.id FROM gen_empresa e WHERE e.estado = 1 ORDER BY e.id LIMIT 1)
WHERE p.id_empresa IS NULL
  AND (SELECT COUNT(*) FROM gen_empresa e WHERE e.estado = 1) = 1;
DO $mig$ BEGIN
    ALTER TABLE pro_producto
        ADD CONSTRAINT fk_pro_producto_empresa
        FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pro_producto WHERE id_empresa IS NULL) THEN
        ALTER TABLE pro_producto ALTER COLUMN id_empresa SET NOT NULL;
    END IF;
END $mig$;

-- ---------------------------------------------------------------------------
-- pro_receta
-- ---------------------------------------------------------------------------
ALTER TABLE pro_receta ADD COLUMN IF NOT EXISTS id_empresa BIGINT;
UPDATE pro_receta r
SET id_empresa = COALESCE(
    (SELECT t.id_empresa
       FROM auth_usuario u JOIN pla_trabajador t ON t.id = u.id_trabajador
      WHERE u.id = r.id_usuario_creacion),
    p.id_empresa
)
FROM pro_producto p
WHERE p.id = r.id_producto
  AND r.id_empresa IS NULL;
UPDATE pro_receta r
SET id_empresa = (SELECT e.id FROM gen_empresa e WHERE e.estado = 1 ORDER BY e.id LIMIT 1)
WHERE r.id_empresa IS NULL
  AND (SELECT COUNT(*) FROM gen_empresa e WHERE e.estado = 1) = 1;
DO $mig$ BEGIN
    ALTER TABLE pro_receta
        ADD CONSTRAINT fk_pro_receta_empresa
        FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pro_receta WHERE id_empresa IS NULL) THEN
        ALTER TABLE pro_receta ALTER COLUMN id_empresa SET NOT NULL;
    END IF;
END $mig$;

-- ---------------------------------------------------------------------------
-- pro_receta_insumo (hereda de la receta)
-- ---------------------------------------------------------------------------
ALTER TABLE pro_receta_insumo ADD COLUMN IF NOT EXISTS id_empresa BIGINT;
UPDATE pro_receta_insumo ri
SET id_empresa = r.id_empresa
FROM pro_receta r
WHERE r.id = ri.id_receta
  AND ri.id_empresa IS NULL;
DO $mig$ BEGIN
    ALTER TABLE pro_receta_insumo
        ADD CONSTRAINT fk_pro_receta_insumo_empresa
        FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;

-- ---------------------------------------------------------------------------
-- pro_adicional
-- ---------------------------------------------------------------------------
ALTER TABLE pro_adicional ADD COLUMN IF NOT EXISTS id_empresa BIGINT;
UPDATE pro_adicional a
SET id_empresa = COALESCE(
    (SELECT t.id_empresa
       FROM auth_usuario u JOIN pla_trabajador t ON t.id = u.id_trabajador
      WHERE u.id = a.id_usuario_creacion),
    p.id_empresa
)
FROM pro_producto p
WHERE p.id = a.id_producto
  AND a.id_empresa IS NULL;
UPDATE pro_adicional a
SET id_empresa = (SELECT e.id FROM gen_empresa e WHERE e.estado = 1 ORDER BY e.id LIMIT 1)
WHERE a.id_empresa IS NULL
  AND (SELECT COUNT(*) FROM gen_empresa e WHERE e.estado = 1) = 1;
DO $mig$ BEGIN
    ALTER TABLE pro_adicional
        ADD CONSTRAINT fk_pro_adicional_empresa
        FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pro_adicional WHERE id_empresa IS NULL) THEN
        ALTER TABLE pro_adicional ALTER COLUMN id_empresa SET NOT NULL;
    END IF;
END $mig$;

-- ---------------------------------------------------------------------------
-- com_compra
-- ---------------------------------------------------------------------------
ALTER TABLE com_compra ADD COLUMN IF NOT EXISTS id_empresa BIGINT;
UPDATE com_compra c
SET id_empresa = COALESCE(
    (SELECT t.id_empresa
       FROM auth_usuario u JOIN pla_trabajador t ON t.id = u.id_trabajador
      WHERE u.id = c.id_usuario_creacion),
    s.id_empresa
)
FROM gen_almacen a
JOIN gen_sucursal s ON s.id = a.id_sucursal
WHERE a.id = c.id_almacen_destino
  AND c.id_empresa IS NULL;
UPDATE com_compra c
SET id_empresa = (SELECT e.id FROM gen_empresa e WHERE e.estado = 1 ORDER BY e.id LIMIT 1)
WHERE c.id_empresa IS NULL
  AND (SELECT COUNT(*) FROM gen_empresa e WHERE e.estado = 1) = 1;
DO $mig$ BEGIN
    ALTER TABLE com_compra
        ADD CONSTRAINT fk_com_compra_empresa
        FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
DO $mig$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM com_compra WHERE id_empresa IS NULL) THEN
        ALTER TABLE com_compra ALTER COLUMN id_empresa SET NOT NULL;
    END IF;
END $mig$;

-- ---------------------------------------------------------------------------
-- cxp_movimiento
-- ---------------------------------------------------------------------------
ALTER TABLE cxp_movimiento ADD COLUMN IF NOT EXISTS id_empresa BIGINT;
UPDATE cxp_movimiento m
SET id_empresa = COALESCE(
    (SELECT t.id_empresa
       FROM auth_usuario u JOIN pla_trabajador t ON t.id = u.id_trabajador
      WHERE u.id = m.id_usuario_creacion),
    p.id_empresa
)
FROM cli_persona p
WHERE p.id = m.id_persona
  AND m.id_empresa IS NULL;
UPDATE cxp_movimiento m
SET id_empresa = (SELECT e.id FROM gen_empresa e WHERE e.estado = 1 ORDER BY e.id LIMIT 1)
WHERE m.id_empresa IS NULL
  AND (SELECT COUNT(*) FROM gen_empresa e WHERE e.estado = 1) = 1;
DO $mig$ BEGIN
    ALTER TABLE cxp_movimiento
        ADD CONSTRAINT fk_cxp_movimiento_empresa
        FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;

-- ---------------------------------------------------------------------------
-- cxc_movimiento (por consistencia)
-- ---------------------------------------------------------------------------
ALTER TABLE cxc_movimiento ADD COLUMN IF NOT EXISTS id_empresa BIGINT;
UPDATE cxc_movimiento m
SET id_empresa = COALESCE(
    (SELECT t.id_empresa
       FROM auth_usuario u JOIN pla_trabajador t ON t.id = u.id_trabajador
      WHERE u.id = m.id_usuario_creacion),
    p.id_empresa
)
FROM cli_persona p
WHERE p.id = m.id_persona
  AND m.id_empresa IS NULL;
UPDATE cxc_movimiento m
SET id_empresa = (SELECT e.id FROM gen_empresa e WHERE e.estado = 1 ORDER BY e.id LIMIT 1)
WHERE m.id_empresa IS NULL
  AND (SELECT COUNT(*) FROM gen_empresa e WHERE e.estado = 1) = 1;
DO $mig$ BEGIN
    ALTER TABLE cxc_movimiento
        ADD CONSTRAINT fk_cxc_movimiento_empresa
        FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;

-- ---------------------------------------------------------------------------
-- gad_categoria
-- ---------------------------------------------------------------------------
ALTER TABLE gad_categoria ADD COLUMN IF NOT EXISTS id_empresa BIGINT;
UPDATE gad_categoria g
SET id_empresa = COALESCE(
    (SELECT t.id_empresa
       FROM auth_usuario u JOIN pla_trabajador t ON t.id = u.id_trabajador
      WHERE u.id = g.id_usuario_creacion),
    (SELECT e.id FROM gen_empresa e WHERE e.estado = 1 ORDER BY e.id LIMIT 1)
)
WHERE g.id_empresa IS NULL
  AND (SELECT COUNT(*) FROM gen_empresa e WHERE e.estado = 1) = 1;
DO $mig$ BEGIN
    ALTER TABLE gad_categoria
        ADD CONSTRAINT fk_gad_categoria_empresa
        FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;

-- ---------------------------------------------------------------------------
-- gdo_categoria
-- ---------------------------------------------------------------------------
ALTER TABLE gdo_categoria ADD COLUMN IF NOT EXISTS id_empresa BIGINT;
UPDATE gdo_categoria g
SET id_empresa = COALESCE(
    (SELECT t.id_empresa
       FROM auth_usuario u JOIN pla_trabajador t ON t.id = u.id_trabajador
      WHERE u.id = g.id_usuario_creacion),
    (SELECT e.id FROM gen_empresa e WHERE e.estado = 1 ORDER BY e.id LIMIT 1)
)
WHERE g.id_empresa IS NULL
  AND (SELECT COUNT(*) FROM gen_empresa e WHERE e.estado = 1) = 1;
DO $mig$ BEGIN
    ALTER TABLE gdo_categoria
        ADD CONSTRAINT fk_gdo_categoria_empresa
        FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
ALTER TABLE gdo_categoria DROP CONSTRAINT IF EXISTS uq_gdo_categoria_codigo;
DO $mig$ BEGIN
    ALTER TABLE gdo_categoria
        ADD CONSTRAINT uq_gdo_categoria_empresa_codigo
        UNIQUE (id_empresa, codigo);
EXCEPTION WHEN duplicate_object THEN NULL;
          WHEN duplicate_table THEN NULL;
END $mig$;

-- ---------------------------------------------------------------------------
-- gdo_insumo
-- ---------------------------------------------------------------------------
ALTER TABLE gdo_insumo ADD COLUMN IF NOT EXISTS id_empresa BIGINT;
UPDATE gdo_insumo i
SET id_empresa = COALESCE(
    (SELECT t.id_empresa
       FROM auth_usuario u JOIN pla_trabajador t ON t.id = u.id_trabajador
      WHERE u.id = i.id_usuario_creacion),
    c.id_empresa
)
FROM gdo_categoria c
WHERE c.id = i.id_categoria
  AND i.id_empresa IS NULL;
UPDATE gdo_insumo i
SET id_empresa = (SELECT e.id FROM gen_empresa e WHERE e.estado = 1 ORDER BY e.id LIMIT 1)
WHERE i.id_empresa IS NULL
  AND (SELECT COUNT(*) FROM gen_empresa e WHERE e.estado = 1) = 1;
DO $mig$ BEGIN
    ALTER TABLE gdo_insumo
        ADD CONSTRAINT fk_gdo_insumo_empresa
        FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;
ALTER TABLE gdo_insumo DROP CONSTRAINT IF EXISTS uq_gdo_insumo_nombre;
DO $mig$ BEGIN
    ALTER TABLE gdo_insumo
        ADD CONSTRAINT uq_gdo_insumo_empresa_nombre
        UNIQUE (id_empresa, id_categoria, nombre);
EXCEPTION WHEN duplicate_object THEN NULL;
          WHEN duplicate_table THEN NULL;
END $mig$;

-- ---------------------------------------------------------------------------
-- notificaciones
-- ---------------------------------------------------------------------------
ALTER TABLE notificaciones ADD COLUMN IF NOT EXISTS id_empresa BIGINT;
DO $mig$ BEGIN
    ALTER TABLE notificaciones
        ADD CONSTRAINT fk_notificaciones_empresa
        FOREIGN KEY (id_empresa) REFERENCES gen_empresa (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;

-- Fase 4: aviso de una sola sucursal (cocina, pedidos, caja).
ALTER TABLE notificaciones ADD COLUMN IF NOT EXISTS id_sucursal BIGINT;
DO $mig$ BEGIN
    ALTER TABLE notificaciones
        ADD CONSTRAINT fk_notificaciones_sucursal
        FOREIGN KEY (id_sucursal) REFERENCES gen_sucursal (id);
EXCEPTION WHEN duplicate_object THEN NULL;
END $mig$;

-- ---------------------------------------------------------------------------
-- Vistas de saldos: exponen id_empresa
-- ---------------------------------------------------------------------------
DROP VIEW IF EXISTS vw_cxc_saldo_persona;
CREATE VIEW vw_cxc_saldo_persona AS
SELECT
    p.id AS id_persona,
    p.id_empresa,
    COALESCE(
        NULLIF(TRIM(COALESCE(p.nombres, '') || ' ' || COALESCE(p.apellido_paterno, '')), ''),
        p.razon_social
    ) AS nombre,
    p.num_documento,
    p.id_convenio,
    c.nombre AS convenio,
    c.limite_credito,
    COALESCE(SUM(
        CASE
            WHEN m.tipo_movimiento = 1 THEN m.monto
            WHEN m.tipo_movimiento = 2 THEN -m.monto
            ELSE m.monto
        END
    ), 0) AS saldo,
    COALESCE(SUM(m.monto) FILTER (WHERE m.tipo_movimiento = 1), 0) AS total_cargos,
    COALESCE(SUM(m.monto) FILTER (WHERE m.tipo_movimiento = 2), 0) AS total_abonos,
    MAX(m.fecha_creacion) FILTER (WHERE m.tipo_movimiento = 2) AS ultimo_abono
FROM cli_persona p
LEFT JOIN cli_convenio c ON c.id = p.id_convenio
LEFT JOIN cxc_movimiento m ON m.id_persona = p.id AND m.estado = 1
WHERE p.es_cliente = TRUE AND p.estado = 1
GROUP BY p.id, p.id_empresa, p.nombres, p.apellido_paterno, p.razon_social, p.num_documento,
         p.id_convenio, c.nombre, c.limite_credito;

-- ---------------------------------------------------------------------------
-- Vista de saldos CxP: expone id_empresa
-- ---------------------------------------------------------------------------
DROP VIEW IF EXISTS vw_cxp_saldo_proveedor;
CREATE VIEW vw_cxp_saldo_proveedor AS
SELECT
    p.id AS id_persona,
    p.id_empresa,
    COALESCE(
        NULLIF(TRIM(COALESCE(p.nombres, '') || ' ' || COALESCE(p.apellido_paterno, '')), ''),
        p.razon_social
    ) AS nombre,
    p.num_documento,
    COALESCE(SUM(
        CASE
            WHEN m.tipo_movimiento = 1 THEN m.monto
            WHEN m.tipo_movimiento = 2 THEN -m.monto
            ELSE m.monto
        END
    ), 0) AS saldo,
    COALESCE(SUM(m.monto) FILTER (WHERE m.tipo_movimiento = 1), 0) AS total_cargos,
    COALESCE(SUM(m.monto) FILTER (WHERE m.tipo_movimiento = 2), 0) AS total_abonos,
    MAX(m.fecha_movimiento) FILTER (WHERE m.tipo_movimiento = 2) AS ultimo_abono
FROM cli_persona p
LEFT JOIN cxp_movimiento m ON m.id_persona = p.id AND m.estado = 1
WHERE p.es_proveedor = TRUE AND p.estado = 1
GROUP BY p.id, p.id_empresa, p.nombres, p.apellido_paterno, p.razon_social, p.num_documento;

CREATE OR REPLACE VIEW vw_ventas_por_medio AS
SELECT
    date_trunc('day', p.fecha_creacion)::date AS fecha,
    p.medio_pago,
    COUNT(*) AS operaciones,
    SUM(p.monto) AS total
FROM ven_pago p
WHERE p.estado = 1
GROUP BY 1, 2;

CREATE OR REPLACE VIEW vw_platos_rotacion AS
SELECT
    pr.id AS id_producto,
    pr.nombre,
    pr.tipo_producto,
    SUM(d.cantidad) AS unidades_vendidas,
    SUM(d.monto_subtotal) AS monto_vendido
FROM ven_pedido_detalle d
JOIN ven_pedido pe ON pe.id = d.id_pedido
JOIN pro_producto pr ON pr.id = d.id_producto
WHERE d.estado = 1
  AND d.tipo_linea = 1
  AND pe.estado_pedido = 4
GROUP BY pr.id, pr.nombre, pr.tipo_producto;

-- =============================================================================
-- TRIGGERS fecha_modificacion (tablas con esa columna)
-- =============================================================================

DO $$
DECLARE
    t TEXT;
BEGIN
    FOR t IN
        SELECT c.table_name
        FROM information_schema.columns c
        JOIN information_schema.tables tb
          ON tb.table_schema = c.table_schema
         AND tb.table_name = c.table_name
        WHERE c.table_schema = current_schema()
          AND c.column_name = 'fecha_modificacion'
          AND tb.table_type = 'BASE TABLE'
          -- Sin este trigger en la BD: alm_movimiento(_detalle) la actualiza alm_proteger_historial.
          AND c.table_name NOT IN ('alm_movimiento', 'alm_movimiento_detalle', 'pro_tipo_producto',
                                   'ven_aviso_cocina', 'ven_pedido_reserva_insumo')
    LOOP
        -- EXECUTE en PL/pgSQL admite una sola sentencia.
        EXECUTE format('DROP TRIGGER IF EXISTS trg_%I_mod ON %I', t, t);
        EXECUTE format(
            'CREATE TRIGGER trg_%I_mod
             BEFORE UPDATE ON %I
             FOR EACH ROW
             EXECUTE PROCEDURE fn_set_fecha_modificacion()',
            t, t
        );
    END LOOP;
END;
$$;

-- =============================================================================
-- SEMILLA MÍNIMA (catálogos para arrancar el API)
-- =============================================================================

-- Los catálogos de cada empresa (cliente genérico, categorías de gasto) los
-- crea gen_crear_catalogos_empresa al registrar la empresa; aquí se completan
-- para las empresas que ya existen.

INSERT INTO gen_lista (codigo, nombre, descripcion) VALUES
    ('PRODUCTO_TIPO', 'Tipo de producto', 'Clasificación de ítems'),
    ('ALMACEN_TIPO', 'Tipo de almacén', 'Crudo vs producción'),
    ('ESTACION_TIPO', 'Tipo de estación', 'Cocina, barra, caja'),
    ('KARDEX_TIPO', 'Tipo movimiento kardex', NULL),
    ('PEDIDO_TIPO', 'Tipo de pedido', NULL),
    ('PEDIDO_ESTADO', 'Estado de pedido', NULL),
    ('MESA_ESTADO', 'Estado de mesa', NULL),
    ('MEDIO_PAGO', 'Medio de pago', NULL),
    ('COMPROBANTE_TIPO', 'Tipo comprobante', NULL),
    ('LINEA_TIPO', 'Tipo línea de pedido', NULL),
    ('PREP_ESTADO', 'Estado preparación', NULL),
    ('SUNAT_ESTADO', 'Estado SUNAT', NULL),
    ('SUNAT_AMBIENTE', 'Ambiente SUNAT', 'Beta (pruebas) o producción'),
    ('SUNAT_FORMA_ENVIO', 'Forma de envío SUNAT', 'Individual o resumen diario'),
    ('PERSONA_TIPO', 'Tipo persona', NULL),
    ('DOCUMENTO_TIPO', 'Tipo documento identidad', NULL),
    ('SALIDA_DESTINO', 'Destino salida almacén', NULL),
    ('TURNO_ESTADO', 'Estado turno caja', NULL),
    ('CAJA_MOV_TIPO', 'Ingreso/egreso caja', NULL),
    ('PROD_TIPO', 'Tipo orden producción', NULL),
    ('REQ_ESTADO', 'Estado requerimiento cocina', NULL),
    ('ALM_TIPO_MOVIMIENTO', 'Tipos de movimiento de inventario', 'Entrada, salida, traslado o ajuste'),
    ('ALM_MOTIVO_MOVIMIENTO', 'Motivos de movimiento de inventario', 'valor_entero = tipo de movimiento al que aplica'),
    ('SUNAT_TIPO_LOTE', 'Tipo de lote SUNAT', 'Resumen diario de boletas o comunicación de baja')
ON CONFLICT (codigo) DO NOTHING;

INSERT INTO gen_lista_opcion (id_lista, codigo, nombre, valor_entero, orden)
SELECT l.id, v.codigo, v.nombre, v.valor, v.orden
FROM gen_lista l
JOIN (
    VALUES
    ('PRODUCTO_TIPO', 'INSUMO_CRUDO', 'Insumo crudo / almacén', 1, 1), /*No tienen receta, se compran y se venden tal cual.*/
    ('PRODUCTO_TIPO', 'INSUMO_PROCESADO', 'Insumo procesado / receta', 2, 2),
    ('PRODUCTO_TIPO', 'PLATO_CARTA', 'Plato a la carta', 3, 3),
    ('PRODUCTO_TIPO', 'PLATO_MENU', 'Plato de menú', 4, 4),
    ('PRODUCTO_TIPO', 'TRAGO', 'Trago preparado', 5, 5),
    ('PRODUCTO_TIPO', 'BEBIDA_UNITARIA', 'Bebida por unidad (botella, lata)', 6, 6),
    ('PRODUCTO_TIPO', 'ADICIONAL', 'Adicional', 7, 7),
    ('ALMACEN_TIPO', 'CRUDO', 'Almacén de insumos', 1, 1),
    ('ALMACEN_TIPO', 'PRODUCCION_COCINA', 'Producción cocina', 2, 2),
    ('ALMACEN_TIPO', 'PRODUCCION_BARRA', 'Producción barra', 3, 3),
    ('ESTACION_TIPO', 'COCINA', 'Cocina', 1, 1),
    ('ESTACION_TIPO', 'BARRA', 'Barra', 2, 2),
    ('ESTACION_TIPO', 'CAJA', 'Caja / administración', 3, 3),
    ('KARDEX_TIPO', 'COMPRA', 'Compra / ingreso almacén', 1, 1),
    ('KARDEX_TIPO', 'SALIDA_ALMACEN', 'Salida de almacén crudo', 2, 2),
    ('KARDEX_TIPO', 'PRODUCCION', 'Ingreso por producción', 3, 3),
    ('KARDEX_TIPO', 'VENTA', 'Salida por venta / receta', 4, 4),
    ('KARDEX_TIPO', 'TRASLADO_SALIDA', 'Traslado salida', 5, 5),
    ('KARDEX_TIPO', 'TRASLADO_ENTRADA', 'Traslado entrada', 6, 6),
    ('KARDEX_TIPO', 'AJUSTE_MAS', 'Ajuste positivo', 7, 7),
    ('KARDEX_TIPO', 'AJUSTE_MENOS', 'Ajuste negativo / merma', 8, 8),
    ('KARDEX_TIPO', 'ANULACION_VENTA', 'Reverso por anulación', 9, 9),
    ('PEDIDO_TIPO', 'MESA', 'Atención en mesa', 1, 1),
    ('PEDIDO_TIPO', 'LLEVAR', 'Para llevar', 2, 2),
    ('PEDIDO_TIPO', 'DELIVERY', 'Delivery', 3, 3),
    ('PEDIDO_ESTADO', 'ABIERTO', 'Abierto', 1, 1),
    ('PEDIDO_ESTADO', 'COMANDADO', 'Comandado', 2, 2),
    ('PEDIDO_ESTADO', 'POR_COBRAR', 'Por cobrar', 3, 3),
    ('PEDIDO_ESTADO', 'PAGADO', 'Pagado', 4, 4),
    ('PEDIDO_ESTADO', 'ANULADO', 'Anulado', 5, 5),
    ('MESA_ESTADO', 'LIBRE', 'Libre', 1, 1),
    ('MESA_ESTADO', 'OCUPADA', 'Ocupada', 2, 2),
    ('MESA_ESTADO', 'POR_COBRAR', 'Por cobrar', 3, 3),
    ('MESA_ESTADO', 'INHABILITADA', 'Inhabilitada', 4, 4),
    ('MEDIO_PAGO', 'EFECTIVO', 'Efectivo', 1, 1),
    ('MEDIO_PAGO', 'YAPE', 'Yape', 2, 2),
    ('MEDIO_PAGO', 'TARJETA', 'Visa / tarjeta', 3, 3),
    ('MEDIO_PAGO', 'CREDITO', 'Crédito / descuento consorcio', 4, 4),
    ('MEDIO_PAGO', 'TRANSFERENCIA', 'Transferencia', 5, 5),
    ('COMPROBANTE_TIPO', 'BOLETA', 'Boleta', 1, 1),
    ('COMPROBANTE_TIPO', 'FACTURA', 'Factura', 2, 2),
    ('COMPROBANTE_TIPO', 'NOTA_VENTA', 'Nota de venta', 3, 3),
    ('COMPROBANTE_TIPO', 'NOTA_CREDITO', 'Nota de crédito', 4, 4),
    ('LINEA_TIPO', 'NORMAL', 'Normal', 1, 1),
    ('LINEA_TIPO', 'CORTESIA', 'Cortesía', 2, 2),
    ('LINEA_TIPO', 'ANULADO', 'Anulado', 3, 3),
    ('PREP_ESTADO', 'PENDIENTE', 'Pendiente', 1, 1),
    ('PREP_ESTADO', 'ENVIADO', 'Enviado', 2, 2),
    ('PREP_ESTADO', 'EN_PREP', 'En preparación', 3, 3),
    ('PREP_ESTADO', 'LISTO', 'Listo', 4, 4),
    ('PREP_ESTADO', 'ENTREGADO', 'Entregado', 5, 5),
    ('PREP_ESTADO', 'ANULADO', 'Anulado', 6, 6),
    ('SUNAT_ESTADO', 'PENDIENTE', 'Pendiente', 1, 1),
    ('SUNAT_ESTADO', 'ACEPTADO', 'Aceptado', 2, 2),
    ('SUNAT_ESTADO', 'RECHAZADO', 'Rechazado', 3, 3),
    ('SUNAT_ESTADO', 'ANULADO', 'Anulado', 4, 4),
    ('SUNAT_ESTADO', 'NO_APLICA', 'No se envía', 0, 0),
    ('SUNAT_ESTADO', 'EN_PROCESO', 'En proceso', 5, 5),
    ('SUNAT_AMBIENTE', 'BETA', 'Beta (pruebas)', 1, 1),
    ('SUNAT_AMBIENTE', 'PRODUCCION', 'Producción', 2, 2),
    ('SUNAT_FORMA_ENVIO', 'INDIVIDUAL', 'Individual', 1, 1),
    ('SUNAT_FORMA_ENVIO', 'RESUMEN', 'Resumen diario', 2, 2),
    ('PERSONA_TIPO', 'NATURAL', 'Persona natural', 1, 1),
    ('PERSONA_TIPO', 'JURIDICA', 'Persona jurídica', 2, 2),
    ('DOCUMENTO_TIPO', 'DNI', 'DNI', 1, 1),
    ('DOCUMENTO_TIPO', 'RUC', 'RUC', 6, 2),
    ('DOCUMENTO_TIPO', 'CE', 'Carné extranjería', 4, 3),
    ('DOCUMENTO_TIPO', 'PASAPORTE', 'Pasaporte', 7, 4),
    ('SALIDA_DESTINO', 'COCINA', 'Cocina', 1, 1),
    ('SALIDA_DESTINO', 'BARRA', 'Barra', 2, 2),
    ('TURNO_ESTADO', 'ABIERTO', 'Abierto', 1, 1),
    ('TURNO_ESTADO', 'CERRADO', 'Cerrado', 2, 2),
    ('TURNO_ESTADO', 'EN_CORRECCION', 'En corrección', 3, 3),
    ('CAJA_MOV_TIPO', 'INGRESO', 'Ingreso', 1, 1),
    ('CAJA_MOV_TIPO', 'EGRESO', 'Egreso', 2, 2),
    ('PROD_TIPO', 'COCINA', 'Producción cocina', 1, 1),
    ('PROD_TIPO', 'BARRA', 'Producción barra (onzas)', 2, 2),
    ('REQ_ESTADO', 'SOLICITADO', 'Solicitado', 1, 1),
    ('REQ_ESTADO', 'ATENDIDO', 'Atendido (salida de almacén)', 2, 2),
    ('REQ_ESTADO', 'PRODUCIDO', 'Producido (ingreso recetario)', 3, 3),
    ('ALM_TIPO_MOVIMIENTO', 'ENTRADA', 'Entrada', 1, 1),
    ('ALM_TIPO_MOVIMIENTO', 'SALIDA', 'Salida', 2, 2),
    ('ALM_TIPO_MOVIMIENTO', 'TRASLADO', 'Traslado', 3, 3),
    ('ALM_TIPO_MOVIMIENTO', 'AJUSTE', 'Ajuste', 4, 4),
    ('ALM_MOTIVO_MOVIMIENTO', 'COMPRA', 'Compra', 1, 1),
    ('ALM_MOTIVO_MOVIMIENTO', 'PRODUCCION_ENTRADA', 'Ingreso de producción', 1, 2),
    ('ALM_MOTIVO_MOVIMIENTO', 'DEVOLUCION_INTERNA', 'Devolución interna', 1, 3),
    ('ALM_MOTIVO_MOVIMIENTO', 'DEVOLUCION_CLIENTE', 'Devolución de cliente', 1, 4),
    ('ALM_MOTIVO_MOVIMIENTO', 'SALDO_INICIAL', 'Saldo inicial', 1, 5),
    ('ALM_MOTIVO_MOVIMIENTO', 'PRODUCCION_CONSUMO', 'Consumo de producción', 2, 6),
    ('ALM_MOTIVO_MOVIMIENTO', 'VENTA', 'Entrega de venta', 2, 7),
    ('ALM_MOTIVO_MOVIMIENTO', 'CONSUMO_COCINA', 'Consumo de cocina', 2, 8),
    ('ALM_MOTIVO_MOVIMIENTO', 'CONSUMO_BARRA', 'Consumo de barra', 2, 9),
    ('ALM_MOTIVO_MOVIMIENTO', 'MERMA', 'Merma', 2, 10),
    ('ALM_MOTIVO_MOVIMIENTO', 'VENCIMIENTO', 'Vencimiento', 2, 11),
    ('ALM_MOTIVO_MOVIMIENTO', 'DETERIORO', 'Deterioro', 2, 12),
    ('ALM_MOTIVO_MOVIMIENTO', 'DEVOLUCION_PROVEEDOR', 'Devolución al proveedor', 2, 13),
    ('ALM_MOTIVO_MOVIMIENTO', 'CONSUMO_PERSONAL', 'Consumo del personal', 2, 14),
    ('ALM_MOTIVO_MOVIMIENTO', 'CORTESIA', 'Cortesía', 2, 15),
    ('ALM_MOTIVO_MOVIMIENTO', 'ABASTECIMIENTO_INTERNO', 'Abastecimiento interno', 3, 16),
    ('ALM_MOTIVO_MOVIMIENTO', 'TRANSFERENCIA_SUCURSAL', 'Transferencia entre sucursales', 3, 17),
    ('ALM_MOTIVO_MOVIMIENTO', 'CONTEO_FISICO', 'Conteo físico', 4, 18),
    ('ALM_MOTIVO_MOVIMIENTO', 'CORRECCION_REGISTRO', 'Corrección de registro', 4, 19),
    ('SUNAT_TIPO_LOTE', 'RESUMEN', 'Resumen diario', 1, 1),
    ('SUNAT_TIPO_LOTE', 'BAJA', 'Comunicación de baja', 2, 2)
) AS v(lista, codigo, nombre, valor, orden) ON v.lista = l.codigo
ON CONFLICT (id_lista, codigo) DO NOTHING;

INSERT INTO gen_condicion_pago (codigo, nombre, dias_credito) VALUES
    ('CONTADO', 'Contado', 0),
    ('CREDITO_15', 'Crédito quincenal', 15),
    ('CREDITO_30', 'Crédito 30 días', 30)
ON CONFLICT (codigo) DO NOTHING;

INSERT INTO cli_convenio (id_empresa, nombre, id_condicion_pago, limite_credito, corte_quincenal)
SELECT e.id, v.nombre, c.id, 0, TRUE
FROM (VALUES ('GVR'), ('4G'), ('ApuSalud'), ('Jurisconta')) AS v(nombre)
JOIN gen_condicion_pago c ON c.codigo = 'CREDITO_15'
CROSS JOIN gen_empresa e
WHERE NOT EXISTS (
    SELECT 1 FROM cli_convenio existente
    WHERE existente.id_empresa = e.id AND existente.nombre = v.nombre
);

INSERT INTO pro_unidad_medida (codigo, codigo_sunat, nombre, simbolo, es_fraccionable) VALUES
    ('NIU', 'NIU', 'Unidad', 'und', FALSE),
    ('KG',  'KGM', 'Kilogramo', 'kg', TRUE),
    ('G',   'GRM', 'Gramo', 'g', TRUE),
    ('L',   'LTR', 'Litro', 'L', TRUE),
    ('ML',  'MLT', 'Mililitro', 'ml', TRUE),
    ('OZ',  NULL,  'Onza', 'oz', TRUE),
    ('DASH', NULL, 'Dash (~0.5 oz)', 'dash', TRUE),
    ('PORC', NULL, 'Porción', 'pzc', FALSE),
    ('PRESA', NULL, 'Presa', 'presa', FALSE),
    ('POTE', NULL, 'Pote / porción salsa', 'pote', FALSE),
    ('BOT', NULL,  'Botella', 'bot', FALSE),
    ('CAJA', NULL, 'Caja', 'caja', FALSE),
    ('SACO', NULL, 'Saco', 'saco', FALSE),
    ('PLANCHA', NULL, 'Plancha', 'plancha', FALSE),
    ('DAMA', NULL, 'Damajuana 3.8 L', 'dama', FALSE)
ON CONFLICT (codigo) DO NOTHING;

INSERT INTO pro_unidad_conversion (id_unidad_origen, id_unidad_destino, factor)
SELECT o.id, d.id, v.factor
FROM (VALUES
    ('KG', 'G', 1000),
    ('L', 'ML', 1000),
    ('BOT', 'ML', 750),
    ('BOT', 'OZ', 25.3605),
    ('OZ', 'ML', 29.5735),
    ('DASH', 'OZ', 0.5),
    ('CAJA', 'BOT', 12),
    ('DAMA', 'ML', 3800),
    ('DAMA', 'OZ', 128.494)
) AS v(origen, destino, factor)
JOIN pro_unidad_medida o ON o.codigo = v.origen
JOIN pro_unidad_medida d ON d.codigo = v.destino
ON CONFLICT (id_unidad_origen, id_unidad_destino) DO NOTHING;

-- Roles base del sistema: globales (id_empresa NULL), visibles para toda empresa.
INSERT INTO auth_rol (codigo, nombre, descripcion)
SELECT v.codigo, v.nombre, v.descripcion
FROM (VALUES
    ('ADMIN', 'Administración', 'Control total, reportes, crédito, almacén'),
    ('CAJERO', 'Caja', 'Cobro, comprobantes, turno de caja'),
    ('MOZO', 'Mozo', 'Toma de pedidos y comandas'),
    ('CHEF', 'Cocina', 'KDS, producción, alertas de receta'),
    ('BARMAN', 'Barra', 'Comandas de tragos y stock de onzas')
) AS v(codigo, nombre, descripcion)
WHERE NOT EXISTS (
    SELECT 1 FROM auth_rol r
    WHERE r.codigo = v.codigo AND r.id_empresa IS NULL
);

INSERT INTO gen_pais (nombre, codigo_iso)
VALUES ('Perú', 'PE')
ON CONFLICT (codigo_iso) DO NOTHING;


-- Categorias base de gastos administrativos (M16), por empresa.
-- Son las que el cliente nombro en la reunion. Puede crear mas desde el sistema.
-- Sin código: se identifican por nombre, así que el NOT EXISTS reemplaza al
-- ON CONFLICT para que el script siga siendo re-ejecutable.
INSERT INTO gad_categoria (id_empresa, nombre, tipo_gasto, orden)
SELECT e.id, v.nombre, v.tipo_gasto, v.orden
FROM (VALUES
    ('Alquiler del local',   1, 1),
    ('Servicios basicos',    1, 2),
    ('Sistemas y software',  1, 3),
    ('Mantenimiento',        2, 4),
    ('Utiles de oficina',    2, 5),
    ('Otros gastos',         2, 6)
) AS v(nombre, tipo_gasto, orden)
CROSS JOIN gen_empresa e
WHERE NOT EXISTS (
    SELECT 1 FROM gad_categoria c
    WHERE c.id_empresa = e.id AND c.id_categoria_padre IS NULL AND c.nombre = v.nombre
);

-- Subcategorias de servicios basicos: el cliente los nombra por separado
-- (luz, agua, internet) y quiere verlos desglosados en el reporte mensual.
INSERT INTO gad_categoria (id_empresa, id_categoria_padre, nombre, tipo_gasto, orden)
SELECT p.id_empresa, p.id, v.nombre, 1, v.orden
FROM (VALUES
    ('Luz',      1),
    ('Agua',     2),
    ('Internet', 3)
) AS v(nombre, orden)
JOIN gad_categoria p ON p.id_categoria_padre IS NULL AND p.nombre = 'Servicios basicos'
WHERE p.id_empresa IS NOT NULL
  AND NOT EXISTS (
      SELECT 1 FROM gad_categoria c
      WHERE c.id_categoria_padre = p.id AND c.nombre = v.nombre
  );

-- Categorias de gasto diario (M14), por empresa.
-- Son exactamente las de la hoja fisica de "Requerimiento Diario" que el
-- cliente mostro en la reunion, en el mismo orden.
INSERT INTO gdo_categoria (id_empresa, codigo, nombre, orden)
SELECT e.id, v.codigo, v.nombre, v.orden
FROM (VALUES
    ('PROCESADOS',    'Procesados',            1),
    ('ABARROTES',     'Abarrotes',             2),
    ('VERDURAS',      'Verduras y Frutas',     3),
    ('CARNES',        'Carnes y Pollo',        4),
    ('PESCADOS',      'Pescados y Mariscos',   5),
    ('DESCARTABLES',  'Descartables',          6),
    ('ASEO',          'Aseo y Limpieza',       7),
    ('LICORES',       'Licores y Gaseosas',    8),
    ('OTROS_GDO',     'Otros',                 9)
) AS v(codigo, nombre, orden)
CROSS JOIN gen_empresa e
ON CONFLICT ON CONSTRAINT uq_gdo_categoria_empresa_codigo DO NOTHING;

-- =============================================================================
-- CUENTAS BANCARIAS (columnas, libro de movimientos y listas)
-- Funciones y triggers: instalar_cuentas_bancarias.sql
-- =============================================================================

-- 1. Cuentas de la empresa (la tabla ya existía, sin uso).
ALTER TABLE gen_cuenta_bancaria ADD COLUMN IF NOT EXISTS nombre VARCHAR(100);
ALTER TABLE gen_cuenta_bancaria ADD COLUMN IF NOT EXISTS saldo_inicial NUMERIC(12, 2) NOT NULL DEFAULT 0;
ALTER TABLE gen_cuenta_bancaria ADD COLUMN IF NOT EXISTS fecha_inicio DATE NOT NULL DEFAULT CURRENT_DATE;
ALTER TABLE gen_cuenta_bancaria ADD COLUMN IF NOT EXISTS recibe_yape BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE gen_cuenta_bancaria ADD COLUMN IF NOT EXISTS recibe_tarjeta BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE gen_cuenta_bancaria ADD COLUMN IF NOT EXISTS recibe_transferencia BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE gen_cuenta_bancaria ADD COLUMN IF NOT EXISTS comision_tarjeta NUMERIC(5, 2) NOT NULL DEFAULT 0;
UPDATE gen_cuenta_bancaria SET nombre = numero_cuenta WHERE nombre IS NULL;
ALTER TABLE gen_cuenta_bancaria ALTER COLUMN nombre SET NOT NULL;

DO $mig$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'ck_cuenta_bancaria_comision') THEN
        ALTER TABLE gen_cuenta_bancaria
            ADD CONSTRAINT ck_cuenta_bancaria_comision CHECK (comision_tarjeta BETWEEN 0 AND 100);
    END IF;
END $mig$;

-- Cada medio apunta a una sola cuenta activa de la empresa.
CREATE UNIQUE INDEX IF NOT EXISTS uq_cuenta_bancaria_yape
    ON gen_cuenta_bancaria (id_empresa) WHERE estado = 1 AND recibe_yape;
CREATE UNIQUE INDEX IF NOT EXISTS uq_cuenta_bancaria_tarjeta
    ON gen_cuenta_bancaria (id_empresa) WHERE estado = 1 AND recibe_tarjeta;
CREATE UNIQUE INDEX IF NOT EXISTS uq_cuenta_bancaria_transferencia
    ON gen_cuenta_bancaria (id_empresa) WHERE estado = 1 AND recibe_transferencia;

COMMENT ON COLUMN gen_cuenta_bancaria.saldo_inicial IS 'Saldo que tenía el banco al crear la cuenta en el sistema.';
COMMENT ON COLUMN gen_cuenta_bancaria.fecha_inicio IS 'Los movimientos con fecha anterior no cuentan para el saldo.';
COMMENT ON COLUMN gen_cuenta_bancaria.comision_tarjeta IS 'Porcentaje que descuenta el banco por cada venta con tarjeta.';

-- 2. Libro de movimientos. El saldo no se guarda: se calcula con ban_calcular_saldo.
CREATE TABLE IF NOT EXISTS gen_cuenta_bancaria_movimiento (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_cuenta_bancaria      BIGINT       NOT NULL,
    tipo_movimiento         SMALLINT     NOT NULL,
    origen                  VARCHAR(20)  NOT NULL,
    id_origen               BIGINT,
    medio_pago              SMALLINT,
    monto                   NUMERIC(12, 2) NOT NULL,
    comision_porcentaje     NUMERIC(5, 2),
    fecha_movimiento        DATE         NOT NULL,
    motivo                  VARCHAR(255) NOT NULL,
    num_operacion           VARCHAR(50),
    estado                  SMALLINT     NOT NULL DEFAULT 1,
    id_usuario_creacion     BIGINT,
    id_usuario_modificacion BIGINT,
    fecha_creacion          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_cuenta_bancaria_mov_tipo CHECK (tipo_movimiento IN (1, 2)),
    CONSTRAINT ck_cuenta_bancaria_mov_monto CHECK (monto > 0),
    CONSTRAINT ck_cuenta_bancaria_mov_origen CHECK (origen IN ('VENTA', 'VENTA_COMISION', 'CXC', 'CXP',
        'GASTO_ADM', 'PLANILLA', 'COMPRA_DIA', 'MANUAL')),
    CONSTRAINT fk_cuenta_bancaria_mov_cuenta FOREIGN KEY (id_cuenta_bancaria) REFERENCES gen_cuenta_bancaria (id),
    CONSTRAINT fk_cuenta_bancaria_mov_usr_creacion FOREIGN KEY (id_usuario_creacion) REFERENCES auth_usuario (id) ON DELETE SET NULL,
    CONSTRAINT fk_cuenta_bancaria_mov_usr_modificacion FOREIGN KEY (id_usuario_modificacion) REFERENCES auth_usuario (id) ON DELETE SET NULL
);

-- Una operación nunca cuenta dos veces.
CREATE UNIQUE INDEX IF NOT EXISTS uq_cuenta_bancaria_mov_origen
    ON gen_cuenta_bancaria_movimiento (origen, id_origen) WHERE id_origen IS NOT NULL;
CREATE INDEX IF NOT EXISTS ix_cuenta_bancaria_mov_cuenta
    ON gen_cuenta_bancaria_movimiento (id_cuenta_bancaria, fecha_movimiento, id);

COMMENT ON TABLE gen_cuenta_bancaria_movimiento IS
    'Ingresos (1) y salidas (2) de cada cuenta. Los de otros módulos los escriben los triggers trg_ban_*.';

-- 3. Listas de los formularios.
INSERT INTO gen_lista (codigo, nombre, descripcion) VALUES
    ('BANCO', 'Banco', 'Bancos de las cuentas de la empresa'),
    ('CUENTA_BANCARIA_TIPO', 'Tipo de cuenta bancaria', NULL)
ON CONFLICT (codigo) DO NOTHING;

INSERT INTO gen_lista_opcion (id_lista, codigo, nombre, valor_entero, orden)
SELECT l.id, v.codigo, v.nombre, v.valor, v.valor
FROM (VALUES
    ('BANCO', 'BCP', 'BCP', 1),
    ('BANCO', 'INTERBANK', 'Interbank', 2),
    ('BANCO', 'BBVA', 'BBVA', 3),
    ('BANCO', 'SCOTIABANK', 'Scotiabank', 4),
    ('BANCO', 'NACION', 'Banco de la Nación', 5),
    ('BANCO', 'BANBIF', 'BanBif', 6),
    ('BANCO', 'PICHINCHA', 'Pichincha', 7),
    ('BANCO', 'OTRO', 'Otro', 99),
    ('CUENTA_BANCARIA_TIPO', 'AHORROS', 'Ahorros', 1),
    ('CUENTA_BANCARIA_TIPO', 'CORRIENTE', 'Corriente', 2)
) AS v(lista, codigo, nombre, valor)
JOIN gen_lista l ON l.codigo = v.lista
ON CONFLICT (id_lista, codigo) DO NOTHING;

DROP TRIGGER IF EXISTS trg_gen_cuenta_bancaria_movimiento_mod ON gen_cuenta_bancaria_movimiento;
CREATE TRIGGER trg_gen_cuenta_bancaria_movimiento_mod
BEFORE UPDATE ON gen_cuenta_bancaria_movimiento
FOR EACH ROW
EXECUTE FUNCTION fn_set_fecha_modificacion();

-- =============================================================================
-- FIN
-- =============================================================================

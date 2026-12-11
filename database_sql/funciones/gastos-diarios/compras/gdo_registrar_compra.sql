-- Registra una compra completa: cabecera del comprobante y sus ítems, en un solo paso.
-- Reemplaza a gdo_abrir_dia + gdo_agregar_linea.
--
--   p_cabecera = { fecha_compra, tipo_comprobante (1 boleta, 2 factura, 3 sin comprobante),
--                  serie?, numero?, id_proveedor?, forma_pago (1 efectivo, 2 Yape, 3 crédito, 5 transferencia),
--                  id_turno?, observacion? }
--   p_items    = [{ id_insumo? | id_producto?, id_almacen?, id_unidad_medida?,
--                   cantidad, importe, observacion? }]
--
-- El importe de cada ítem es el del comprobante; el costo unitario se calcula
-- (importe / cantidad, 4 decimales) y el total es la suma exacta de importes.
-- Productos de inventario: una ENTRADA por COMPRA con todos ellos. Crédito: un cargo en
-- CxP por el total. Efectivo: exige un turno que cubra la fecha. Si algo falla al
-- escribir no queda nada (ni compra, ni stock, ni deuda).
DROP FUNCTION IF EXISTS gdo_registrar_compra(JSONB, JSONB, BIGINT, BIGINT);
CREATE OR REPLACE FUNCTION gdo_registrar_compra(
    p_cabecera JSONB,
    p_items JSONB,
    p_id_usuario_auditoria BIGINT DEFAULT NULL,
    p_id_sucursal BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_fecha DATE;
    v_tipo SMALLINT;
    v_serie TEXT;
    v_numero TEXT;
    v_forma SMALLINT;
    v_id_proveedor BIGINT;
    v_nombre_proveedor VARCHAR;
    v_id_turno BIGINT;
    v_observacion VARCHAR(255);
    v_comprobante TEXT;
    v_id_empresa BIGINT;
    v_existente DATE;
    v_candidatos JSONB;
    v_item JSONB;
    v_n INTEGER;
    v_prefijo TEXT;
    v_validos JSONB := '[]'::JSONB;
    v_id_insumo BIGINT;
    v_id_producto BIGINT;
    v_id_almacen BIGINT;
    v_id_unidad BIGINT;
    v_cantidad NUMERIC;
    v_importe NUMERIC;
    v_producto RECORD;
    v_id BIGINT;
    v_total NUMERIC(12,2);
    v_cantidad_items INTEGER;
    v_productos JSONB;
    v_id_mov BIGINT;
    v_cargo JSONB;
    v_estado_turno SMALLINT;
BEGIN
    SET TIME ZONE 'America/Lima';

    IF p_cabecera IS NULL OR jsonb_typeof(p_cabecera) <> 'object' THEN
        RETURN json_build_object('error', 'Faltan los datos de la compra', 'registro', NULL);
    END IF;

    IF p_id_sucursal IS NOT NULL THEN
        SELECT id_empresa INTO v_id_empresa FROM gen_sucursal WHERE id = p_id_sucursal AND estado = 1;
        IF NOT FOUND THEN
            RETURN json_build_object('error', 'La sucursal indicada no existe o está inactiva', 'registro', NULL);
        END IF;
    END IF;

    -- 1. Fecha de compra: obligatoria y no futura.
    BEGIN
        v_fecha := NULLIF(TRIM(p_cabecera->>'fecha_compra'), '')::DATE;
    EXCEPTION WHEN OTHERS THEN
        RETURN json_build_object('error', 'La fecha de compra no es válida', 'registro', NULL);
    END;

    IF v_fecha IS NULL THEN
        RETURN json_build_object('error', 'Indique la fecha de compra', 'registro', NULL);
    END IF;

    IF v_fecha > CURRENT_DATE THEN
        RETURN json_build_object('error', 'La fecha de compra no puede ser futura', 'registro', NULL);
    END IF;

    -- 2. Comprobante: serie y número en mayúsculas y sin espacios.
    BEGIN
        v_tipo := NULLIF(TRIM(p_cabecera->>'tipo_comprobante'), '')::SMALLINT;
    EXCEPTION WHEN OTHERS THEN
        v_tipo := NULL;
    END;

    IF v_tipo IS NULL OR v_tipo NOT IN (1, 2, 3) THEN
        RETURN json_build_object(
            'error', 'El tipo de comprobante debe ser boleta, factura o sin comprobante',
            'registro', NULL
        );
    END IF;

    v_serie := NULLIF(UPPER(regexp_replace(COALESCE(p_cabecera->>'serie', ''), '\s', '', 'g')), '');
    v_numero := NULLIF(UPPER(regexp_replace(COALESCE(p_cabecera->>'numero', ''), '\s', '', 'g')), '');

    IF v_tipo IN (1, 2) AND (v_serie IS NULL OR v_numero IS NULL) THEN
        RETURN json_build_object('error', 'Indique la serie y el número del comprobante', 'registro', NULL);
    END IF;

    IF length(v_serie) > 10 OR length(v_numero) > 20 THEN
        RETURN json_build_object(
            'error', 'La serie admite hasta 10 caracteres y el número hasta 20',
            'registro', NULL
        );
    END IF;

    v_comprobante := CASE WHEN v_serie IS NOT NULL AND v_numero IS NOT NULL
                          THEN v_serie || '-' || v_numero END;

    BEGIN
        v_forma := NULLIF(TRIM(p_cabecera->>'forma_pago'), '')::SMALLINT;
    EXCEPTION WHEN OTHERS THEN
        v_forma := NULL;
    END;

    IF v_forma IS NULL OR v_forma NOT IN (1, 2, 3, 5) THEN
        RETURN json_build_object('error', 'La forma de pago debe ser efectivo, Yape, transferencia o crédito', 'registro', NULL);
    END IF;

    -- 3. Proveedor: opcional, obligatorio a crédito; activo y de la empresa de la sucursal.
    BEGIN
        v_id_proveedor := NULLIF(TRIM(p_cabecera->>'id_proveedor'), '')::BIGINT;
    EXCEPTION WHEN OTHERS THEN
        RETURN json_build_object(
            'error', 'El proveedor indicado no existe o no está marcado como proveedor',
            'registro', NULL
        );
    END;

    IF v_forma = 3 AND v_id_proveedor IS NULL THEN
        RETURN json_build_object(
            'error', 'Una compra a crédito debe indicar a qué proveedor se le debe',
            'registro', NULL
        );
    END IF;

    IF v_id_proveedor IS NOT NULL THEN
        SELECT COALESCE(
                   NULLIF(TRIM(razon_social), ''),
                   NULLIF(TRIM(CONCAT_WS(' ', nombres, apellido_paterno, apellido_materno)), '')
               )
        INTO v_nombre_proveedor
        FROM cli_persona
        WHERE id = v_id_proveedor AND estado = 1 AND es_proveedor = TRUE
          AND (v_id_empresa IS NULL OR id_empresa = v_id_empresa);

        IF NOT FOUND THEN
            RETURN json_build_object(
                'error', 'El proveedor indicado no existe o no está marcado como proveedor',
                'registro', NULL
            );
        END IF;
    END IF;

    -- 4. Duplicado: boleta o factura vigente con la misma serie y número, del mismo
    --    proveedor (o de la misma sucursal si no hay proveedor).
    IF v_tipo IN (1, 2) THEN
        SELECT fecha_gasto INTO v_existente
        FROM gdo_gasto_dia
        WHERE estado = 1 AND tipo_comprobante = v_tipo AND serie = v_serie AND numero = v_numero
          AND CASE WHEN v_id_proveedor IS NOT NULL THEN id_proveedor = v_id_proveedor
                   ELSE id_proveedor IS NULL AND COALESCE(id_sucursal, 0) = COALESCE(p_id_sucursal, 0) END
        ORDER BY id
        LIMIT 1;

        IF FOUND THEN
            RETURN json_build_object(
                'error', 'Ese comprobante ya está registrado para '
                         || CASE WHEN v_id_proveedor IS NOT NULL THEN 'este proveedor' ELSE 'esta sucursal' END
                         || ' (compra del ' || TO_CHAR(v_existente, 'DD/MM/YYYY') || ')',
                'registro', NULL
            );
        END IF;
    END IF;

    -- 5. Ítems: las mismas reglas que tenía gdo_agregar_linea, ahora con importe.
    IF p_items IS NULL OR jsonb_typeof(p_items) <> 'array' OR jsonb_array_length(p_items) = 0 THEN
        RETURN json_build_object('error', 'La compra debe tener al menos un ítem', 'registro', NULL);
    END IF;

    FOR v_item, v_n IN
        SELECT e.value, e.ordinality FROM jsonb_array_elements(p_items) WITH ORDINALITY AS e
    LOOP
        v_prefijo := 'Ítem ' || v_n || ': ';

        IF jsonb_typeof(v_item) <> 'object' THEN
            RETURN json_build_object('error', v_prefijo || 'datos no válidos', 'registro', NULL);
        END IF;

        BEGIN
            v_id_insumo := NULLIF(TRIM(v_item->>'id_insumo'), '')::BIGINT;
            v_id_producto := NULLIF(TRIM(v_item->>'id_producto'), '')::BIGINT;
            v_id_almacen := NULLIF(TRIM(v_item->>'id_almacen'), '')::BIGINT;
            v_id_unidad := NULLIF(TRIM(v_item->>'id_unidad_medida'), '')::BIGINT;
        EXCEPTION WHEN OTHERS THEN
            RETURN json_build_object('error', v_prefijo || 'los datos del producto no son válidos', 'registro', NULL);
        END;

        BEGIN
            v_cantidad := ROUND(NULLIF(TRIM(v_item->>'cantidad'), '')::NUMERIC, 4);
        EXCEPTION WHEN OTHERS THEN
            RETURN json_build_object('error', v_prefijo || 'la cantidad no es válida', 'registro', NULL);
        END;

        BEGIN
            v_importe := ROUND(NULLIF(TRIM(v_item->>'importe'), '')::NUMERIC, 2);
        EXCEPTION WHEN OTHERS THEN
            RETURN json_build_object('error', v_prefijo || 'el importe no es válido', 'registro', NULL);
        END;

        IF (v_id_insumo IS NULL) = (v_id_producto IS NULL) THEN
            RETURN json_build_object(
                'error', v_prefijo || 'elija un producto del inventario o un insumo de la lista, no ambos',
                'registro', NULL
            );
        END IF;

        IF v_cantidad IS NULL OR v_cantidad <= 0 THEN
            RETURN json_build_object('error', v_prefijo || 'la cantidad debe ser mayor a cero', 'registro', NULL);
        END IF;

        IF v_cantidad >= 10000000000 THEN
            RETURN json_build_object('error', v_prefijo || 'la cantidad es demasiado grande', 'registro', NULL);
        END IF;

        IF v_importe IS NULL OR v_importe <= 0 THEN
            RETURN json_build_object('error', v_prefijo || 'el importe debe ser mayor a cero', 'registro', NULL);
        END IF;

        IF v_importe >= 10000000000 THEN
            RETURN json_build_object('error', v_prefijo || 'el importe es demasiado grande', 'registro', NULL);
        END IF;

        IF v_id_insumo IS NOT NULL THEN
            IF NOT EXISTS (
                SELECT 1 FROM gdo_insumo
                WHERE id = v_id_insumo AND estado = 1
                  AND (v_id_empresa IS NULL OR id_empresa = v_id_empresa)
            ) THEN
                RETURN json_build_object(
                    'error', v_prefijo || 'el insumo indicado no existe o está inactivo',
                    'registro', NULL
                );
            END IF;
            -- Un insumo no entra a ningún almacén.
            v_id_almacen := NULL;
        ELSE
            SELECT pr.nombre, pr.id_unidad_medida, pr.id_almacen_stock, pr.controla_stock,
                   COALESCE(tp.requiere_receta AND NOT tp.permite_stock_inicial, FALSE) AS solo_receta
            INTO v_producto
            FROM pro_producto pr
            LEFT JOIN pro_tipo_producto tp ON tp.id = pr.tipo_producto
            WHERE pr.id = v_id_producto AND pr.estado = 1
              AND (v_id_empresa IS NULL OR pr.id_empresa = v_id_empresa);

            IF NOT FOUND THEN
                RETURN json_build_object(
                    'error', v_prefijo || 'el producto indicado no existe o está inactivo',
                    'registro', NULL
                );
            END IF;

            IF NOT v_producto.controla_stock THEN
                RETURN json_build_object(
                    'error', v_prefijo || v_producto.nombre || ' no controla stock: regístrelo como insumo de la lista',
                    'registro', NULL
                );
            END IF;

            IF v_producto.solo_receta THEN
                RETURN json_build_object(
                    'error', v_prefijo || v_producto.nombre || ' se prepara con su receta, no se compra',
                    'registro', NULL
                );
            END IF;

            IF p_id_usuario_auditoria IS NULL THEN
                RETURN json_build_object('error', 'No se identificó al usuario que registra la compra', 'registro', NULL);
            END IF;

            v_id_unidad := v_producto.id_unidad_medida;

            -- Almacén: el elegido, si no el habitual del producto, si no el principal de crudos de la sucursal.
            v_id_almacen := COALESCE(v_id_almacen, v_producto.id_almacen_stock);
            IF v_id_almacen IS NULL THEN
                SELECT a.id INTO v_id_almacen
                FROM gen_almacen a
                WHERE a.estado = 1 AND a.tipo_almacen = 1
                  AND (p_id_sucursal IS NULL OR a.id_sucursal = p_id_sucursal)
                ORDER BY a.es_principal DESC, a.id
                LIMIT 1;
            END IF;

            IF v_id_almacen IS NULL OR NOT EXISTS (
                SELECT 1 FROM gen_almacen WHERE id = v_id_almacen AND estado = 1
                  AND (p_id_sucursal IS NULL OR id_sucursal = p_id_sucursal)
            ) THEN
                RETURN json_build_object(
                    'error', v_prefijo || 'indique un almacén activo de la sucursal donde ingresar la compra',
                    'registro', NULL
                );
            END IF;
        END IF;

        IF v_id_unidad IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM pro_unidad_medida WHERE id = v_id_unidad AND estado = 1
        ) THEN
            RETURN json_build_object('error', v_prefijo || 'la unidad de medida indicada no existe', 'registro', NULL);
        END IF;

        v_validos := v_validos || jsonb_build_array(jsonb_build_object(
            'n', v_n,
            'id_insumo', v_id_insumo,
            'id_producto', v_id_producto,
            'id_almacen', v_id_almacen,
            'id_unidad_medida', v_id_unidad,
            'cantidad', v_cantidad,
            'importe', v_importe,
            'costo', ROUND(v_importe / v_cantidad, 4),
            'observacion', LEFT(NULLIF(TRIM(v_item->>'observacion'), ''), 255)
        ));
    END LOOP;

    -- 6. Turno: el elegido si es candidato; si no, el preseleccionado. Crédito no usa turno.
    IF v_forma IN (1, 2, 5) THEN
        v_candidatos := (gdo_turnos_candidatos(v_fecha, p_id_sucursal, p_id_usuario_auditoria)::JSONB) -> 'registros';

        BEGIN
            v_id_turno := NULLIF(TRIM(p_cabecera->>'id_turno'), '')::BIGINT;
        EXCEPTION WHEN OTHERS THEN
            RETURN json_build_object('error', 'El turno de caja indicado no es válido', 'registro', NULL);
        END;

        IF v_id_turno IS NOT NULL THEN
            IF NOT EXISTS (
                SELECT 1 FROM jsonb_array_elements(v_candidatos) x WHERE (x->>'id_turno')::BIGINT = v_id_turno
            ) THEN
                RETURN json_build_object(
                    'error', 'El turno de caja elegido no está abierto ni en corrección para el '
                             || TO_CHAR(v_fecha, 'DD/MM'),
                    'registro', NULL
                );
            END IF;
        ELSE
            SELECT (x->>'id_turno')::BIGINT INTO v_id_turno
            FROM jsonb_array_elements(v_candidatos) x
            WHERE (x->>'preseleccionado')::BOOLEAN
            LIMIT 1;
        END IF;

        IF v_forma = 1 AND v_id_turno IS NULL THEN
            RETURN json_build_object(
                'error', 'No hay un turno abierto que cubra el ' || TO_CHAR(v_fecha, 'DD/MM')
                         || '. Reabre ese turno en corrección o registra la compra con Yape o a crédito.',
                'registro', NULL
            );
        END IF;
    END IF;

    v_observacion := LEFT(NULLIF(TRIM(p_cabecera->>'observacion'), ''), 255);
    v_cantidad_items := jsonb_array_length(v_validos);

    -- 7-10. Escrituras: todo o nada.
    BEGIN
        IF v_id_turno IS NOT NULL THEN
            -- Bloquea el turno para que no se cierre mientras se registra la compra.
            SELECT estado_turno INTO v_estado_turno FROM caj_turno WHERE id = v_id_turno FOR SHARE;
            IF v_estado_turno NOT IN (1, 3) THEN
                RAISE EXCEPTION 'el turno de caja se cerró mientras se registraba la compra';
            END IF;
        END IF;

        INSERT INTO gdo_gasto_dia (
            id_sucursal, id_turno, fecha_gasto, anio, mes, observacion,
            tipo_comprobante, serie, numero, id_proveedor, forma_pago,
            id_usuario_creacion, id_usuario_modificacion
        )
        VALUES (
            p_id_sucursal, v_id_turno, v_fecha,
            EXTRACT(YEAR FROM v_fecha)::SMALLINT, EXTRACT(MONTH FROM v_fecha)::SMALLINT, v_observacion,
            v_tipo, v_serie, v_numero, v_id_proveedor, v_forma,
            p_id_usuario_auditoria, p_id_usuario_auditoria
        )
        RETURNING id INTO v_id;

        INSERT INTO gdo_gasto_detalle (
            id_gasto_dia, id_insumo, id_producto, id_almacen, id_unidad_medida,
            cantidad, precio_unitario, subtotal, observacion,
            id_usuario_creacion, id_usuario_modificacion
        )
        SELECT v_id,
               (x->>'id_insumo')::BIGINT, (x->>'id_producto')::BIGINT, (x->>'id_almacen')::BIGINT,
               (x->>'id_unidad_medida')::BIGINT,
               (x->>'cantidad')::NUMERIC, (x->>'costo')::NUMERIC, (x->>'importe')::NUMERIC,
               x->>'observacion',
               p_id_usuario_auditoria, p_id_usuario_auditoria
        FROM jsonb_array_elements(v_validos) x
        ORDER BY (x->>'n')::INT;

        PERFORM gdo_recalcular_total_compra(v_id);
        SELECT total_general INTO v_total FROM gdo_gasto_dia WHERE id = v_id;

        -- Un solo movimiento de inventario con todos los productos de la compra.
        SELECT jsonb_agg(jsonb_build_object(
                   'id_producto', (x->>'id_producto')::BIGINT,
                   'id_almacen', (x->>'id_almacen')::BIGINT,
                   'id_unidad_medida', (x->>'id_unidad_medida')::BIGINT,
                   'cantidad', (x->>'cantidad')::NUMERIC,
                   'signo', 1,
                   'costo_unitario', (x->>'costo')::NUMERIC,
                   'observacion', 'Compra ' || COALESCE(v_comprobante, 'sin comprobante')
                                  || ' del ' || TO_CHAR(v_fecha, 'DD/MM/YYYY')
               ) ORDER BY (x->>'n')::INT)
        INTO v_productos
        FROM jsonb_array_elements(v_validos) x
        WHERE x->>'id_producto' IS NOT NULL;

        IF v_productos IS NOT NULL THEN
            v_id_mov := alm_aplicar(
                'GDO-C-' || v_id, 'ENTRADA', 'COMPRA', 'gdo_gasto_dia', v_id,
                v_productos, p_id_usuario_auditoria
            );

            UPDATE gdo_gasto_detalle
            SET id_alm_movimiento = v_id_mov
            WHERE id_gasto_dia = v_id AND id_producto IS NOT NULL;
        END IF;

        IF v_forma = 3 THEN
            v_cargo := cxp_registrar_cargo(
                v_id_proveedor,
                v_total,
                v_fecha,
                v_comprobante,
                v_id,
                LEFT('Compra: ' || v_nombre_proveedor || ' (' || v_cantidad_items
                     || CASE WHEN v_cantidad_items = 1 THEN ' ítem)' ELSE ' ítems)' END, 255),
                p_id_usuario_auditoria,
                v_id_empresa
            )::JSONB;

            IF v_cargo->>'error' IS NOT NULL THEN
                RAISE EXCEPTION 'no se pudo generar la deuda al proveedor: %', v_cargo->>'error';
            END IF;

            UPDATE gdo_gasto_dia
            SET id_cxp_movimiento = (v_cargo->'registro'->>'id')::BIGINT
            WHERE id = v_id;
        END IF;

        -- Precio referencial del insumo: el último costo unitario comprado.
        UPDATE gdo_insumo i
        SET precio_referencial = ROUND(v.costo, 2),
            id_usuario_modificacion = COALESCE(p_id_usuario_auditoria, i.id_usuario_modificacion)
        FROM (
            SELECT DISTINCT ON ((x->>'id_insumo')::BIGINT)
                   (x->>'id_insumo')::BIGINT AS id, (x->>'costo')::NUMERIC AS costo
            FROM jsonb_array_elements(v_validos) x
            WHERE x->>'id_insumo' IS NOT NULL
            ORDER BY (x->>'id_insumo')::BIGINT, (x->>'n')::INT DESC
        ) v
        WHERE i.id = v.id;
    EXCEPTION
        WHEN unique_violation THEN
            RETURN json_build_object(
                'error', 'Ese comprobante ya está registrado para '
                         || CASE WHEN v_id_proveedor IS NOT NULL THEN 'este proveedor' ELSE 'esta sucursal' END,
                'registro', NULL
            );
        WHEN OTHERS THEN
            RETURN json_build_object('error', 'No se pudo registrar la compra: ' || SQLERRM, 'registro', NULL);
    END;

    RETURN json_build_object('error', NULL, 'registro', (gdo_obtener_compra(v_id)::JSONB) -> 'registro');
END;
$function$;

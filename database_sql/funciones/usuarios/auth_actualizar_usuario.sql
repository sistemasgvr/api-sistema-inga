DROP FUNCTION IF EXISTS auth_actualizar_usuario(
    p_id BIGINT,
    p_username VARCHAR,
    p_password_hash VARCHAR,
    p_pin_hash VARCHAR,
    p_roles_ids JSON,
    p_id_usuario_auditoria BIGINT
);
DROP FUNCTION IF EXISTS auth_actualizar_usuario(
    p_id BIGINT,
    p_username VARCHAR,
    p_password_hash VARCHAR,
    p_pin_hash VARCHAR,
    p_roles_ids JSON,
    p_id_usuario_auditoria BIGINT,
    p_id_empresa BIGINT
);
DROP FUNCTION IF EXISTS auth_actualizar_usuario(
    p_id BIGINT,
    p_username VARCHAR,
    p_password_hash VARCHAR,
    p_pin_hash VARCHAR,
    p_roles_ids JSON,
    p_id_usuario_auditoria BIGINT,
    p_sucursales JSON,
    p_id_sucursal_predeterminada BIGINT
);

--SIN SUBIR A PRODUCCION

CREATE OR REPLACE FUNCTION auth_actualizar_usuario(
    p_id BIGINT,
    p_username VARCHAR DEFAULT NULL,
    p_password_hash VARCHAR DEFAULT NULL,
    p_pin_hash VARCHAR DEFAULT NULL,
    p_roles_ids JSON DEFAULT NULL,
    p_id_usuario_auditoria BIGINT DEFAULT NULL,
    -- NULL conserva las sucursales actuales.
    p_sucursales JSON DEFAULT NULL,
    p_id_sucursal_predeterminada BIGINT DEFAULT NULL,
    p_id_empresa BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_role_id BIGINT;
    v_registro JSON;
BEGIN
    PERFORM set_config('timezone', 'America/Lima', true);

    IF NOT EXISTS (
        SELECT 1 FROM auth_usuario_datos
        WHERE id = p_id AND estado = 1
          AND (p_id_empresa IS NULL OR id_empresa = p_id_empresa)
    ) THEN
        RAISE EXCEPTION 'Usuario no encontrado o inactivo.';
    END IF;

    IF p_username IS NOT NULL AND EXISTS (SELECT 1 FROM auth_usuario_datos WHERE username = p_username AND id <> p_id) THEN
        RAISE EXCEPTION 'El nombre de usuario % ya pertenece a otro registro.', p_username;
    END IF;

    -- El PIN sirve para ingresar sin correo: no puede repetirse entre usuarios.
    IF p_pin_hash IS NOT NULL AND EXISTS (SELECT 1 FROM auth_usuario WHERE pin_hash = p_pin_hash AND id <> p_id) THEN
        RAISE EXCEPTION 'El PIN ya se encuentra registrado por otro usuario. Elija otro PIN.';
    END IF;


    UPDATE auth_usuario
    SET 
        username = COALESCE(p_username, username),
        password_hash = COALESCE(p_password_hash, password_hash),
        pin_hash = COALESCE(p_pin_hash, pin_hash)
    WHERE id = p_id;

    IF p_roles_ids IS NOT NULL THEN
        UPDATE auth_usuario_rol
        SET estado = 0
        WHERE id_usuario = p_id;

        IF json_array_length(p_roles_ids) > 0 THEN
            FOR v_role_id IN SELECT json_array_elements_text(p_roles_ids)::BIGINT LOOP
                IF EXISTS (SELECT 1 FROM auth_usuario_rol WHERE id_usuario = p_id AND id_rol = v_role_id) THEN
                    UPDATE auth_usuario_rol
                    SET estado = 1
                    WHERE id_usuario = p_id AND id_rol = v_role_id;
                ELSE
                    INSERT INTO auth_usuario_rol (id_usuario, id_rol, estado)
                    VALUES (p_id, v_role_id, 1);
                END IF;
            END LOOP;
        END IF;
    END IF;

    IF p_sucursales IS NOT NULL THEN
        PERFORM auth_asignar_sucursales_usuario(p_id, p_sucursales, p_id_sucursal_predeterminada, p_id_usuario_auditoria);
    END IF;

    RETURN auth_obtener_usuario(p_id);
END;
$function$;

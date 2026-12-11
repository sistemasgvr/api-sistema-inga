-- Cuenta activa vinculada a un medio de pago (2 Yape, 3 tarjeta, 5 transferencia). NULL si no hay.
DROP FUNCTION IF EXISTS ban_cuenta_de_medio(BIGINT, SMALLINT);
CREATE OR REPLACE FUNCTION ban_cuenta_de_medio(p_id_empresa BIGINT, p_medio SMALLINT)
RETURNS BIGINT
LANGUAGE sql
STABLE
AS $function$
    SELECT c.id
    FROM gen_cuenta_bancaria c
    WHERE c.id_empresa = p_id_empresa
      AND c.estado = 1
      AND CASE p_medio
              WHEN 2 THEN c.recibe_yape
              WHEN 3 THEN c.recibe_tarjeta
              WHEN 5 THEN c.recibe_transferencia
              ELSE FALSE
          END
    LIMIT 1;
$function$;

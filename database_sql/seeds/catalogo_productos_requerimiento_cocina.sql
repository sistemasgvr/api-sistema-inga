-- =============================================================================
-- Catálogo de productos: requerimiento diario de cocina (220 insumos, 9 categorías)
-- Fuente: REQUERIMIENTO EDITABLE COCINA.xlsx (Hoja1)
--
-- Crea las categorías y subcategorías (mismo nombre) y los productos como tipo
-- "Insumo crudos": precio 0, sin venta, con control de stock en el almacén
-- principal (stock inicial 0). Reejecutable: no duplica lo que ya existe.
--
-- Ajusta estos valores si tu base es distinta:
--   empresa = 1, usuario auditoría = 1, tipo de producto = 'Insumo crudos'
-- =============================================================================

-- El archivo está en UTF-8 (tildes, ñ). Sin esto, psql en una consola de Windows
-- lo lee como WIN1252 y falla.
SET client_encoding = 'UTF8';

BEGIN;

CREATE TEMP TABLE tmp_param ON COMMIT DROP AS
SELECT 1::bigint AS id_empresa,
       1::bigint AS id_usuario,
       (SELECT id FROM pro_tipo_producto WHERE nombre = 'Insumo crudos' AND id_empresa = 1 AND estado = 1 ORDER BY id LIMIT 1) AS tipo_producto,
       (SELECT a.id FROM gen_almacen a JOIN gen_sucursal s ON s.id = a.id_sucursal
         WHERE s.id_empresa = 1 AND a.estado = 1 ORDER BY a.es_principal DESC, a.id LIMIT 1) AS id_almacen;

DO $$
BEGIN
    IF (SELECT tipo_producto FROM tmp_param) IS NULL THEN
        RAISE EXCEPTION 'No existe el tipo de producto "Insumo crudos" para la empresa 1';
    END IF;
    IF (SELECT id_almacen FROM tmp_param) IS NULL THEN
        RAISE EXCEPTION 'La empresa 1 no tiene un almacén activo';
    END IF;
END $$;

-- 1. Categorías
INSERT INTO pro_categoria (id_empresa, nombre, es_carta, orden, estado, id_usuario_creacion, id_usuario_modificacion)
SELECT p.id_empresa, c.nombre, FALSE, c.orden, 1, p.id_usuario, p.id_usuario
FROM (VALUES
    ('Procesados', 20),
    ('Abarrotes', 30),
    ('Verduras y Frutas', 40),
    ('Carnes y Pollo', 50),
    ('Pescados y Mariscos', 60),
    ('Descartables', 70),
    ('Aseo y Limpieza', 80),
    ('Licores y Gaseosas', 90),
    ('Otros', 100)
) AS c(nombre, orden)
CROSS JOIN tmp_param p
WHERE NOT EXISTS (
    SELECT 1 FROM pro_categoria x
    WHERE x.id_empresa = p.id_empresa AND x.estado = 1 AND LOWER(TRIM(x.nombre)) = LOWER(c.nombre)
);

-- 2. Subcategorías (una por categoría, con el mismo nombre)
INSERT INTO pro_subcategoria (id_empresa, id_categoria, nombre, orden, estado, id_usuario_creacion, id_usuario_modificacion)
SELECT p.id_empresa, cat.id, cat.nombre, 10, 1, p.id_usuario, p.id_usuario
FROM tmp_param p
JOIN pro_categoria cat ON cat.id_empresa = p.id_empresa AND cat.estado = 1
WHERE LOWER(cat.nombre) IN ('procesados', 'abarrotes', 'verduras y frutas', 'carnes y pollo', 'pescados y mariscos', 'descartables', 'aseo y limpieza', 'licores y gaseosas', 'otros')
  AND NOT EXISTS (
    SELECT 1 FROM pro_subcategoria s
    WHERE s.id_categoria = cat.id AND s.estado = 1 AND LOWER(TRIM(s.nombre)) = LOWER(cat.nombre)
);

-- 3. Productos
INSERT INTO pro_producto (
    id_empresa, id_categoria, id_subcategoria, id_unidad_medida, id_almacen_stock, nombre, tipo_producto,
    precio_venta, afecto_igv, controla_stock, disponible_venta, estado,
    id_usuario_creacion, id_usuario_modificacion
)
SELECT p.id_empresa, sub.id_categoria, sub.id, um.id, p.id_almacen, v.nombre, p.tipo_producto,
       0, TRUE, TRUE, FALSE, 1, p.id_usuario, p.id_usuario
FROM (VALUES
    (1, 'Procesados', 'MAZA DE CHOCLO', 'NIU'),
    (2, 'Procesados', 'FREJOL BAYO', 'NIU'),
    (3, 'Abarrotes', 'ACEITE DE AJONJOLÍ', 'NIU'),
    (4, 'Abarrotes', 'ACEITE DE OLIVA', 'NIU'),
    (5, 'Abarrotes', 'ACEITE DE SOYA', 'NIU'),
    (6, 'Abarrotes', 'ACEITE TONDERO GALÓN', 'NIU'),
    (7, 'Abarrotes', 'ACEITUNAS', 'NIU'),
    (8, 'Abarrotes', 'ACHIOTE EN PEPA', 'NIU'),
    (9, 'Abarrotes', 'AJINOMOTO NAKAMITO', 'NIU'),
    (10, 'Abarrotes', 'AJONJOLÍ NEGRO', 'NIU'),
    (11, 'Abarrotes', 'ARROZ SACO CABALLERO', 'SACO'),
    (12, 'Abarrotes', 'ATUN FILETE', 'NIU'),
    (13, 'Abarrotes', 'BOLSA DE CHIFLE', 'NIU'),
    (14, 'Abarrotes', 'CABELLO DE ANGEL', 'NIU'),
    (15, 'Abarrotes', 'CHICHA DE JORA', 'NIU'),
    (16, 'Abarrotes', 'CHORIZO PARRILLERO', 'NIU'),
    (17, 'Abarrotes', 'CHUÑO', 'NIU'),
    (18, 'Abarrotes', 'COMINO', 'NIU'),
    (19, 'Abarrotes', 'CREMA DE LECHE', 'NIU'),
    (20, 'Abarrotes', 'FETUCCINI', 'NIU'),
    (21, 'Abarrotes', 'GALLETA DE SODA', 'NIU'),
    (22, 'Abarrotes', 'HARINA', 'NIU'),
    (23, 'Abarrotes', 'HOTDOG', 'NIU'),
    (24, 'Abarrotes', 'HUEVOS', 'PLANCHA'),
    (25, 'Abarrotes', 'JAMON MILANO', 'NIU'),
    (26, 'Abarrotes', 'KETCHUP WALIBI', 'NIU'),
    (27, 'Abarrotes', 'LECHE ENTERA GLORIA', 'NIU'),
    (28, 'Abarrotes', 'LECHE IDEAL', 'NIU'),
    (29, 'Abarrotes', 'MARGARINA', 'NIU'),
    (30, 'Abarrotes', 'MAYONESA MACBEL', 'NIU'),
    (31, 'Abarrotes', 'MIEL DE ABEJA', 'NIU'),
    (32, 'Abarrotes', 'MOSTAZA WALIBI', 'NIU'),
    (33, 'Abarrotes', 'OREGANO ENTERO', 'NIU'),
    (34, 'Abarrotes', 'PANKO BLANCO', 'NIU'),
    (35, 'Abarrotes', 'PASAS', 'NIU'),
    (36, 'Abarrotes', 'PIMIENTA', 'NIU'),
    (37, 'Abarrotes', 'POMAROLA SACHET', 'NIU'),
    (38, 'Abarrotes', 'PURE DE PAPA MAKRO', 'NIU'),
    (39, 'Abarrotes', 'QUESO DE CORTE', 'NIU'),
    (40, 'Abarrotes', 'QUESO EDAM', 'NIU'),
    (41, 'Abarrotes', 'QUESO PARMESANO RALLADO BRAEDT', 'NIU'),
    (42, 'Abarrotes', 'SAL', 'NIU'),
    (43, 'Abarrotes', 'SALSA DE OSTION', 'NIU'),
    (44, 'Abarrotes', 'SIBARITA', 'NIU'),
    (45, 'Abarrotes', 'SILLAO CHINO', 'NIU'),
    (46, 'Abarrotes', 'VINAGRE TINTO', 'NIU'),
    (47, 'Abarrotes', 'WANTAN “EL TRIUNFO”', 'NIU'),
    (48, 'Verduras y Frutas', 'AJI AMARILLO GRANDE', 'KG'),
    (49, 'Verduras y Frutas', 'AJI CEREZO', 'KG'),
    (50, 'Verduras y Frutas', 'AJI LIMO', 'KG'),
    (51, 'Verduras y Frutas', 'AJI PANCA (PLANTA)', 'KG'),
    (52, 'Verduras y Frutas', 'AJO PELADO', 'KG'),
    (53, 'Verduras y Frutas', 'ALBAHACA', 'KG'),
    (54, 'Verduras y Frutas', 'APIO', 'KG'),
    (55, 'Verduras y Frutas', 'ARVEJA', 'KG'),
    (56, 'Verduras y Frutas', 'BETERRAGA', 'KG'),
    (57, 'Verduras y Frutas', 'CAMOTE', 'KG'),
    (58, 'Verduras y Frutas', 'CEBOLLA CHINA', 'KG'),
    (59, 'Verduras y Frutas', 'CEBOLLA ROJA', 'KG'),
    (60, 'Verduras y Frutas', 'CHOCLO DESGRANADO', 'KG'),
    (61, 'Verduras y Frutas', 'CHOCLO SERRANO', 'KG'),
    (62, 'Verduras y Frutas', 'CULANTRO', 'KG'),
    (63, 'Verduras y Frutas', 'ESPINACA', 'KG'),
    (64, 'Verduras y Frutas', 'HIERBA BUENA', 'KG'),
    (65, 'Verduras y Frutas', 'HUACATAY', 'KG'),
    (66, 'Verduras y Frutas', 'KION', 'KG'),
    (67, 'Verduras y Frutas', 'LECHUGA LACIA', 'KG'),
    (68, 'Verduras y Frutas', 'LECHUGA REPOLLADA', 'KG'),
    (69, 'Verduras y Frutas', 'LENTEJA MARRON', 'KG'),
    (70, 'Verduras y Frutas', 'LIMON', 'KG'),
    (71, 'Verduras y Frutas', 'LOCHE', 'KG'),
    (72, 'Verduras y Frutas', 'MAIZ CANCHA', 'KG'),
    (73, 'Verduras y Frutas', 'NABO', 'KG'),
    (74, 'Verduras y Frutas', 'PALTA', 'KG'),
    (75, 'Verduras y Frutas', 'PAPA AMARILLA', 'KG'),
    (76, 'Verduras y Frutas', 'PAPA UNICA', 'KG'),
    (77, 'Verduras y Frutas', 'PEPINILLO', 'KG'),
    (78, 'Verduras y Frutas', 'PEREJIL HOJA PEQUEÑA', 'KG'),
    (79, 'Verduras y Frutas', 'PIMIENTO', 'KG'),
    (80, 'Verduras y Frutas', 'PLATANO VERDE', 'KG'),
    (81, 'Verduras y Frutas', 'PLATANOS MADUROS', 'KG'),
    (82, 'Verduras y Frutas', 'PORO', 'KG'),
    (83, 'Verduras y Frutas', 'ROCOTO', 'KG'),
    (84, 'Verduras y Frutas', 'ROMERO VERDE', 'KG'),
    (85, 'Verduras y Frutas', 'TOMATE', 'KG'),
    (86, 'Verduras y Frutas', 'YUCA', 'KG'),
    (87, 'Verduras y Frutas', 'YUYO', 'KG'),
    (88, 'Verduras y Frutas', 'ZANAHORIA', 'KG'),
    (89, 'Verduras y Frutas', 'ZAPALLO', 'KG'),
    (90, 'Verduras y Frutas', 'ESPARRAGOS BLANCOS', 'KG'),
    (91, 'Verduras y Frutas', 'CHAMPIGNONES EN LATA', 'KG'),
    (92, 'Verduras y Frutas', 'SUCCINI - ZAPALLO', 'KG'),
    (93, 'Verduras y Frutas', 'BROCOLI', 'KG'),
    (94, 'Verduras y Frutas', 'CEBOLLA BLANCA', 'KG'),
    (95, 'Verduras y Frutas', 'MAIZ MORADO', 'KG'),
    (96, 'Verduras y Frutas', 'LIMA', 'KG'),
    (97, 'Verduras y Frutas', 'ARANDANOS', 'KG'),
    (98, 'Verduras y Frutas', 'CARAMBOLA', 'KG'),
    (99, 'Verduras y Frutas', 'FRESA', 'KG'),
    (100, 'Verduras y Frutas', 'MANZANA ROJA', 'KG'),
    (101, 'Verduras y Frutas', 'MARACUYÁ', 'KG'),
    (102, 'Verduras y Frutas', 'NARANJA', 'KG'),
    (103, 'Verduras y Frutas', 'PIÑA GOLDEN', 'KG'),
    (104, 'Verduras y Frutas', 'CEBADA', 'KG'),
    (105, 'Verduras y Frutas', 'SANDÍA', 'KG'),
    (106, 'Carnes y Pollo', 'OSOBUCO', 'KG'),
    (107, 'Carnes y Pollo', 'POLLO ENTERO', 'KG'),
    (108, 'Carnes y Pollo', 'ALAS DE POLLO', 'KG'),
    (109, 'Carnes y Pollo', 'CABRITO', 'KG'),
    (110, 'Carnes y Pollo', 'CARNE CON HUESO', 'KG'),
    (111, 'Carnes y Pollo', 'CARNE MOLIDA', 'KG'),
    (112, 'Carnes y Pollo', 'CARNE PURA', 'KG'),
    (113, 'Carnes y Pollo', 'CHANCHO', 'KG'),
    (114, 'Carnes y Pollo', 'CHULETA', 'KG'),
    (115, 'Carnes y Pollo', 'CHURRASCO', 'KG'),
    (116, 'Carnes y Pollo', 'CORAZON DE RES', 'KG'),
    (117, 'Carnes y Pollo', 'COSTILLAS DE CHANCHO', 'KG'),
    (118, 'Carnes y Pollo', 'LENGUA', 'KG'),
    (119, 'Carnes y Pollo', 'LOMO FINO', 'KG'),
    (120, 'Carnes y Pollo', 'MENUDENCIA', 'KG'),
    (121, 'Carnes y Pollo', 'MOLLEJITAS', 'KG'),
    (122, 'Carnes y Pollo', 'MONDONGO', 'KG'),
    (123, 'Carnes y Pollo', 'PATO', 'KG'),
    (124, 'Carnes y Pollo', 'PECHUGA REDONDA', 'KG'),
    (125, 'Carnes y Pollo', 'PELLEJO DE CHANCHO', 'KG'),
    (126, 'Carnes y Pollo', 'TAPA', 'KG'),
    (127, 'Carnes y Pollo', 'UBRE', 'KG'),
    (128, 'Pescados y Mariscos', 'CONCHA DE PALA', 'KG'),
    (129, 'Pescados y Mariscos', 'AROS DE CALAMAR', 'KG'),
    (130, 'Pescados y Mariscos', 'CANGREJO', 'KG'),
    (131, 'Pescados y Mariscos', 'CHARELLA', 'KG'),
    (132, 'Pescados y Mariscos', 'CONCHAS NEGRAS', 'KG'),
    (133, 'Pescados y Mariscos', 'PULPO', 'KG'),
    (134, 'Pescados y Mariscos', 'TRAMBOYO', 'KG'),
    (135, 'Pescados y Mariscos', 'CONCHAS DE ABANICO', 'KG'),
    (136, 'Pescados y Mariscos', 'BASA', 'KG'),
    (137, 'Pescados y Mariscos', 'BONITO/CACHEMA', 'KG'),
    (138, 'Pescados y Mariscos', 'CABALLA FRESCA', 'KG'),
    (139, 'Pescados y Mariscos', 'CABRILLA', 'KG'),
    (140, 'Pescados y Mariscos', 'MERO ROJO', 'KG'),
    (141, 'Pescados y Mariscos', 'PAMPANITO', 'KG'),
    (142, 'Pescados y Mariscos', 'RAMA', 'KG'),
    (143, 'Pescados y Mariscos', 'RAYA', 'KG'),
    (144, 'Pescados y Mariscos', 'TOYO AZUL', 'KG'),
    (145, 'Pescados y Mariscos', 'TOYO ROJO/ DIAMANTE', 'KG'),
    (146, 'Pescados y Mariscos', 'YUYO', 'KG'),
    (147, 'Descartables', 'SERVILLETAS PLANCHA', 'PLANCHA'),
    (148, 'Descartables', 'BOLSA 3X8 (CREMAS Y CUBIERTOS)', 'NIU'),
    (149, 'Descartables', 'BOLSA 4X8 (ROLLO)', 'NIU'),
    (150, 'Descartables', 'BOLSA 8X12 (ROLLO)', 'NIU'),
    (151, 'Descartables', 'BOLSA BASURA NEGRA', 'NIU'),
    (152, 'Descartables', 'BOLSA BLANCA 21X24', 'NIU'),
    (153, 'Descartables', 'BOLSA DE 5X10', 'NIU'),
    (154, 'Descartables', 'BOLSAS BLANCAS 16X19', 'NIU'),
    (155, 'Descartables', 'MONDADIENTES', 'NIU'),
    (156, 'Descartables', 'PALITOS / BROCHETAS', 'NIU'),
    (157, 'Descartables', 'PAPEL HIGIENICO', 'NIU'),
    (158, 'Descartables', 'SORBETES FELXIBLES', 'NIU'),
    (159, 'Descartables', 'SORBETES FRAPUCCINO', 'NIU'),
    (160, 'Descartables', 'TAPERS % 1/2 LT', 'NIU'),
    (161, 'Descartables', 'TAPERS % 1LT', 'NIU'),
    (162, 'Descartables', 'TAPERS PARRILLEROS', 'NIU'),
    (163, 'Aseo y Limpieza', 'LEJIA 3 LT', 'NIU'),
    (164, 'Aseo y Limpieza', 'AMBIENTADOR 3.5 LT', 'NIU'),
    (165, 'Aseo y Limpieza', 'AYUDIN LESLY 1 KG', 'NIU'),
    (166, 'Aseo y Limpieza', 'CERA BLANCA', 'NIU'),
    (167, 'Aseo y Limpieza', 'CERA ROJA', 'NIU'),
    (168, 'Aseo y Limpieza', 'DETERGENTE', 'NIU'),
    (169, 'Aseo y Limpieza', 'ESCOBA', 'NIU'),
    (170, 'Aseo y Limpieza', 'ESPONJAS MAQUINITA', 'NIU'),
    (171, 'Aseo y Limpieza', 'ESPONJAS VERDES', 'NIU'),
    (172, 'Aseo y Limpieza', 'GORROS DESECHABLES', 'NIU'),
    (173, 'Aseo y Limpieza', 'JABON LIQUIDO', 'NIU'),
    (174, 'Aseo y Limpieza', 'PAÑOS AMARILLOS', 'NIU'),
    (175, 'Aseo y Limpieza', 'PAPEL HIGIENICO', 'NIU'),
    (176, 'Aseo y Limpieza', 'TRAPEADOR', 'NIU'),
    (177, 'Aseo y Limpieza', 'JALADOR DE AGUA', 'NIU'),
    (178, 'Licores y Gaseosas', 'WISKY BOT', 'BOT'),
    (179, 'Licores y Gaseosas', 'ALGARROBINA', 'BOT'),
    (180, 'Licores y Gaseosas', 'AMARETO', 'BOT'),
    (181, 'Licores y Gaseosas', 'BAILEYS', 'BOT'),
    (182, 'Licores y Gaseosas', 'CREMA DE COCO', 'BOT'),
    (183, 'Licores y Gaseosas', 'CURACAO AZUL', 'BOT'),
    (184, 'Licores y Gaseosas', 'DESTILADO DE UVA', 'BOT'),
    (185, 'Licores y Gaseosas', 'GIN TONIC', 'BOT'),
    (186, 'Licores y Gaseosas', 'JARABE DE GOMA', 'BOT'),
    (187, 'Licores y Gaseosas', 'JARABE DE GRANADINA', 'BOT'),
    (188, 'Licores y Gaseosas', 'JARABE DE MENTA', 'BOT'),
    (189, 'Licores y Gaseosas', 'RON CARTAVIO BLACK', 'BOT'),
    (190, 'Licores y Gaseosas', 'RON CARTAVIO BLANCO', 'BOT'),
    (191, 'Licores y Gaseosas', 'RON DORADO', 'BOT'),
    (192, 'Licores y Gaseosas', 'TEQUILA', 'BOT'),
    (193, 'Licores y Gaseosas', 'TRIPLE SEC', 'BOT'),
    (194, 'Licores y Gaseosas', 'VINO GATO BLANCO 1LT', 'BOT'),
    (195, 'Licores y Gaseosas', 'VINO GATO NEGRO', 'BOT'),
    (196, 'Licores y Gaseosas', 'VODKA', 'BOT'),
    (197, 'Licores y Gaseosas', 'AGUA MINERAL', 'BOT'),
    (198, 'Licores y Gaseosas', 'COCA COLA 1.5 LT', 'BOT'),
    (199, 'Licores y Gaseosas', 'COCA COLA 1/2 LT', 'BOT'),
    (200, 'Licores y Gaseosas', 'CORONA', 'BOT'),
    (201, 'Licores y Gaseosas', 'CRISTAL', 'BOT'),
    (202, 'Licores y Gaseosas', 'CUZQUEÑA NEGRA', 'BOT'),
    (203, 'Licores y Gaseosas', 'CUZQUEÑA TRIGO', 'BOT'),
    (204, 'Licores y Gaseosas', 'EVERVESS', 'BOT'),
    (205, 'Licores y Gaseosas', 'FRUGOS DEL VALLE 1.5 LT', 'BOT'),
    (206, 'Licores y Gaseosas', 'INKA COLA 1.5 LT', 'BOT'),
    (207, 'Licores y Gaseosas', 'INKA COLA 1/2 LT', 'BOT'),
    (208, 'Licores y Gaseosas', 'PEPSI 1/2 LT', 'BOT'),
    (209, 'Licores y Gaseosas', 'PILSEN 305 ML', 'BOT'),
    (210, 'Licores y Gaseosas', 'PILSEN 620 ML', 'BOT'),
    (211, 'Licores y Gaseosas', 'ANIS ESTRELLADO', 'NIU'),
    (212, 'Licores y Gaseosas', 'COCO RALLADO', 'NIU'),
    (213, 'Licores y Gaseosas', 'BOLSAS DE HIELO', 'NIU'),
    (214, 'Licores y Gaseosas', 'MARRASQUINOS', 'NIU'),
    (215, 'Otros', 'HIELO', 'NIU'),
    (216, 'Otros', 'CAFÉ ALTOMAYO SOBRE', 'NIU'),
    (217, 'Otros', 'SACO DE CARBON', 'NIU'),
    (218, 'Otros', 'FOSFOROS', 'NIU'),
    (219, 'Otros', 'PILAS', 'NIU'),
    (220, 'Otros', 'ENCENDEDORES', 'NIU')
) AS v(orden, categoria, nombre, unidad)
CROSS JOIN tmp_param p
JOIN pro_categoria cat ON cat.id_empresa = p.id_empresa AND cat.estado = 1 AND LOWER(cat.nombre) = LOWER(v.categoria)
JOIN pro_subcategoria sub ON sub.id_categoria = cat.id AND sub.estado = 1 AND LOWER(sub.nombre) = LOWER(v.categoria)
JOIN pro_unidad_medida um ON um.codigo = v.unidad AND um.estado = 1
WHERE NOT EXISTS (
    SELECT 1 FROM pro_producto x
    WHERE x.id_subcategoria = sub.id AND LOWER(TRIM(x.nombre)) = LOWER(v.nombre)
)
ORDER BY v.orden;

-- 4. Stock inicial en 0 para los productos que controlan stock
INSERT INTO alm_producto_stock (id_almacen, id_producto, stock_actual, stock_minimo, stock_reservado, costo_promedio, id_usuario_creacion, id_usuario_modificacion)
SELECT pr.id_almacen_stock, pr.id, 0, 0, 0, 0, p.id_usuario, p.id_usuario
FROM pro_producto pr
CROSS JOIN tmp_param p
WHERE pr.id_empresa = p.id_empresa
  AND pr.controla_stock = TRUE
  AND pr.id_almacen_stock IS NOT NULL
ON CONFLICT (id_almacen, id_producto) DO NOTHING;

-- Resumen
SELECT cat.nombre AS categoria, COUNT(pr.id) AS productos
FROM pro_categoria cat
JOIN pro_subcategoria sub ON sub.id_categoria = cat.id
LEFT JOIN pro_producto pr ON pr.id_subcategoria = sub.id
WHERE LOWER(cat.nombre) IN ('procesados', 'abarrotes', 'verduras y frutas', 'carnes y pollo', 'pescados y mariscos', 'descartables', 'aseo y limpieza', 'licores y gaseosas', 'otros')
GROUP BY cat.id, cat.nombre
ORDER BY cat.orden;

COMMIT;

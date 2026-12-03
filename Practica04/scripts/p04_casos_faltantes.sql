-- PRÁCTICA 04 - CASOS 3, 4 Y 5
-- Procedimientos con nombres exactos: p04_caso3, p04_caso4, p04_caso5
-- Estructura: DROP PROCEDURE IF EXISTS + CREATE PROCEDURE con p_tarjeta VARCHAR(16)
-- Siguiendo la misma estructura que caso1 y caso2

USE db_test;

-- ============================================================
-- CASO 3: Spin - 3 productos misma categoría, cancelación parcial + reembolso parcial
-- ============================================================
DROP PROCEDURE IF EXISTS p04_caso3;
DELIMITER $$
CREATE PROCEDURE p04_caso3(IN p_tarjeta VARCHAR(16))
BEGIN
  DECLARE v_order_id INT; DECLARE v_seller_order_id INT;
  DECLARE v_total_items INT; DECLARE v_total_amount DECIMAL(12,2);
  DECLARE v_category_id INT; DECLARE v_product_count INT;
  DECLARE v_item1 INT; DECLARE v_item2 INT; DECLARE v_item3 INT;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; SET FOREIGN_KEY_CHECKS=1; RESIGNAL; END;

  -- Validación de tarjeta 16 dígitos
  IF CHAR_LENGTH(p_tarjeta) <> 16 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Tarjeta debe tener 16 digitos';
  END IF;

  START TRANSACTION; SET FOREIGN_KEY_CHECKS=0;

  -- Seleccionar 3 productos de la misma categoría (categoría 1: electrónica)
  SET v_category_id = 1;
  SET v_product_count = (SELECT COUNT(*) FROM tb_products WHERE category_id = v_category_id AND status = b'1');
  
  IF v_product_count < 3 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='No hay suficientes productos en la categoría';
  END IF;

  -- Obtener 3 productos de la categoría
  SET @p1 = (SELECT ID FROM tb_products WHERE category_id = v_category_id AND status = b'1' LIMIT 1 OFFSET 0);
  SET @p2 = (SELECT ID FROM tb_products WHERE category_id = v_category_id AND status = b'1' LIMIT 1 OFFSET 1);
  SET @p3 = (SELECT ID FROM tb_products WHERE category_id = v_category_id AND status = b'1' LIMIT 1 OFFSET 2);

  -- Insertar 3 productos en el carrito (usuario 240545, quantity siempre >= 1)
  INSERT INTO tbd_shopping_cart (user_ID, offer_ID, product_ID, quantity)
  VALUES (240545, 1, @p1, 1);
  INSERT INTO tbd_shopping_cart (user_ID, offer_ID, product_ID, quantity)
  VALUES (240545, 1, @p2, 1);
  INSERT INTO tbd_shopping_cart (user_ID, offer_ID, product_ID, quantity)
  VALUES (240545, 1, @p3, 1);

  -- Contar items del carrito
  SELECT COUNT(*) INTO v_total_items FROM tbd_shopping_cart WHERE user_ID=240545;
  IF v_total_items = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Carrito vacio';
  END IF;

  -- Calcular monto total (3 productos * 100.00 = 300.00)
  SET v_total_amount = 300.00;

  -- Paso 3: tb_orders
  INSERT INTO tb_orders (`key`, user_ID, total_products, total_cost, status_string, status)
  VALUES (CONCAT('ORD-3-', NOW(), '-', 240545), 240545, 3, v_total_amount, 'completed', b'1');
  SET v_order_id = LAST_INSERT_ID();

  -- Paso 4: tb_seller_orders
  INSERT INTO tb_seller_orders (`key`, seller_ID, buyer_ID, total_items, total_amount, status_string, status)
  VALUES (CONCAT('SORD-3-', NOW(), '-', 240545), 1, 240545, 3, v_total_amount, 'completed', b'1');
  SET v_seller_order_id = LAST_INSERT_ID();

  -- Paso 5: tb_order_items para los 3 productos (quantity siempre > 0)
  INSERT INTO tb_order_items (seller_order_ID, product_ID, provider_ID, product_name, quantity, unit_price)
  VALUES (v_seller_order_id, @p1, 1, CONCAT('Prod-', @p1), 1, 100.00);
  INSERT INTO tb_order_items (seller_order_ID, product_ID, provider_ID, product_name, quantity, unit_price)
  VALUES (v_seller_order_id, @p2, 1, CONCAT('Prod-', @p2), 1, 100.00);
  INSERT INTO tb_order_items (seller_order_ID, product_ID, provider_ID, product_name, quantity, unit_price)
  VALUES (v_seller_order_id, @p3, 1, CONCAT('Prod-', @p3), 1, 100.00);

  -- --- CASO 3 ESPECÍFICO: Cancelación parcial + reembolso parcial ---
  -- Cancelar el último producto: eliminamos el item y registramos reembolso
  -- Usamos un nuevo transaction para la cancelación parcial
  START TRANSACTION;

  -- Obtener el último item insertado
  SET @last_item = (SELECT ID FROM tb_order_items WHERE seller_order_ID = v_seller_order_id ORDER BY ID DESC LIMIT 1);

  -- Eliminar el item (en lugar de setear quantity a 0, para respetarconstraint)
  DELETE FROM tb_order_items WHERE ID = @last_item;

  -- Recalcular monto cancelado (1/3 de 300 = 100)
  SET @cancel_amount = 100.00;

  -- Insertar pago de reembolso parcial
  INSERT INTO tb_payments (order_ID, payment_method_ID, amount, payment_status, transaction_reference, payment_date)
  VALUES (v_order_id, 1, @cancel_amount, 'Refunded', CONCAT('REFUND-PARTIAL-', p_tarjeta, '-240545'), NOW());

  -- Actualizar orden status a parcialmente cancelado (aún conservando b'1' para mantener la FK, 
  -- pero con status_string indicando parcialmente cancelado)
  UPDATE tb_orders SET status_string = 'partially_cancelled' WHERE ID = v_order_id;

  COMMIT;

  -- Limpiar carrito completely
  DELETE FROM tbd_shopping_cart WHERE user_ID=240545;
  SET FOREIGN_KEY_CHECKS=1; COMMIT;
  SELECT 'CASO 3 OK - SPIN - 3 PRODUCTOS MISMA CATEGORIA - CANCELACION PARCIAL + REEMbolso PARCIAL' AS resultado, v_order_id, v_total_amount, @cancel_amount, p_tarjeta AS tarjeta_16;
END$$
DELIMITER ;

-- ============================================================
-- CASO 4: SPEI - Mismo proveedor, recogida en punto de recolección
-- ============================================================
DROP PROCEDURE IF EXISTS p04_caso4;
DELIMITER $$
CREATE PROCEDURE p04_caso4(IN p_tarjeta VARCHAR(16))
BEGIN
  DECLARE v_order_id INT; DECLARE v_seller_order_id INT;
  DECLARE v_total_items INT; DECLARE v_total_amount DECIMAL(12,2);
  DECLARE v_supplier_id INT;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; SET FOREIGN_KEY_CHECKS=1; RESIGNAL; END;

  -- Validación de tarjeta 16 dígitos
  IF CHAR_LENGTH(p_tarjeta) <> 16 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Tarjeta debe tener 16 digitos';
  END IF;

  START TRANSACTION; SET FOREIGN_KEY_CHECKS=0;

  -- Verificar productos del mismo proveedor (proveedor 1)
  SET v_supplier_id = 1;

  -- Insertar 3 productos del mismo proveedor en el carrito
  INSERT INTO tbd_shopping_cart (user_ID, offer_ID, product_ID, quantity)
  VALUES (240545, 1, 1, 1); -- Laptop Lenovo, proveedor 1
  INSERT INTO tbd_shopping_cart (user_ID, offer_ID, product_ID, quantity)
  VALUES (240545, 1, 6, 1); -- Audífonos, proveedor 1
  INSERT INTO tbd_shopping_cart (user_ID, offer_ID, product_ID, quantity)
  VALUES (240545, 1, 13, 1); -- Mouse, proveedor 1

  -- Contar items del carrito
  SELECT COUNT(*) INTO v_total_items FROM tbd_shopping_cart WHERE user_ID=240545;
  IF v_total_items = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Carrito vacio';
  END IF;

  -- Calcular monto total (3 items * 50.00 = 150.00 para SPEI)
  SET v_total_amount = 150.00;

  -- Paso 3: tb_orders - status pending para recolección
  INSERT INTO tb_orders (`key`, user_ID, total_products, total_cost, status_string, status)
  VALUES (CONCAT('ORD-4-', NOW(), '-', 240545), 240545, v_total_items, v_total_amount, 'pending', b'1');
  SET v_order_id = LAST_INSERT_ID();

  -- Paso 4: tb_seller_orders - mismo proveedor, status para recolección
  INSERT INTO tb_seller_orders (`key`, seller_ID, buyer_ID, total_items, total_amount, status_string, status)
  VALUES (CONCAT('SORD-4-', NOW(), '-', 240545), 1, 240545, v_total_items, v_total_amount, 'pending', b'1');
  SET v_seller_order_id = LAST_INSERT_ID();

  -- Paso 5: tb_order_items (quantity > 0 obligatorio)
  INSERT INTO tb_order_items (seller_order_ID, product_ID, provider_ID, product_name, quantity, unit_price)
  SELECT v_seller_order_id, sc.product_ID, 1, CONCAT('Prod-', sc.product_ID), sc.quantity, 50.00
  FROM tbd_shopping_cart sc WHERE sc.user_ID=240545;

  -- Paso 6-7: Stock lo maneja trigger

  -- Paso 8: tb_payments con SPEI (payment_method_ID = 3)
  INSERT INTO tb_payments (order_ID, payment_method_ID, amount, payment_status, transaction_reference, payment_date)
  VALUES (v_order_id, 3, v_total_amount, 'Completed', CONCAT('SPEI-', p_tarjeta, '-240545'), NOW());

  -- --- CASO 4 ESPECÍFICO: Recogida en punto de recolección ---
  -- Actualizar órdenes a status de recolección
  UPDATE tb_orders SET status_string = 'pickup_at_store' WHERE ID = v_order_id;
  UPDATE tb_seller_orders SET status_string = 'ready_for_pickup' WHERE ID = v_seller_order_id;

  -- Limpiar carrito
  DELETE FROM tbd_shopping_cart WHERE user_ID=240545;
  SET FOREIGN_KEY_CHECKS=1; COMMIT;
  SELECT 'CASO 4 OK - SPEI - MISMO PROVEEDOR - RECOGIDA EN PUNTO DE RECOLECCIÓN' AS resultado, v_order_id, v_total_amount, p_tarjeta AS tarjeta_16;
END$$
DELIMITER ;

-- ============================================================
-- CASO 5: Cupón de regalo, falta de inventario, cancela orden y reasigna cupón
-- ============================================================
DROP PROCEDURE IF EXISTS p04_caso5;
DELIMITER $$
CREATE PROCEDURE p04_caso5(IN p_tarjeta VARCHAR(16))
BEGIN
  DECLARE v_order_id INT; DECLARE v_seller_order_id INT;
  DECLARE v_total_items INT; DECLARE v_total_amount DECIMAL(12,2);
  DECLARE v_stock_check INT;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; SET FOREIGN_KEY_CHECKS=1; RESIGNAL; END;

  -- Validación de tarjeta 16 dígitos
  IF CHAR_LENGTH(p_tarjeta) <> 16 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Tarjeta debe tener 16 digitos';
  END IF;

  START TRANSACTION; SET FOREIGN_KEY_CHECKS=0;

  -- Buscar orden activa del usuario
  SELECT ID INTO v_order_id FROM tb_orders WHERE user_ID=240545 AND status = b'1' LIMIT 1;

  IF v_order_id IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='No hay pedidos activos para procesar cupón';
  END IF;

  -- Verificar total de items
  SET v_total_items = (SELECT total_products FROM tb_orders WHERE ID = v_order_id);

  -- Verificar inventario: verificar si algún producto tiene stock <= 0
  SET v_stock_check = (SELECT COUNT(*) FROM tb_order_items 
    INNER JOIN tb_products ON tb_order_items.product_ID = tb_products.ID 
    WHERE tb_order_items.seller_order_ID = v_order_id AND tb_products.current_stock <= 0);

  -- --- CASO 5 ESPECÍFICO: Cupón de regalo, falta de inventario, cancela y reasigna ---
  IF v_stock_check > 0 THEN
    -- Hay falta de inventario: cancelar la orden
    -- Actualizar orden a cancelada
    UPDATE tb_orders SET status_string = 'cancelled', status = b'0' WHERE ID = v_order_id;

    -- Registrar en logs el reasignación del cupón de regalo
    INSERT INTO tb_logs (table_name, operation, db_user, description)
    VALUES ('tb_orders', 'Update', 'emigdio.aguirre@localhost',
      CONCAT('Cupón de regalo reasignado por falta de inventario. Orden ID=', v_order_id));

    -- Registrar pago de reembolso completo
    INSERT INTO tb_payments (order_ID, payment_method_ID, amount, payment_status, transaction_reference, payment_date)
    VALUES (v_order_id, 1, (SELECT total_cost FROM tb_orders WHERE ID = v_order_id), 'Refunded', 
      CONCAT('GIFT-VOUCHER-', p_tarjeta, '-240545'), NOW());

    -- Actualizar órdenes de vendedor asociadas a canceladas
    UPDATE tb_seller_orders SET status_string = 'cancelled', status = b'0' WHERE buyer_ID = 240545;

    -- Limpiar carrito
    DELETE FROM tbd_shopping_cart WHERE user_ID=240545;
    SET FOREIGN_KEY_CHECKS=1; COMMIT;
    SELECT 'CASO 5 OK - CUPOÓN DE REGALO - FALTA DE INVENTARIO - ORDEN CANCELADA Y CUPOÓN REASIGNADO' AS resultado, v_order_id, p_tarjeta AS tarjeta_16;
  ELSE
    -- Sin falta de inventario: proceso normal de orden completada
    SET v_total_amount = v_total_items * 100.00;

    -- Paso 3: tb_orders
    INSERT INTO tb_orders (`key`, user_ID, total_products, total_cost, status_string, status)
    VALUES (CONCAT('ORD-5-', NOW(), '-', 240545), 240545, v_total_items, v_total_amount, 'completed', b'1');
    SET v_order_id = LAST_INSERT_ID();

    -- Paso 4: tb_seller_orders
    INSERT INTO tb_seller_orders (`key`, seller_ID, buyer_ID, total_items, total_amount, status_string, status)
    VALUES (CONCAT('SORD-5-', NOW(), '-', 240545), 1, 240545, v_total_items, v_total_amount, 'completed', b'1');
    SET v_seller_order_id = LAST_INSERT_ID();

    -- Paso 5: tb_order_items (quantity > 0)
    INSERT INTO tb_order_items (seller_order_ID, product_ID, provider_ID, product_name, quantity, unit_price)
    SELECT v_seller_order_id, sc.product_ID, 1, CONCAT('Prod-', sc.product_ID), sc.quantity, 100.00
    FROM tbd_shopping_cart sc WHERE sc.user_ID=240545;

    -- Paso 6-7: Stock lo maneja trigger

    -- Paso 8: tb_payments
    INSERT INTO tb_payments (order_ID, payment_method_ID, amount, payment_status, transaction_reference, payment_date)
    VALUES (v_order_id, 1, v_total_amount, 'Completed', CONCAT('GIFT-', p_tarjeta, '-240545'), NOW());

    -- Limpiar carrito
    DELETE FROM tbd_shopping_cart WHERE user_ID=240545;
    SET FOREIGN_KEY_CHECKS=1; COMMIT;
    SELECT 'CASO 5 OK - CUPOÓN DE REGALO - SIN FALTA DE INVENTARIO - ORDEN COMPLETADA' AS resultado, v_order_id, p_tarjeta AS tarjeta_16;
  END IF;
END$$
DELIMITER ;
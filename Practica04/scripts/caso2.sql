USE db_test;
SET @user_id = 240545;

DROP PROCEDURE IF EXISTS p04_caso2_error;
DELIMITER $$
CREATE PROCEDURE p04_caso2_error(IN p_tarjeta VARCHAR(16))
BEGIN
  DECLARE v_order_id INT;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; SET FOREIGN_KEY_CHECKS=1; RESIGNAL; END;

  IF CHAR_LENGTH(p_tarjeta) <> 16 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Tarjeta debe tener 16 digitos - CASO 2 ERROR FORZADO'; END IF;
  START TRANSACTION; SET FOREIGN_KEY_CHECKS=0;
  INSERT INTO tb_orders (`key`, user_ID, total_products, total_cost, status_string, status)
  VALUES (CONCAT('ORD-ERROR-', NOW(), '-', @user_id), @user_id, 1, 100.00, 'completed', b'1');
  SET v_order_id = LAST_INSERT_ID();
  -- Error forzado: producto que no existe, debe hacer ROLLBACK
  INSERT INTO tb_order_items (seller_order_ID, product_ID, provider_ID, product_name, quantity, unit_price)
  VALUES (999999, 999999999, 1, 'Producto-inexistente', 1, 100.00);
  SET FOREIGN_KEY_CHECKS=1; COMMIT;
  SELECT 'CASO 2 NO DEBIO LLEGAR AQUI' AS resultado;
END$$
DELIMITER ;

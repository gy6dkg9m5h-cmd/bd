/*
Первый триггер отвечает за контроль наличия товара при формировании заказа.
При вставке новых позиций в заказ либо при изменении количества товара система должна проверять,
имеется ли достаточное количество товара для резервирования.
Если требуемого количества недостаточно,
операция вставки или изменения отменяется с выводом сообщения об ошибке.
Если товара достаточно, система корректирует количество зарезервированного товара в соответствии
с текущим состоянием заказа. При этом физическое количество товара на складе не изменяется
и уменьшается только при фактическом отпуске товара покупателю.
*/

CREATE OR REPLACE FUNCTION public.trg_reserve_order_item()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_order record;
    v_stock numeric;
    v_reserved numeric;
BEGIN
    -- При переносе позиции проверяем оба заказа
    FOR v_order IN
        SELECT order_id, released_at
        FROM public.customer_orders
        WHERE order_id IN (OLD.order_id, NEW.order_id)
        ORDER BY order_id
        FOR NO KEY UPDATE
    LOOP
        IF v_order.released_at IS NOT NULL THEN
            RAISE EXCEPTION 'Заказ % уже отпущен', v_order.order_id;
        END IF;
    END LOOP;

    -- Удаление и уменьшение количества освобождают резерв
    IF TG_OP = 'DELETE' THEN
        RETURN NULL;
    END IF;
    IF TG_OP = 'UPDATE' AND NEW.product_id = OLD.product_id
       AND NEW.quantity <= OLD.quantity THEN
        RETURN NULL;
    END IF;

    -- Сериализуем проверки одного товара
    SELECT stock_quantity INTO STRICT v_stock
    FROM public.products
    WHERE product_id = NEW.product_id
    FOR NO KEY UPDATE;

    -- AFTER уже видит новое количество в составе суммы
    SELECT COALESCE(SUM(oi.quantity), 0)
    INTO v_reserved
    FROM order_items oi
    JOIN customer_orders co ON co.order_id = oi.order_id
    WHERE oi.product_id = NEW.product_id
      AND co.released_at IS NULL;

    IF v_reserved > v_stock THEN
        RAISE EXCEPTION 'Товар %: для всех заказов нужно %, на складе %',
            NEW.product_id, v_reserved, v_stock;
    END IF;
    RETURN NULL;
END;
$$;

CREATE OR REPLACE TRIGGER reserve_order_item
AFTER INSERT OR UPDATE OR DELETE ON public.order_items
FOR EACH ROW
EXECUTE FUNCTION public.trg_reserve_order_item();

BEGIN;

SELECT product_id, name, stock_quantity
FROM products
WHERE product_id = 2;

-- Резерв до изменения
SELECT SUM(oi.quantity) AS reserved
FROM order_items oi
JOIN customer_orders co ON co.order_id = oi.order_id
WHERE oi.product_id = 2 AND co.released_at IS NULL;

-- Проверяем триггер
UPDATE order_items
SET quantity = quantity + 10000
WHERE order_id = 6 AND line_number = 2
RETURNING *;

-- Резерв после изменения
SELECT SUM(oi.quantity) AS reserved
FROM order_items oi
JOIN customer_orders co ON co.order_id = oi.order_id
WHERE oi.product_id = 2 AND co.released_at IS NULL;

ROLLBACK;
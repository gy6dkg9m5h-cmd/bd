/*
Второй триггер осуществляет контроль оповещений покупателей.
При добавлении нового оповещения необходимо проверить, что за последние два календарных дня
данному покупателю не направлялось ни одного оповещения по любому заказу.
Если такое оповещение уже существует, операция отменяется с выводом сообщения об ошибке.
После успешного создания оповещения его изменение запрещается,
допускается только просмотр содержащейся в нем информации.
Для автоматизации бизнес-процессов реализуются две процедуры.
Первая процедура предназначена для повторного оформления заказа.
На вход передается идентификатор старого заказа, после чего формируется новый заказ,
в котором покупатель копируется из исходного заказа, перечень товаров повторяет состав старого заказа,
количество каждого товара устанавливается в пределах текущих складских остатков,
а цена товара определяется актуальной ценой на момент формирования нового заказа.
По завершении процедура возвращает суммарную стоимость нового заказа и общее количество товаров в нем.
Вторая процедура предназначена для регистрации нового клиента либо обновления информации о существующем.
На вход передаются тип клиента (физическое или юридическое лицо),
данные физического лица и данные юридического лица.
Для физического лица выполняется проверка наличия клиента по номеру паспорта,
для юридического лица — по ИНН. Если клиент уже существует, его данные обновляются,
если отсутствует — создается новая запись клиента. Процедура возвращает идентификатор клиента.
*/

CREATE TABLE order_notifications (
    notification_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    order_id integer NOT NULL REFERENCES customer_orders(order_id),
    sent_at timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
    message text NOT NULL
);



CREATE OR REPLACE FUNCTION trg_check_notification()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_customer_id integer;
BEGIN
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        RAISE EXCEPTION 'Изменение и удаление оповещений запрещено';
    END IF;

    SELECT customer_id
    INTO v_customer_id
    FROM customer_orders
    WHERE order_id = NEW.order_id;

    PERFORM 1
    FROM customers
    WHERE customer_id = v_customer_id
    FOR NO KEY UPDATE;

    NEW.sent_at := clock_timestamp();

    IF EXISTS (
        SELECT 1
        FROM order_notifications n
        JOIN customer_orders co ON co.order_id = n.order_id
        WHERE co.customer_id = v_customer_id
          AND n.sent_at >= NEW.sent_at::date - 1
          AND n.sent_at < NEW.sent_at::date + 1
    ) THEN
        RAISE EXCEPTION
            'Покупателю % уже направлялось оповещение за последние два календарных дня',
            v_customer_id;
    END IF;

    RETURN NEW;
END;
$$;


CREATE OR REPLACE TRIGGER check_notification
BEFORE INSERT OR UPDATE OR DELETE ON order_notifications
FOR EACH ROW
EXECUTE FUNCTION trg_check_notification();


INSERT INTO order_notifications (order_id, message)
VALUES (6, 'Ваш заказ готов к выдаче')
RETURNING *;

INSERT INTO order_notifications (order_id, message)
VALUES (6, 'Напоминаем о необходимости забрать заказ');


UPDATE order_notifications
SET message = 'Новый текст'
WHERE order_id = 6;


SELECT * FROM order_notifications;




TRUNCATE TABLE order_notifications RESTART IDENTITY;

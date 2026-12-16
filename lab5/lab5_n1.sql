/*
Первый запрос формирует отчет по наиболее используемым прайс-листам за последний год.
В результате должны выводиться название и номер прайс-листа, количество оформленных заказов,
количество оплаченных заказов, количество различных покупателей, использовавших данный прайс-лист,
количество покупателей, имеющих право использовать прайс-листы данной категории,
а также доля использования прайс-листа в процентах как отношение этих двух величин.
*/
-- информация по каждому прайсу
WITH order_stats AS (
    SELECT
        pl.price_list_id,
        pl.category_id,
        pc.price_list_type,
        COUNT(o.order_id) AS order_count,
        COUNT(o.paid_at) AS paid_order_count,
        COUNT(DISTINCT o.customer_id) AS customer_count
    FROM price_lists AS pl
    JOIN price_categories AS pc
        ON pc.category_id = pl.category_id
    LEFT JOIN customer_orders AS o
        ON o.price_list_id = pl.price_list_id
        AND o.issued_at >= CURRENT_DATE - INTERVAL '1 year'
        AND o.issued_at < CURRENT_DATE + 1
    GROUP BY pl.price_list_id, pl.category_id, pc.price_list_type
    HAVING COUNT(o.order_id) > 0
),
    -- кто пользовался прайс листом
eligible_customers AS (
    SELECT
        category_id,
        COUNT(*) AS eligible_customer_count
    FROM customers
    GROUP BY category_id
)
SELECT
    s.price_list_type,
    s.price_list_id,
    s.order_count,
    s.paid_order_count,
    s.customer_count,
    COALESCE(e.eligible_customer_count, 0) AS eligible_customer_count,
    ROUND(
        100.0 * s.customer_count / NULLIF(e.eligible_customer_count, 0),
        2
    ) AS usage_percent
FROM order_stats AS s
LEFT JOIN eligible_customers AS e
    ON e.category_id = s.category_id
ORDER BY s.order_count DESC, s.price_list_id;
/*
Третий запрос предназначен для получения информации о прайс-листах,
которые не использовались клиентами за последние полгода.
В отчете должна содержаться информация о самом прайс-листе,
общее количество товаров, для которых в нём установлена цена,
количество различных видов проданных товаров, количество клиентов,
использовавших данный прайс-лист, и дата его последнего использования.
*/

WITH recent_usage AS (
    SELECT DISTINCT o.price_list_id
    FROM customer_orders AS o
    WHERE o.issued_at >= CURRENT_DATE - INTERVAL '6 months'
      AND o.issued_at < CURRENT_DATE + 1
),
list_sizes AS (
    SELECT
        price_list_id,
        COUNT(*) AS priced_product_count
    FROM price_list_items
    GROUP BY price_list_id
),
usage_history AS (
    SELECT
        o.price_list_id,
        COUNT(DISTINCT o.customer_id) AS customer_count,
        COUNT(DISTINCT oi.product_id) FILTER (
            WHERE o.paid_at < CURRENT_DATE + 1
        ) AS sold_product_count,
        MAX(o.issued_at)::date AS last_used
    FROM customer_orders AS o
    LEFT JOIN order_items AS oi
        ON oi.order_id = o.order_id
    WHERE o.issued_at < CURRENT_DATE + 1
    GROUP BY o.price_list_id
)
SELECT
    pl.price_list_id,
    pc.price_list_type,
    pl.formed_on,
    e.full_name AS supervisor,
    COALESCE(ls.priced_product_count, 0) AS priced_product_count,
    COALESCE(uh.sold_product_count, 0) AS sold_product_count,
    COALESCE(uh.customer_count, 0) AS customer_count,
    uh.last_used
FROM price_lists AS pl
JOIN price_categories AS pc
    ON pc.category_id = pl.category_id
JOIN employees AS e
    ON e.employee_id = pl.supervisor_id
LEFT JOIN recent_usage AS ru
    ON ru.price_list_id = pl.price_list_id
LEFT JOIN list_sizes AS ls
    ON ls.price_list_id = pl.price_list_id
LEFT JOIN usage_history AS uh
    ON uh.price_list_id = pl.price_list_id
WHERE ru.price_list_id IS NULL
ORDER BY uh.last_used DESC NULLS LAST, pl.price_list_id;
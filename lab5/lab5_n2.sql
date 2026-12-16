/*
Второй запрос формирует отчет о продаже товаров за последние полгода.
В отчете указываются название товара, количество прайс-листов, в которых он присутствует,
средняя цена товара за анализируемый период, общее количество проданных единиц, общий доход от продаж,
прибыль от продаж как разница между доходом и закупочной стоимостью, а также дата последней продажи товара.
*/


WITH list_counts AS (
    SELECT
        product_id,
        COUNT(DISTINCT price_list_id) AS price_list_count
    FROM price_list_items
    GROUP BY product_id
),
sales AS (
    SELECT
        oi.product_id,
        SUM(oi.quantity) AS quantity_sold,
        SUM(oi.quantity * (oi.unit_price + oi.adjustment_amount)) AS revenue,
        MAX(o.paid_at)::date AS last_sale
    FROM customer_orders AS o
    JOIN order_items AS oi
        ON oi.order_id = o.order_id
    WHERE o.paid_at >= CURRENT_DATE - INTERVAL '6 months'
      AND o.paid_at < CURRENT_DATE + 1
    GROUP BY oi.product_id
)
SELECT
    p.name AS product_name,
    COALESCE(lc.price_list_count, 0) AS price_list_count,
    ROUND(s.revenue / NULLIF(s.quantity_sold, 0), 2) AS average_price,
    COALESCE(s.quantity_sold, 0) AS quantity_sold,
    ROUND(COALESCE(s.revenue, 0), 2) AS revenue,
    ROUND(COALESCE(s.revenue - s.quantity_sold * p.purchase_price, 0), 2) AS profit,
    s.last_sale
FROM products AS p
LEFT JOIN list_counts AS lc
    ON lc.product_id = p.product_id
LEFT JOIN sales AS s
    ON s.product_id = p.product_id
ORDER BY revenue DESC, p.name;



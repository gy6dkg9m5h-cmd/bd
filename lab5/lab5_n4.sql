/*
Четвёртый запрос формирует отчет по продажам и остаткам товаров с прогнозированием.
За заданный период необходимо вывести название товара, текущие остатки на складе,
количество продаж за период, сумму продаж,
среднее число дней между продажами и прогнозируемое количество дней,
на которое текущего остатка товара хватит.
*/

WITH params AS (
    SELECT
        (CURRENT_DATE - INTERVAL '6 months')::date AS date_from,
        CURRENT_DATE AS date_to
),
sale_events AS (
    SELECT
        o.order_id,
        oi.product_id,
        o.paid_at,
        SUM(oi.quantity) AS quantity_sold,
        SUM(oi.quantity * (oi.unit_price + oi.adjustment_amount)) AS revenue
    FROM order_items AS oi
    JOIN customer_orders AS o
        ON o.order_id = oi.order_id
    CROSS JOIN params AS period
    WHERE o.paid_at >= period.date_from
      AND o.paid_at < period.date_to + 1
    GROUP BY o.order_id, oi.product_id, o.paid_at
),
sale_intervals AS (
    SELECT
        product_id,
        quantity_sold,
        revenue,
        paid_at::date - MAX(paid_at::date) OVER (
            PARTITION BY product_id
            ORDER BY paid_at, order_id
            ROWS BETWEEN 1 PRECEDING AND 1 PRECEDING
        ) AS days_between_sales
    FROM sale_events
),
sales AS (
    SELECT
        product_id,
        COUNT(*) AS sales_count,
        SUM(quantity_sold) AS quantity_sold,
        SUM(revenue) AS revenue,
        AVG(days_between_sales) AS avg_days_between_sales
    FROM sale_intervals
    GROUP BY product_id
)
SELECT
    p.name AS product_name,
    p.stock_quantity,
    COALESCE(s.sales_count, 0) AS sales_count,
    COALESCE(s.quantity_sold, 0) AS quantity_sold,
    ROUND(COALESCE(s.revenue, 0), 2) AS revenue,
    ROUND(s.avg_days_between_sales, 2) AS avg_days_between_sales,
    CASE
        WHEN p.stock_quantity = 0 THEN 0
        ELSE ROUND(
            p.stock_quantity * (period.date_to - period.date_from + 1)
            / NULLIF(s.quantity_sold, 0),
            2
        )
    END AS stock_days
FROM products AS p
CROSS JOIN params AS period
LEFT JOIN sales AS s
    ON s.product_id = p.product_id
WHERE period.date_from <= period.date_to
ORDER BY revenue DESC, p.name;
/*
Пятый запрос предназначен для формирования рейтинга менеджеров по продажам по месяцам выбранного года.
Количество строк отчета должно соответствовать произведению количества менеджеров на 12 месяцев.
Для каждой строки необходимо вывести месяц года, имя менеджера, количество оформленных заказов,
сумму продаж, общее количество проданных товаров, самый популярный товар по количеству,
самый доходный товар по сумме продаж,
а также процент прироста или падения объема продаж по сравнению с предыдущим месяцем.
Для января значение изменения принимается равным 0%.
*/

WITH params AS (
    SELECT DATE '2026-01-01' AS year_start
),
months AS (
    SELECT series.month_start::date AS month_start
    FROM params AS p
    CROSS JOIN generate_series(
        p.year_start::timestamp,
        p.year_start + INTERVAL '11 months',
        INTERVAL '1 month'
    ) AS series(month_start)
),
managers AS (
    SELECT e.employee_id AS manager_id, e.full_name
    FROM employees AS e
    WHERE EXISTS (
        SELECT 1
        FROM employee_role_assignments AS a
        JOIN employee_roles AS r ON r.role_id = a.role_id
        WHERE a.employee_id = e.employee_id
          AND BTRIM(r.name) IN ('Менеджер', 'менеджер', 'МЕНЕДЖЕР')
    )
),
issued_orders AS (
    SELECT
        o.manager_id,
        DATE_TRUNC('month', o.issued_at)::date AS month_start,
        COUNT(*) AS order_count
    FROM customer_orders AS o
    CROSS JOIN params AS p
    WHERE o.issued_at >= p.year_start
      AND o.issued_at < p.year_start + INTERVAL '1 year'
    GROUP BY o.manager_id, DATE_TRUNC('month', o.issued_at)::date
),
product_sales AS (
    SELECT
        o.manager_id,
        DATE_TRUNC('month', o.paid_at)::date AS month_start,
        oi.product_id,
        SUM(oi.quantity) AS quantity_sold,
        SUM(oi.quantity * (oi.unit_price + oi.adjustment_amount)) AS revenue
    FROM customer_orders AS o
    JOIN order_items AS oi ON oi.order_id = o.order_id
    CROSS JOIN params AS p
    WHERE o.paid_at >= p.year_start
      AND o.paid_at < p.year_start + INTERVAL '1 year'
    GROUP BY o.manager_id, DATE_TRUNC('month', o.paid_at)::date, oi.product_id
),
ranked_products AS (
    SELECT
        ps.*,
        ROW_NUMBER() OVER (
            PARTITION BY ps.manager_id, ps.month_start
            ORDER BY ps.quantity_sold DESC, ps.product_id
        ) AS quantity_rank,
        ROW_NUMBER() OVER (
            PARTITION BY ps.manager_id, ps.month_start
            ORDER BY ps.revenue DESC, ps.product_id
        ) AS revenue_rank
    FROM product_sales AS ps
),
monthly_sales AS (
    SELECT
        rp.manager_id,
        rp.month_start,
        SUM(rp.quantity_sold) AS quantity_sold,
        SUM(rp.revenue) AS revenue,
        MAX(p.name) FILTER (WHERE rp.quantity_rank = 1) AS top_quantity_product,
        MAX(p.name) FILTER (WHERE rp.revenue_rank = 1) AS top_revenue_product
    FROM ranked_products AS rp
    JOIN products AS p ON p.product_id = rp.product_id
    GROUP BY rp.manager_id, rp.month_start
),
manager_months AS (
    SELECT
        mgr.manager_id,
        mgr.full_name AS manager_name,
        m.month_start,
        COALESCE(o.order_count, 0) AS order_count,
        COALESCE(s.revenue, 0) AS revenue,
        COALESCE(s.quantity_sold, 0) AS quantity_sold,
        s.top_quantity_product,
        s.top_revenue_product
    FROM months AS m
    CROSS JOIN managers AS mgr
    LEFT JOIN issued_orders AS o
        ON o.manager_id = mgr.manager_id AND o.month_start = m.month_start
    LEFT JOIN monthly_sales AS s
        ON s.manager_id = mgr.manager_id AND s.month_start = m.month_start
),
comparison AS (
    SELECT
        mm.*,
        DENSE_RANK() OVER (
            PARTITION BY mm.month_start ORDER BY mm.revenue DESC
        ) AS month_rank,
        LAG(mm.revenue) OVER (
            PARTITION BY mm.manager_id ORDER BY mm.month_start
        ) AS previous_revenue
    FROM manager_months AS mm
)
SELECT
    TO_CHAR(month_start, 'MM.YYYY') AS month,
    month_rank,
    manager_name,
    order_count,
    ROUND(revenue, 2) AS revenue,
    quantity_sold,
    top_quantity_product,
    top_revenue_product,
    CASE
        WHEN previous_revenue IS NULL THEN 0.00
        WHEN previous_revenue = 0 AND revenue = 0 THEN 0.00
        ELSE ROUND(
            100.0 * (revenue - previous_revenue) / NULLIF(previous_revenue, 0),
            2
        )
    END AS revenue_change_percent
FROM comparison
ORDER BY month_start, month_rank, manager_name, manager_id;
-- Migration: Criar views para consultas eficientes
-- Created at: 2025-10-06

-- View para resumo de pedidos com informações do cliente
CREATE VIEW order_summary AS
SELECT 
  o.id as order_id,
  o.created_at as order_date,
  o.status,
  o.total_amount,
  o.payment_method,
  o.payment_status,
  c.id as customer_id,
  c.full_name as customer_name,
  c.email as customer_email,
  c.phone as customer_phone,
  COUNT(oi.id) as items_count,
  SUM(oi.quantity) as total_items_quantity
FROM orders o
JOIN customers c ON o.customer_id = c.id
LEFT JOIN order_items oi ON o.id = oi.order_id
GROUP BY o.id, c.id, c.full_name, c.email, c.phone
ORDER BY o.created_at DESC;

-- View para produtos com informações da categoria e estatísticas
CREATE VIEW product_summary AS
SELECT 
  p.id as product_id,
  p.name as product_name,
  p.description,
  p.price,
  p.stock_quantity as current_stock,
  p.is_active,
  p.created_at,
  cat.name as category_name,
  COALESCE(sales.total_orders, 0) as total_orders,
  COALESCE(sales.total_quantity_sold, 0) as total_quantity_sold,
  COALESCE(sales.total_revenue, 0) as total_revenue,
  CASE 
    WHEN p.stock_quantity = 0 THEN 'out_of_stock'
    WHEN p.stock_quantity <= 10 THEN 'low_stock'
    ELSE 'in_stock'
  END as stock_status
FROM products p
LEFT JOIN categories cat ON p.category_id = cat.id
LEFT JOIN (
  SELECT 
    oi.product_id,
    COUNT(DISTINCT oi.order_id) as total_orders,
    SUM(oi.quantity) as total_quantity_sold,
    SUM(oi.total_price) as total_revenue
  FROM order_items oi
  JOIN orders o ON oi.order_id = o.id
  WHERE o.status NOT IN ('cancelled', 'refunded')
  GROUP BY oi.product_id
) sales ON p.id = sales.product_id
ORDER BY total_revenue DESC NULLS LAST;

-- View para estatísticas de clientes
CREATE VIEW customer_stats AS
SELECT 
  c.id as customer_id,
  c.full_name as customer_name,
  c.email,
  c.created_at as registration_date,
  COALESCE(stats.total_orders, 0) as total_orders,
  COALESCE(stats.total_spent, 0) as total_spent,
  COALESCE(stats.average_order_value, 0) as average_order_value,
  stats.last_order_date,
  stats.first_order_date,
  CASE 
    WHEN stats.last_order_date IS NULL THEN 'no_orders'
    WHEN stats.last_order_date < CURRENT_DATE - INTERVAL '90 days' THEN 'inactive'
    WHEN stats.total_orders >= 10 THEN 'vip'
    WHEN stats.total_orders >= 5 THEN 'regular'
    ELSE 'new'
  END as customer_segment
FROM customers c
LEFT JOIN (
  SELECT 
    o.customer_id,
    COUNT(*) as total_orders,
    SUM(o.total_amount) as total_spent,
    AVG(o.total_amount) as average_order_value,
    MAX(o.created_at::DATE) as last_order_date,
    MIN(o.created_at::DATE) as first_order_date
  FROM orders o
  WHERE o.status NOT IN ('cancelled', 'refunded')
  GROUP BY o.customer_id
) stats ON c.id = stats.customer_id
ORDER BY total_spent DESC NULLS LAST;

-- View para análise de vendas por categoria
CREATE VIEW category_sales AS
SELECT 
  cat.id as category_id,
  cat.name as category_name,
  COUNT(DISTINCT p.id) as total_products,
  COUNT(DISTINCT p.id) FILTER (WHERE p.is_active = true) as active_products,
  COALESCE(SUM(p.stock_quantity), 0) as total_stock,
  COALESCE(sales.total_orders, 0) as total_orders,
  COALESCE(sales.total_quantity_sold, 0) as total_quantity_sold,
  COALESCE(sales.total_revenue, 0) as total_revenue,
  COALESCE(sales.average_price, 0) as average_selling_price
FROM categories cat
LEFT JOIN products p ON cat.id = p.category_id
LEFT JOIN (
  SELECT 
    p.category_id,
    COUNT(DISTINCT oi.order_id) as total_orders,
    SUM(oi.quantity) as total_quantity_sold,
    SUM(oi.total_price) as total_revenue,
    AVG(oi.unit_price) as average_price
  FROM order_items oi
  JOIN products p ON oi.product_id = p.id
  JOIN orders o ON oi.order_id = o.id
  WHERE o.status NOT IN ('cancelled', 'refunded')
  GROUP BY p.category_id
) sales ON cat.id = sales.category_id
GROUP BY cat.id, cat.name, sales.total_orders, sales.total_quantity_sold, 
         sales.total_revenue, sales.average_price
ORDER BY total_revenue DESC NULLS LAST;

-- View para pedidos recentes com detalhes
CREATE VIEW recent_orders AS
SELECT 
  o.id as order_id,
  o.created_at as order_date,
  o.status,
  o.total_amount,
  o.payment_method,
  o.payment_status,
  c.full_name as customer_name,
  c.email as customer_email,
  string_agg(
    p.name || ' (qty: ' || oi.quantity || ')', 
    ', ' ORDER BY oi.created_at
  ) as items_summary,
  COUNT(oi.id) as items_count
FROM orders o
JOIN customers c ON o.customer_id = c.id
LEFT JOIN order_items oi ON o.id = oi.order_id
LEFT JOIN products p ON oi.product_id = p.id
WHERE o.created_at >= CURRENT_DATE - INTERVAL '7 days'
GROUP BY o.id, c.full_name, c.email
ORDER BY o.created_at DESC;

-- View para produtos em baixo estoque
CREATE VIEW low_stock_products AS
SELECT 
  p.id as product_id,
  p.name as product_name,
  p.stock_quantity,
  p.price,
  cat.name as category_name,
  COALESCE(sales.avg_monthly_sales, 0) as avg_monthly_sales,
  CASE 
    WHEN COALESCE(sales.avg_monthly_sales, 0) > 0 THEN
      ROUND(p.stock_quantity / (sales.avg_monthly_sales / 30.0), 1)
    ELSE NULL
  END as days_of_stock_remaining
FROM products p
LEFT JOIN categories cat ON p.category_id = cat.id
LEFT JOIN (
  SELECT 
    oi.product_id,
    AVG(monthly_sales.quantity) as avg_monthly_sales
  FROM order_items oi
  JOIN (
    SELECT 
      oi2.product_id,
      DATE_TRUNC('month', o.created_at) as month,
      SUM(oi2.quantity) as quantity
    FROM order_items oi2
    JOIN orders o ON oi2.order_id = o.id
    WHERE o.status NOT IN ('cancelled', 'refunded')
      AND o.created_at >= CURRENT_DATE - INTERVAL '6 months'
    GROUP BY oi2.product_id, DATE_TRUNC('month', o.created_at)
  ) monthly_sales ON oi.product_id = monthly_sales.product_id
  GROUP BY oi.product_id
) sales ON p.id = sales.product_id
WHERE p.is_active = true AND p.stock_quantity <= 20
ORDER BY p.stock_quantity ASC, days_of_stock_remaining ASC NULLS LAST;

-- View para análise de performance de vendas diária
CREATE VIEW daily_sales_performance AS
SELECT 
  DATE(o.created_at) as sale_date,
  COUNT(*) as total_orders,
  COUNT(*) FILTER (WHERE o.status = 'delivered') as completed_orders,
  SUM(o.total_amount) as total_revenue,
  SUM(o.total_amount) FILTER (WHERE o.status = 'delivered') as confirmed_revenue,
  AVG(o.total_amount) as average_order_value,
  COUNT(DISTINCT o.customer_id) as unique_customers
FROM orders o
WHERE o.created_at >= CURRENT_DATE - INTERVAL '30 days'
  AND o.status NOT IN ('cancelled', 'refunded')
GROUP BY DATE(o.created_at)
ORDER BY sale_date DESC;

-- Grant permissões para as views
GRANT SELECT ON order_summary TO authenticated;
GRANT SELECT ON product_summary TO authenticated;
GRANT SELECT ON customer_stats TO authenticated;
GRANT SELECT ON category_sales TO authenticated;
GRANT SELECT ON recent_orders TO authenticated;
GRANT SELECT ON low_stock_products TO authenticated;
GRANT SELECT ON daily_sales_performance TO authenticated;

-- Comentários sobre as views
COMMENT ON VIEW order_summary IS 
'Resumo de pedidos com informações do cliente e contagem de itens';

COMMENT ON VIEW product_summary IS 
'Produtos com estatísticas de vendas, categoria e status de estoque';

COMMENT ON VIEW customer_stats IS 
'Estatísticas detalhadas de clientes incluindo segmentação';

COMMENT ON VIEW category_sales IS 
'Análise de vendas agrupadas por categoria de produtos';

COMMENT ON VIEW recent_orders IS 
'Pedidos dos últimos 7 dias com resumo de itens';

COMMENT ON VIEW low_stock_products IS 
'Produtos com estoque baixo e estimativa de dias restantes';

COMMENT ON VIEW daily_sales_performance IS 
'Performance de vendas diária dos últimos 30 dias';
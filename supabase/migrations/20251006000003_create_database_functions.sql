-- Migration: Criar funções do banco para automação de processos
-- Created at: 2025-10-06

-- Função para calcular o total de um pedido
CREATE OR REPLACE FUNCTION calculate_order_total(order_uuid UUID)
RETURNS DECIMAL(10,2) AS $$
DECLARE
  total_amount DECIMAL(10,2);
BEGIN
  SELECT COALESCE(SUM(quantity * unit_price), 0)
  INTO total_amount
  FROM order_items
  WHERE order_id = order_uuid;
  
  RETURN total_amount;
END;
$$ LANGUAGE plpgsql;

-- Função para atualizar o total do pedido automaticamente
CREATE OR REPLACE FUNCTION update_order_total()
RETURNS TRIGGER AS $$
DECLARE
  affected_order_id UUID;
BEGIN
  -- Determinar qual pedido foi afetado
  IF TG_OP = 'DELETE' THEN
    affected_order_id := OLD.order_id;
  ELSE
    affected_order_id := NEW.order_id;
  END IF;
  
  -- Atualizar o total do pedido
  UPDATE orders
  SET total_amount = calculate_order_total(affected_order_id),
      updated_at = NOW()
  WHERE id = affected_order_id;
  
  RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

-- Trigger para atualizar total automaticamente quando itens mudam
CREATE TRIGGER trigger_update_order_total
  AFTER INSERT OR UPDATE OR DELETE ON order_items
  FOR EACH ROW EXECUTE FUNCTION update_order_total();

-- Função para verificar e atualizar estoque do produto
CREATE OR REPLACE FUNCTION check_and_update_stock(
  product_uuid UUID,
  quantity_needed INTEGER,
  operation_type TEXT DEFAULT 'decrease'
)
RETURNS BOOLEAN AS $$
DECLARE
  current_stock INTEGER;
  new_stock INTEGER;
BEGIN
  -- Buscar estoque atual com lock para evitar race conditions
  SELECT stock_quantity INTO current_stock
  FROM products
  WHERE id = product_uuid
  FOR UPDATE;
  
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Produto não encontrado: %', product_uuid;
  END IF;
  
  -- Calcular novo estoque
  IF operation_type = 'decrease' THEN
    new_stock := current_stock - quantity_needed;
    IF new_stock < 0 THEN
      RAISE EXCEPTION 'Estoque insuficiente. Disponível: %, Solicitado: %', current_stock, quantity_needed;
    END IF;
  ELSIF operation_type = 'increase' THEN
    new_stock := current_stock + quantity_needed;
  ELSE
    RAISE EXCEPTION 'Operação inválida: %. Use "increase" ou "decrease"', operation_type;
  END IF;
  
  -- Atualizar estoque
  UPDATE products
  SET stock_quantity = new_stock,
      updated_at = NOW()
  WHERE id = product_uuid;
  
  RETURN TRUE;
END;
$$ LANGUAGE plpgsql;

-- Função para processar um pedido (confirmar e reduzir estoque)
CREATE OR REPLACE FUNCTION process_order(order_uuid UUID)
RETURNS BOOLEAN AS $$
DECLARE
  order_record RECORD;
  item_record RECORD;
BEGIN
  -- Verificar se o pedido existe e está pendente
  SELECT * INTO order_record
  FROM orders
  WHERE id = order_uuid AND status = 'pending';
  
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Pedido não encontrado ou não está pendente: %', order_uuid;
  END IF;
  
  -- Verificar estoque de todos os itens primeiro
  FOR item_record IN
    SELECT oi.product_id, oi.quantity, p.name, p.stock_quantity
    FROM order_items oi
    JOIN products p ON oi.product_id = p.id
    WHERE oi.order_id = order_uuid
  LOOP
    IF item_record.stock_quantity < item_record.quantity THEN
      RAISE EXCEPTION 'Estoque insuficiente para produto %: disponível %, solicitado %',
        item_record.name, item_record.stock_quantity, item_record.quantity;
    END IF;
  END LOOP;
  
  -- Se chegou até aqui, pode processar o pedido
  -- Atualizar estoque de todos os produtos
  FOR item_record IN
    SELECT product_id, quantity
    FROM order_items
    WHERE order_id = order_uuid
  LOOP
    PERFORM check_and_update_stock(item_record.product_id, item_record.quantity, 'decrease');
  END LOOP;
  
  -- Atualizar status do pedido
  UPDATE orders
  SET status = 'confirmed',
      updated_at = NOW()
  WHERE id = order_uuid;
  
  RETURN TRUE;
END;
$$ LANGUAGE plpgsql;

-- Função para cancelar um pedido e restaurar estoque
CREATE OR REPLACE FUNCTION cancel_order(order_uuid UUID)
RETURNS BOOLEAN AS $$
DECLARE
  order_record RECORD;
  item_record RECORD;
BEGIN
  -- Verificar se o pedido pode ser cancelado
  SELECT * INTO order_record
  FROM orders
  WHERE id = order_uuid AND status IN ('pending', 'confirmed');
  
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Pedido não pode ser cancelado. Status atual deve ser pending ou confirmed';
  END IF;
  
  -- Se o pedido foi confirmado, restaurar estoque
  IF order_record.status = 'confirmed' THEN
    FOR item_record IN
      SELECT product_id, quantity
      FROM order_items
      WHERE order_id = order_uuid
    LOOP
      PERFORM check_and_update_stock(item_record.product_id, item_record.quantity, 'increase');
    END LOOP;
  END IF;
  
  -- Atualizar status do pedido
  UPDATE orders
  SET status = 'cancelled',
      updated_at = NOW()
  WHERE id = order_uuid;
  
  RETURN TRUE;
END;
$$ LANGUAGE plpgsql;

-- Função para atualizar status do pedido com validações
CREATE OR REPLACE FUNCTION update_order_status(
  order_uuid UUID,
  new_status order_status
)
RETURNS BOOLEAN AS $$
DECLARE
  current_status order_status;
BEGIN
  -- Buscar status atual
  SELECT status INTO current_status
  FROM orders
  WHERE id = order_uuid;
  
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Pedido não encontrado: %', order_uuid;
  END IF;
  
  -- Validar transições de status permitidas
  CASE current_status
    WHEN 'pending' THEN
      IF new_status NOT IN ('confirmed', 'cancelled') THEN
        RAISE EXCEPTION 'Transição inválida de % para %', current_status, new_status;
      END IF;
    WHEN 'confirmed' THEN
      IF new_status NOT IN ('processing', 'cancelled') THEN
        RAISE EXCEPTION 'Transição inválida de % para %', current_status, new_status;
      END IF;
    WHEN 'processing' THEN
      IF new_status NOT IN ('shipped', 'cancelled') THEN
        RAISE EXCEPTION 'Transição inválida de % para %', current_status, new_status;
      END IF;
    WHEN 'shipped' THEN
      IF new_status NOT IN ('delivered', 'refunded') THEN
        RAISE EXCEPTION 'Transição inválida de % para %', current_status, new_status;
      END IF;
    WHEN 'delivered' THEN
      IF new_status NOT IN ('refunded') THEN
        RAISE EXCEPTION 'Transição inválida de % para %', current_status, new_status;
      END IF;
    ELSE
      RAISE EXCEPTION 'Status % não permite alterações', current_status;
  END CASE;
  
  -- Atualizar status
  UPDATE orders
  SET status = new_status,
      updated_at = NOW()
  WHERE id = order_uuid;
  
  RETURN TRUE;
END;
$$ LANGUAGE plpgsql;

-- Função para obter estatísticas de vendas por período
CREATE OR REPLACE FUNCTION get_sales_stats(
  start_date DATE DEFAULT CURRENT_DATE - INTERVAL '30 days',
  end_date DATE DEFAULT CURRENT_DATE
)
RETURNS TABLE(
  total_orders BIGINT,
  total_revenue DECIMAL(10,2),
  average_order_value DECIMAL(10,2),
  top_products JSON
) AS $$
BEGIN
  RETURN QUERY
  WITH sales_data AS (
    SELECT 
      COUNT(*) as order_count,
      SUM(o.total_amount) as revenue,
      AVG(o.total_amount) as avg_order
    FROM orders o
    WHERE o.created_at::DATE BETWEEN start_date AND end_date
      AND o.status NOT IN ('cancelled', 'refunded')
  ),
  top_products_data AS (
    SELECT json_agg(
      json_build_object(
        'product_id', p.id,
        'product_name', p.name,
        'quantity_sold', SUM(oi.quantity),
        'revenue', SUM(oi.total_price)
      ) ORDER BY SUM(oi.quantity) DESC
    ) as products
    FROM order_items oi
    JOIN products p ON oi.product_id = p.id
    JOIN orders o ON oi.order_id = o.id
    WHERE o.created_at::DATE BETWEEN start_date AND end_date
      AND o.status NOT IN ('cancelled', 'refunded')
    LIMIT 10
  )
  SELECT 
    sd.order_count,
    sd.revenue,
    sd.avg_order,
    tpd.products
  FROM sales_data sd, top_products_data tpd;
END;
$$ LANGUAGE plpgsql;

-- Função para validar dados do endereço
CREATE OR REPLACE FUNCTION validate_address(address_data JSONB)
RETURNS BOOLEAN AS $$
BEGIN
  -- Verificar se contém campos obrigatórios
  IF NOT (address_data ? 'street' AND address_data ? 'city' AND 
          address_data ? 'state' AND address_data ? 'postal_code' AND 
          address_data ? 'country') THEN
    RAISE EXCEPTION 'Endereço deve conter: street, city, state, postal_code, country';
  END IF;
  
  -- Validar CEP brasileiro (formato: 12345-678 ou 12345678)
  IF address_data->>'country' = 'Brasil' THEN
    IF NOT (address_data->>'postal_code' ~ '^[0-9]{5}-?[0-9]{3}$') THEN
      RAISE EXCEPTION 'CEP inválido. Use o formato: 12345-678 ou 12345678';
    END IF;
  END IF;
  
  RETURN TRUE;
END;
$$ LANGUAGE plpgsql;

-- Grant permissões para as funções
GRANT EXECUTE ON FUNCTION calculate_order_total(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION check_and_update_stock(UUID, INTEGER, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION process_order(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION cancel_order(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION update_order_status(UUID, order_status) TO authenticated;
GRANT EXECUTE ON FUNCTION get_sales_stats(DATE, DATE) TO authenticated;
GRANT EXECUTE ON FUNCTION validate_address(JSONB) TO authenticated;

-- Comentários sobre as funções
COMMENT ON FUNCTION calculate_order_total(UUID) IS 
'Calcula o valor total de um pedido baseado nos itens';

COMMENT ON FUNCTION process_order(UUID) IS 
'Processa um pedido: verifica estoque, reduz quantidade e confirma pedido';

COMMENT ON FUNCTION cancel_order(UUID) IS 
'Cancela um pedido e restaura o estoque se necessário';

COMMENT ON FUNCTION update_order_status(UUID, order_status) IS 
'Atualiza status do pedido com validação de transições permitidas';

COMMENT ON FUNCTION get_sales_stats(DATE, DATE) IS 
'Retorna estatísticas de vendas para um período específico';
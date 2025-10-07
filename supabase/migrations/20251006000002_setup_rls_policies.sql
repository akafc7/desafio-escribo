-- Migration: Implementar Row-Level Security (RLS)
-- Created at: 2025-10-06

-- Habilitar RLS em todas as tabelas
ALTER TABLE categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE products ENABLE ROW LEVEL SECURITY;
ALTER TABLE customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE order_items ENABLE ROW LEVEL SECURITY;

-- Políticas para CATEGORIAS
-- Todos podem visualizar categorias
CREATE POLICY "Categorias são públicas para leitura" ON categories
  FOR SELECT USING (true);

-- Apenas administradores podem modificar categorias
CREATE POLICY "Apenas admins podem inserir categorias" ON categories
  FOR INSERT WITH CHECK (
    EXISTS (
      SELECT 1 FROM auth.users 
      WHERE auth.users.id = auth.uid() 
      AND auth.users.raw_app_meta_data->>'role' = 'admin'
    )
  );

CREATE POLICY "Apenas admins podem atualizar categorias" ON categories
  FOR UPDATE USING (
    EXISTS (
      SELECT 1 FROM auth.users 
      WHERE auth.users.id = auth.uid() 
      AND auth.users.raw_app_meta_data->>'role' = 'admin'
    )
  );

CREATE POLICY "Apenas admins podem deletar categorias" ON categories
  FOR DELETE USING (
    EXISTS (
      SELECT 1 FROM auth.users 
      WHERE auth.users.id = auth.uid() 
      AND auth.users.raw_app_meta_data->>'role' = 'admin'
    )
  );

-- Políticas para PRODUTOS
-- Todos podem visualizar produtos ativos
CREATE POLICY "Produtos ativos são públicos para leitura" ON products
  FOR SELECT USING (is_active = true);

-- Administradores podem ver todos os produtos
CREATE POLICY "Admins podem ver todos os produtos" ON products
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM auth.users 
      WHERE auth.users.id = auth.uid() 
      AND auth.users.raw_app_meta_data->>'role' = 'admin'
    )
  );

-- Apenas administradores podem modificar produtos
CREATE POLICY "Apenas admins podem inserir produtos" ON products
  FOR INSERT WITH CHECK (
    EXISTS (
      SELECT 1 FROM auth.users 
      WHERE auth.users.id = auth.uid() 
      AND auth.users.raw_app_meta_data->>'role' = 'admin'
    )
  );

CREATE POLICY "Apenas admins podem atualizar produtos" ON products
  FOR UPDATE USING (
    EXISTS (
      SELECT 1 FROM auth.users 
      WHERE auth.users.id = auth.uid() 
      AND auth.users.raw_app_meta_data->>'role' = 'admin'
    )
  );

CREATE POLICY "Apenas admins podem deletar produtos" ON products
  FOR DELETE USING (
    EXISTS (
      SELECT 1 FROM auth.users 
      WHERE auth.users.id = auth.uid() 
      AND auth.users.raw_app_meta_data->>'role' = 'admin'
    )
  );

-- Políticas para CLIENTES
-- Clientes podem ver apenas seus próprios dados
CREATE POLICY "Clientes podem ver seus próprios dados" ON customers
  FOR SELECT USING (user_id = auth.uid());

-- Administradores podem ver todos os clientes
CREATE POLICY "Admins podem ver todos os clientes" ON customers
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM auth.users 
      WHERE auth.users.id = auth.uid() 
      AND auth.users.raw_app_meta_data->>'role' = 'admin'
    )
  );

-- Usuários autenticados podem criar seu perfil de cliente
CREATE POLICY "Usuários podem criar seu perfil" ON customers
  FOR INSERT WITH CHECK (user_id = auth.uid());

-- Clientes podem atualizar seus próprios dados
CREATE POLICY "Clientes podem atualizar seus dados" ON customers
  FOR UPDATE USING (user_id = auth.uid());

-- Apenas administradores podem deletar clientes
CREATE POLICY "Apenas admins podem deletar clientes" ON customers
  FOR DELETE USING (
    EXISTS (
      SELECT 1 FROM auth.users 
      WHERE auth.users.id = auth.uid() 
      AND auth.users.raw_app_meta_data->>'role' = 'admin'
    )
  );

-- Políticas para PEDIDOS
-- Clientes podem ver apenas seus próprios pedidos
CREATE POLICY "Clientes podem ver seus pedidos" ON orders
  FOR SELECT USING (
    customer_id IN (
      SELECT id FROM customers WHERE user_id = auth.uid()
    )
  );

-- Administradores podem ver todos os pedidos
CREATE POLICY "Admins podem ver todos os pedidos" ON orders
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM auth.users 
      WHERE auth.users.id = auth.uid() 
      AND auth.users.raw_app_meta_data->>'role' = 'admin'
    )
  );

-- Clientes podem criar pedidos para si mesmos
CREATE POLICY "Clientes podem criar seus pedidos" ON orders
  FOR INSERT WITH CHECK (
    customer_id IN (
      SELECT id FROM customers WHERE user_id = auth.uid()
    )
  );

-- Clientes podem atualizar seus pedidos (apenas status específicos)
CREATE POLICY "Clientes podem cancelar pedidos próprios" ON orders
  FOR UPDATE USING (
    customer_id IN (
      SELECT id FROM customers WHERE user_id = auth.uid()
    )
    AND status IN ('pending', 'confirmed')
  )
  WITH CHECK (
    status = 'cancelled'
  );

-- Administradores podem atualizar qualquer pedido
CREATE POLICY "Admins podem atualizar pedidos" ON orders
  FOR UPDATE USING (
    EXISTS (
      SELECT 1 FROM auth.users 
      WHERE auth.users.id = auth.uid() 
      AND auth.users.raw_app_meta_data->>'role' = 'admin'
    )
  );

-- Apenas administradores podem deletar pedidos
CREATE POLICY "Apenas admins podem deletar pedidos" ON orders
  FOR DELETE USING (
    EXISTS (
      SELECT 1 FROM auth.users 
      WHERE auth.users.id = auth.uid() 
      AND auth.users.raw_app_meta_data->>'role' = 'admin'
    )
  );

-- Políticas para ITENS DO PEDIDO
-- Clientes podem ver itens de seus próprios pedidos
CREATE POLICY "Clientes podem ver itens de seus pedidos" ON order_items
  FOR SELECT USING (
    order_id IN (
      SELECT orders.id FROM orders
      JOIN customers ON orders.customer_id = customers.id
      WHERE customers.user_id = auth.uid()
    )
  );

-- Administradores podem ver todos os itens de pedidos
CREATE POLICY "Admins podem ver todos os itens" ON order_items
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM auth.users 
      WHERE auth.users.id = auth.uid() 
      AND auth.users.raw_app_meta_data->>'role' = 'admin'
    )
  );

-- Clientes podem adicionar itens aos seus pedidos
CREATE POLICY "Clientes podem adicionar itens aos seus pedidos" ON order_items
  FOR INSERT WITH CHECK (
    order_id IN (
      SELECT orders.id FROM orders
      JOIN customers ON orders.customer_id = customers.id
      WHERE customers.user_id = auth.uid()
      AND orders.status = 'pending'
    )
  );

-- Clientes podem atualizar itens de pedidos pendentes
CREATE POLICY "Clientes podem atualizar itens de pedidos pendentes" ON order_items
  FOR UPDATE USING (
    order_id IN (
      SELECT orders.id FROM orders
      JOIN customers ON orders.customer_id = customers.id
      WHERE customers.user_id = auth.uid()
      AND orders.status = 'pending'
    )
  );

-- Administradores podem modificar qualquer item
CREATE POLICY "Admins podem modificar itens" ON order_items
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM auth.users 
      WHERE auth.users.id = auth.uid() 
      AND auth.users.raw_app_meta_data->>'role' = 'admin'
    )
  );

-- Clientes podem deletar itens de pedidos pendentes
CREATE POLICY "Clientes podem deletar itens de pedidos pendentes" ON order_items
  FOR DELETE USING (
    order_id IN (
      SELECT orders.id FROM orders
      JOIN customers ON orders.customer_id = customers.id
      WHERE customers.user_id = auth.uid()
      AND orders.status = 'pending'
    )
  );

-- Função auxiliar para verificar se usuário é admin
CREATE OR REPLACE FUNCTION is_admin()
RETURNS BOOLEAN AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM auth.users 
    WHERE auth.users.id = auth.uid() 
    AND auth.users.raw_app_meta_data->>'role' = 'admin'
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Grant permissões necessárias
GRANT USAGE ON SCHEMA public TO authenticated;
GRANT ALL ON ALL TABLES IN SCHEMA public TO authenticated;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO authenticated;

-- Comentários sobre as políticas
COMMENT ON POLICY "Categorias são públicas para leitura" ON categories IS 
'Permite que todos os usuários vejam as categorias disponíveis';

COMMENT ON POLICY "Clientes podem ver seus próprios dados" ON customers IS 
'Garante que clientes só acessem seus próprios dados pessoais';

COMMENT ON POLICY "Clientes podem ver seus pedidos" ON orders IS 
'Permite que clientes vejam apenas seus próprios pedidos, garantindo privacidade';
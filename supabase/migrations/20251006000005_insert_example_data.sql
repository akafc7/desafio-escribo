-- Dados de exemplo para demonstração do sistema
-- Execute após aplicar todas as migrações

-- NOTA: Dados de clientes e pedidos foram removidos pois dependem de usuários do auth
-- Para testar, crie usuários via Supabase Auth primeiro

-- Inserir categorias de exemplo
INSERT INTO categories (id, name, description) VALUES
  ('550e8400-e29b-41d4-a716-446655440001', 'Eletrônicos', 'Produtos eletrônicos e gadgets'),
  ('550e8400-e29b-41d4-a716-446655440002', 'Roupas', 'Vestimentas e acessórios'),
  ('550e8400-e29b-41d4-a716-446655440003', 'Casa e Jardim', 'Produtos para casa e jardim'),
  ('550e8400-e29b-41d4-a716-446655440004', 'Smartphones', 'Telefones celulares e acessórios');

-- Criar subcategoria
UPDATE categories 
SET parent_id = '550e8400-e29b-41d4-a716-446655440001' 
WHERE id = '550e8400-e29b-41d4-a716-446655440004';

-- Inserir produtos de exemplo
INSERT INTO products (id, name, description, price, stock_quantity, category_id, image_urls, is_active) VALUES
  ('650e8400-e29b-41d4-a716-446655440001', 
   'Smartphone Galaxy S24', 
   'Smartphone Samsung Galaxy S24 128GB com câmera tripla de 50MP', 
   2999.99, 
   25, 
   '550e8400-e29b-41d4-a716-446655440004',
   ARRAY['https://example.com/galaxy-s24-1.jpg', 'https://example.com/galaxy-s24-2.jpg'],
   true),
   
  ('650e8400-e29b-41d4-a716-446655440002', 
   'iPhone 15 Pro', 
   'Apple iPhone 15 Pro 256GB com chip A17 Pro', 
   7999.99, 
   15, 
   '550e8400-e29b-41d4-a716-446655440004',
   ARRAY['https://example.com/iphone15-1.jpg'],
   true),
   
  ('650e8400-e29b-41d4-a716-446655440003', 
   'Notebook Dell Inspiron', 
   'Notebook Dell Inspiron 15 3000 Intel Core i5 8GB RAM 256GB SSD', 
   2499.99, 
   8, 
   '550e8400-e29b-41d4-a716-446655440001',
   ARRAY['https://example.com/dell-inspiron-1.jpg'],
   true),
   
  ('650e8400-e29b-41d4-a716-446655440004', 
   'Camiseta Polo Azul', 
   'Camiseta polo masculina azul marinho tamanho M', 
   89.99, 
   50, 
   '550e8400-e29b-41d4-a716-446655440002',
   ARRAY['https://example.com/polo-azul-1.jpg'],
   true),
   
  ('650e8400-e29b-41d4-a716-446655440005', 
   'Cadeira Gamer RGB', 
   'Cadeira gamer ergonômica com LED RGB e apoio lombar', 
   899.99, 
   5, 
   '550e8400-e29b-41d4-a716-446655440003',
   ARRAY['https://example.com/cadeira-gamer-1.jpg'],
   true);

-- Comentários sobre os dados de exemplo
COMMENT ON TABLE categories IS 'Dados de exemplo: 4 categorias incluindo eletrônicos, roupas, casa/jardim e smartphones';
COMMENT ON TABLE products IS 'Dados de exemplo: 5 produtos variados para demonstrar o catálogo';

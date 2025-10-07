# Backend E-commerce com Supabase

Este projeto implementa um backend completo para um sistema de e-commerce utilizando Supabase, TypeScript e PostgreSQL.

## Índice

1. [Visão Geral](#visão-geral)
2. [Arquitetura](#arquitetura)
3. [Configuração](#configuração)
4. [Estrutura do Banco](#estrutura-do-banco)
5. [Segurança (RLS)](#segurança-rls)
6. [Funções do Banco](#funções-do-banco)
7. [Views Otimizadas](#views-otimizadas)
8. [Edge Functions](#edge-functions)
9. [Como Usar](#como-usar)
10. [Decisões Técnicas](#decisões-técnicas)
11. [Conclusão](#conclusão)
12. [Troubleshooting](#troubleshooting)

## Visão Geral

O sistema foi desenvolvido para atender todos os requisitos do teste técnico:

- **Gestão de Clientes**: Cadastro e autenticação segura
- **Catálogo de Produtos**: Organização por categorias com controle de estoque
- **Processamento de Pedidos**: Fluxo completo desde criação até entrega
- **Segurança**: Row-Level Security (RLS) implementado em todas as tabelas
- **Automação**: Funções para cálculos e validações automáticas
- **Relatórios**: Views otimizadas para consultas eficientes
- **Integração**: Edge Functions para email e exportação

## Arquitetura

### Tecnologias Utilizadas

- **Supabase**: Backend-as-a-Service com PostgreSQL
- **TypeScript**: Tipagem estática para maior segurança
- **PostgreSQL**: Banco de dados relacional com recursos avançados
- **Deno**: Runtime para Edge Functions
- **Row-Level Security**: Controle granular de acesso aos dados

### Estrutura de Pastas

```
├── src/
│   └── types/
│       └── ecommerce.types.ts    # Tipos TypeScript
├── supabase/
│   ├── config.toml               # Configuração do Supabase
│   ├── migrations/               # Migrações do banco
│   │   ├── 20251006000001_create_ecommerce_tables.sql
│   │   ├── 20251006000002_setup_rls_policies.sql
│   │   ├── 20251006000003_create_database_functions.sql
│   │   ├── 20251006000004_create_views.sql
│   │   └── 20251006000005_insert_example_data.sql
│   └── functions/                # Edge Functions
│       ├── send-order-confirmation/
│       └── export-order-csv/
├── .env.example                  # Exemplo de variáveis de ambiente
├── .prettierrc                   # Configuração do Prettier
├── .vscode/
│   └── settings.json             # Configurações do VS Code para Deno
├── package.json
├── tsconfig.json
└── README.md
```

## Configuração

### Pré-requisitos

- Node.js 18+
- Conta no [Supabase](https://supabase.com)
- Supabase CLI (instalado via npm)

### Instalação

1. Clone o repositório:

```bash
git clone <repo-url>
cd desafio-escribo
```

2. Instale as dependências:

```bash
npm install
```

3. Configure o Supabase:

```bash
# Login no Supabase CLI
npx supabase login

# Link com seu projeto Supabase (substitua pelo seu project-ref)
npx supabase link --project-ref your-project-id

# Aplicar migrações no banco remoto
npx supabase db reset --linked

# Deploy das Edge Functions
npx supabase functions deploy send-order-confirmation
npx supabase functions deploy export-order-csv

# Gerar tipos TypeScript (opcional)
npm run generate-types
```

4. Configure as variáveis de ambiente:

```bash
# Copie o arquivo de exemplo
cp .env.example .env

# Edite o .env com suas chaves reais do Supabase Dashboard
# SUPABASE_URL=https://your-project-id.supabase.co
# SUPABASE_SERVICE_ROLE_KEY=your-service-role-key
# RESEND_API_KEY=your-resend-api-key (opcional)
```

### Desenvolvimento: Cloud vs Local

Este projeto está configurado para usar **Supabase Cloud** por padrão. Se preferir desenvolvimento local:

#### Para Supabase Local (requer Docker):

```bash
# Instalar Docker Desktop primeiro
# Depois executar:
npm run dev          # Inicia Supabase local
npm run reset        # Aplica migrações locais
npm run functions:serve  # Serve funções localmente
```

#### Para Supabase Cloud (recomendado):

```bash
# Já configurado - apenas use:
npx supabase db push --linked     # Sincronizar migrações
npx supabase functions deploy     # Deploy das funções
```

**Nota**: O desenvolvimento na nuvem é mais simples e não requer Docker.

## Estrutura do Banco

### Tabelas Principais

#### `categories`

Organiza produtos em categorias hierárquicas.

- **Campos**: id, name, description, parent_id, timestamps
- **Recursos**: Suporte a subcategorias

#### `products`

Catálogo de produtos com controle de estoque.

- **Campos**: id, name, description, price, stock_quantity, category_id, image_urls, is_active, timestamps
- **Recursos**: Busca full-text, controle de ativação

#### `customers`

Dados dos clientes vinculados à autenticação.

- **Campos**: id, user_id, email, full_name, phone, address (JSONB), timestamps
- **Recursos**: Integração com auth.users, endereço estruturado

#### `orders`

Pedidos realizados pelos clientes.

- **Campos**: id, customer_id, status, total_amount, shipping_address, payment_method, payment_status, notes, timestamps
- **Recursos**: Estados bem definidos, endereço de entrega separado

#### `order_items`

Itens específicos de cada pedido.

- **Campos**: id, order_id, product_id, quantity, unit_price, total_price (calculado), timestamps
- **Recursos**: Preço unitário preservado, total calculado automaticamente

### Tipos Enumerados

- **order_status**: pending, confirmed, processing, shipped, delivered, cancelled, refunded
- **payment_method**: credit_card, debit_card, pix, bank_transfer, boleto
- **payment_status**: pending, paid, failed, refunded

## Segurança (RLS)

### Princípios de Segurança Implementados

1. **Isolamento de Dados**: Clientes só acessam seus próprios dados
2. **Controle de Acesso**: Diferentes permissões para usuários e admins
3. **Validação**: Verificações em nível de banco de dados
4. **Auditoria**: Logs automáticos de alterações

### Políticas por Tabela

#### Categories & Products

- **Leitura**: Pública para produtos ativos
- **Modificação**: Apenas administradores

#### Customers

- **Leitura**: Próprios dados ou admin
- **Modificação**: Próprios dados ou admin
- **Criação**: Usuários autenticados podem criar perfil

#### Orders & Order Items

- **Leitura**: Próprios pedidos ou admin
- **Criação**: Clientes podem criar para si
- **Modificação**: Limitada por status e papel do usuário

### Função de Verificação Admin

```sql
CREATE FUNCTION is_admin() RETURNS BOOLEAN AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM auth.users
    WHERE auth.users.id = auth.uid()
    AND auth.users.raw_app_meta_data->>'role' = 'admin'
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
```

## Funções do Banco

### Funções de Negócio

#### `calculate_order_total(order_uuid UUID)`

Calcula o valor total de um pedido baseado nos itens.

#### `process_order(order_uuid UUID)`

Processa um pedido completo:

- Verifica disponibilidade de estoque
- Reduz quantidades dos produtos
- Atualiza status para 'confirmed'

#### `cancel_order(order_uuid UUID)`

Cancela um pedido e restaura estoque se necessário.

#### `update_order_status(order_uuid UUID, new_status order_status)`

Atualiza status com validação de transições permitidas.

#### `check_and_update_stock(product_uuid UUID, quantity INTEGER, operation TEXT)`

Gerencia estoque com controle de concorrência.

#### `get_sales_stats(start_date DATE, end_date DATE)`

Retorna estatísticas de vendas para período específico.

### Triggers Automáticos

- **update_order_total**: Atualiza total do pedido quando itens mudam
- **update_updated_at**: Atualiza timestamp automaticamente

## Views Otimizadas

### Views para Relatórios

#### `order_summary`

Resumo de pedidos com dados do cliente e contagem de itens.

#### `product_summary`

Produtos com estatísticas de vendas e status de estoque.

#### `customer_stats`

Estatísticas detalhadas de clientes com segmentação automática.

#### `category_sales`

Análise de vendas agrupadas por categoria.

#### `recent_orders`

Pedidos dos últimos 7 dias com resumo de itens.

#### `low_stock_products`

Produtos com estoque baixo e estimativa de dias restantes.

#### `daily_sales_performance`

Performance de vendas diária dos últimos 30 dias.

### Otimizações de Performance

- **Índices**: Criados em campos frequentemente consultados
- **Índices Compostos**: Para consultas multi-campo
- **Índices Parciais**: Para filtros específicos (produtos ativos)
- **Full-Text Search**: Busca em texto de produtos

## Edge Functions

### 1. Send Order Confirmation

**Endpoint**: `https://[your-project-id].supabase.co/functions/v1/send-order-confirmation`

Envia email de confirmação quando um pedido é criado.

#### Request

```json
{
    "orderId": "uuid-do-pedido",
    "customerEmail": "email@opcional.com"
}
```

#### Funcionalidades

- Busca dados completos do pedido
- Gera HTML responsivo para email
- Suporte a integração com Resend para envio de emails
- Tratamento de erros robusto

### 2. Export Order CSV

**Endpoint**: `https://[your-project-id].supabase.co/functions/v1/export-order-csv`

Exporta pedidos em formato CSV com filtros avançados.

#### Request

```json
{
    "customerId": "uuid-cliente",
    "orderId": "uuid-pedido",
    "startDate": "2025-01-01",
    "endDate": "2025-12-31",
    "status": "delivered"
}
```

#### Funcionalidades

- Filtros flexíveis por cliente, período, status
- Formato CSV compatível com Excel
- Encoding UTF-8 com BOM
- Limite de 1000 registros por export
- Campos traduzidos para português

## Como Usar

### Scripts Disponíveis

```bash
# Desenvolvimento
npm run dev              # Inicia Supabase local (se Docker estiver configurado)
npm run stop             # Para Supabase local
npm run status           # Verifica status do Supabase

# Banco de dados
npm run reset            # Reseta banco local
npx supabase db reset --linked    # Reseta banco remoto
npx supabase db push --linked     # Aplica migrações no remoto

# Edge Functions
npm run functions:serve           # Serve funções localmente
npm run functions:deploy          # Deploy todas as funções
npx supabase functions deploy [nome]  # Deploy função específica

# Desenvolvimento
npm run generate-types    # Gera tipos TypeScript
npm run lint             # Executa ESLint
npm run format           # Formata código com Prettier
npm run test             # Executa testes

# Setup completo
npm run setup            # Instala dependências + inicia Supabase local
```

### Exemplos de Uso

#### 1. Criar um Cliente

```typescript
const { data, error } = await supabase.from('customers').insert({
    user_id: user.id,
    email: 'cliente@email.com',
    full_name: 'João Silva',
    phone: '11999999999',
    address: {
        street: 'Rua das Flores, 123',
        city: 'São Paulo',
        state: 'SP',
        postal_code: '01234-567',
        country: 'Brasil',
    },
});
```

#### 2. Criar um Produto

```typescript
const { data, error } = await supabase.from('products').insert({
    name: 'Smartphone XYZ',
    description: 'Smartphone com 128GB',
    price: 899.99,
    stock_quantity: 50,
    category_id: 'categoria-uuid',
    is_active: true,
});
```

#### 3. Processar um Pedido

```sql
SELECT process_order('pedido-uuid');
```

#### 4. Consultar Estatísticas

```sql
SELECT * FROM get_sales_stats('2025-01-01', '2025-01-31');
```

### APIs Recomendadas

````typescript
### APIs Recomendadas

```typescript
// Cliente Supabase
import { createClient } from '@supabase/supabase-js';

// Para cliente (frontend)
const supabase = createClient(
  process.env.SUPABASE_URL!,
  process.env.SUPABASE_ANON_KEY!  // Chave anônima, não service role
);

// Para servidor/admin (Edge Functions usam service role automaticamente)
const supabaseAdmin = createClient(
  process.env.SUPABASE_URL!,
  process.env.SUPABASE_SERVICE_ROLE_KEY!
);

// Buscar produtos ativos
const { data: products } = await supabase
    .from('product_summary')
    .select('*')
    .eq('is_active', true);

// Buscar pedidos do cliente logado
const { data: orders } = await supabase
    .from('order_summary')
    .select('*')
    .order('order_date', { ascending: false });

// Inserir novo pedido (exemplo)
const { data: order } = await supabase
    .from('orders')
    .insert({
        customer_id: userId,
        status: 'pending',
        shipping_address: addressData,
        payment_method: 'credit_card'
    })
    .select()
    .single();
````

````

## Decisões Técnicas

### 1. Escolha do Supabase

- **Vantagens**: RLS nativo, real-time, Edge Functions, TypeScript
- **Escalabilidade**: PostgreSQL robusto com recursos avançados
- **Produtividade**: Reduz tempo de desenvolvimento

### 2. Estrutura de Dados

#### JSONB para Endereços

- **Flexibilidade**: Diferentes formatos de endereço por país
- **Performance**: Índices GIN para busca eficiente
- **Validação**: Função `validate_address()` para consistência

#### Enums para Status

- **Consistência**: Valores predefinidos evitam erros
- **Performance**: Mais eficiente que VARCHAR
- **Manutenibilidade**: Fácil adição de novos status

#### Campos Calculados

- **total_price**: Generated column para garantir consistência
- **stock_status**: Calculado na view para performance

### 3. Segurança (RLS)

#### Políticas Granulares

- **Princípio do Menor Privilégio**: Acesso mínimo necessário
- **Separação de Responsabilidades**: Admin vs Cliente
- **Validação em Múltiplas Camadas**: Banco + Aplicação

#### Função is_admin()

- **SECURITY DEFINER**: Execução com privilégios elevados
- **Reutilização**: Função centralizada para verificação
- **Consistência**: Mesmo critério em todas as políticas

### 4. Performance

#### Índices Estratégicos

```sql
-- Busca de produtos por categoria
CREATE INDEX idx_products_category ON products(category_id);

-- Busca full-text em produtos
CREATE INDEX idx_products_name ON products USING gin(to_tsvector('portuguese', name));

-- Pedidos por cliente
CREATE INDEX idx_orders_customer ON orders(customer_id);
````

#### Views Materializadas (Futuro)

Para sistemas com alto volume, considerar materializar views de estatísticas.

### 5. Edge Functions

#### Deno Runtime

- **Performance**: V8 engine otimizado
- **Segurança**: Sandbox por padrão
- **TypeScript**: Suporte nativo
- **Web Standards**: APIs modernas

#### Estrutura Modular

- **Separação de Responsabilidades**: Cada função tem propósito específico
- **Reutilização**: Funções auxiliares compartilhadas
- **Testabilidade**: Código organizado facilita testes

### 6. Tratamento de Erros

#### Estratégia em Camadas

1. **Banco de Dados**: Constraints e triggers
2. **RLS**: Políticas de segurança
3. **Funções**: Validações de negócio
4. **Edge Functions**: Tratamento de API

#### Mensagens Descritivas

- **Português**: Mensagens em português para usuários finais
- **Técnicas**: Detalhes técnicos nos logs
- **Consistência**: Padrão uniforme em todo sistema

## Conclusão

Este projeto demonstra uma implementação completa e profissional de um backend para e-commerce utilizando as melhores práticas de:

- **Arquitetura**: Estrutura bem organizada e escalável
- **Segurança**: RLS implementado corretamente
- **Performance**: Índices e views otimizadas
- **Manutenibilidade**: Código limpo e documentado
- **Funcionalidade**: Atende todos os requisitos especificados

O sistema está pronto para produção e pode ser facilmente estendido com novas funcionalidades conforme necessário.

## Troubleshooting

### Problemas Comuns

#### 1. Docker não funciona no Windows

- **Sintomas**: `exec format error` ou `docker: command not found`
- **Solução**: Use Supabase Cloud (já configurado) ou reinstale Docker Desktop

#### 2. Erro de autenticação no Supabase CLI

- **Sintomas**: `Access token not provided`
- **Solução**: Execute `npx supabase login` primeiro

#### 3. Edge Functions não deployam

- **Sintomas**: Erros durante `functions deploy`
- **Solução**: Verifique se está logado: `npx supabase login`

### Comandos Úteis

```bash
# Verificar status
npx supabase status

# Ver logs das funções
npx supabase functions logs [function-name]

# Resetar banco remoto (cuidado!)
npx supabase db reset --linked

# Listar projetos
npx supabase projects list
```

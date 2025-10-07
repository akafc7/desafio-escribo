import { serve } from 'https://deno.land/std@0.168.0/http/server.ts';
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import {
    UUID_REGEX,
    ORDER_STATUS_MAP,
    PAYMENT_METHOD_MAP,
    PAYMENT_STATUS_MAP,
    MAX_EXPORT_RECORDS,
    createSupabaseClient,
} from '../_shared/constants.ts';
import {
    ExportRequest,
    OrderExportData,
} from '../../../src/types/ecommerce.types.ts';

/**
 * Edge Function para exportação de pedidos em formato CSV
 * Endpoint: POST /functions/v1/export-order-csv
 *
 * @param req - Requisição HTTP com filtros opcionais
 * @returns Arquivo CSV com dados dos pedidos
 */
serve(async (req: Request) => {
    // Verificar método HTTP
    if (req.method !== 'POST') {
        return new Response(JSON.stringify({ error: 'Método não permitido' }), {
            status: 405,
            headers: { 'Content-Type': 'application/json' },
        });
    }

    try {
        // Parse do body da requisição
        const requestData: ExportRequest = await req.json();

        // Validar filtros se fornecidos
        if (
            requestData.customerId &&
            !UUID_REGEX.test(requestData.customerId)
        ) {
            return new Response(
                JSON.stringify({ error: 'customerId deve ser um UUID válido' }),
                {
                    status: 400,
                    headers: { 'Content-Type': 'application/json' },
                }
            );
        }

        if (requestData.orderId && !UUID_REGEX.test(requestData.orderId)) {
            return new Response(
                JSON.stringify({ error: 'orderId deve ser um UUID válido' }),
                {
                    status: 400,
                    headers: { 'Content-Type': 'application/json' },
                }
            );
        }

        // Configurar cliente Supabase
        const supabase = createSupabaseClient();

        // Construir query com filtros
        let query = supabase.from('orders').select(`
        id,
        created_at,
        status,
        total_amount,
        payment_method,
        payment_status,
        shipping_address,
        customers (
          id,
          full_name,
          email
        ),
        order_items (
          quantity,
          products (
            name
          )
        )
      `);

        // Aplicar filtros
        if (requestData.customerId) {
            query = query.eq('customer_id', requestData.customerId);
        }

        if (requestData.orderId) {
            query = query.eq('id', requestData.orderId);
        }

        if (requestData.status) {
            query = query.eq('status', requestData.status);
        }

        if (requestData.startDate) {
            query = query.gte('created_at', requestData.startDate);
        }

        if (requestData.endDate) {
            query = query.lte(
                'created_at',
                requestData.endDate + 'T23:59:59.999Z'
            );
        }

        // Executar query
        const { data: ordersData, error } = await query
            .order('created_at', { ascending: false })
            .limit(MAX_EXPORT_RECORDS); // Limitar para evitar exports muito grandes

        if (error) {
            console.error('Erro ao buscar pedidos:', error);
            return new Response(
                JSON.stringify({ error: 'Erro ao buscar dados dos pedidos' }),
                {
                    status: 500,
                    headers: { 'Content-Type': 'application/json' },
                }
            );
        }
        if (!ordersData || ordersData.length === 0) {
            return new Response(
                JSON.stringify({
                    error: 'Nenhum pedido encontrado com os filtros especificados',
                }),
                {
                    status: 404,
                    headers: { 'Content-Type': 'application/json' },
                }
            );
        }

        // Transformar dados para export
        const exportData: OrderExportData[] = ordersData.map((order: any) => {
            const customer = order.customers;
            const items = order.order_items || [];
            const productNames = items
                .map(
                    (item: any) =>
                        `${item.products?.name || 'N/A'} (${item.quantity}x)`
                )
                .join('; ');

            let shippingAddress = 'N/A';
            if (order.shipping_address) {
                const addr = order.shipping_address;
                shippingAddress = `${addr.street || ''}, ${addr.city || ''}, ${addr.state || ''} - CEP: ${addr.postal_code || ''}`;
            }

            return {
                order_id: order.id,
                order_date: new Date(order.created_at).toLocaleDateString(
                    'pt-BR'
                ),
                status: getStatusText(order.status),
                customer_name: customer?.full_name || 'N/A',
                customer_email: customer?.email || 'N/A',
                total_amount: parseFloat(order.total_amount) || 0,
                payment_method: getPaymentMethodText(order.payment_method),
                payment_status: getPaymentStatusText(order.payment_status),
                items_count: items.length,
                product_names: productNames || 'N/A',
                shipping_address: shippingAddress,
            };
        });

        // Gerar CSV
        const csvContent = generateCSV(exportData);

        // Gerar nome do arquivo
        const timestamp = new Date().toISOString().split('T')[0];
        const filename = requestData.orderId
            ? `pedido_${requestData.orderId.slice(-8)}_${timestamp}.csv`
            : `pedidos_export_${timestamp}.csv`;

        // Retornar CSV
        return new Response(csvContent, {
            status: 200,
            headers: {
                'Content-Type': 'text/csv; charset=utf-8',
                'Content-Disposition': `attachment; filename="${filename}"`,
                'Access-Control-Allow-Origin': '*',
                'Access-Control-Allow-Headers': 'Content-Type',
            },
        });
    } catch (error) {
        console.error('Erro na função:', error);
        return new Response(
            JSON.stringify({
                error: 'Erro interno do servidor',
                details:
                    error instanceof Error
                        ? error.message
                        : 'Erro desconhecido',
            }),
            {
                status: 500,
                headers: { 'Content-Type': 'application/json' },
            }
        );
    }
});

function generateCSV(data: OrderExportData[]): string {
    // Cabeçalhos do CSV
    const headers = [
        'ID do Pedido',
        'Data do Pedido',
        'Status',
        'Nome do Cliente',
        'Email do Cliente',
        'Valor Total (R$)',
        'Forma de Pagamento',
        'Status do Pagamento',
        'Qtd de Itens',
        'Produtos',
        'Endereço de Entrega',
    ];

    // Converter dados para linhas CSV
    const rows = data.map((order) => [
        order.order_id,
        order.order_date,
        order.status,
        order.customer_name,
        order.customer_email,
        order.total_amount.toFixed(2).replace('.', ','), // Formato brasileiro
        order.payment_method,
        order.payment_status,
        order.items_count.toString(),
        `"${order.product_names}"`, // Aspas para campos que podem conter vírgulas
        `"${order.shipping_address}"`,
    ]);

    // Montar CSV
    const csvLines = [headers.join(','), ...rows.map((row) => row.join(','))];

    // Adicionar BOM UTF-8 para compatibilidade com Excel
    const BOM = '\uFEFF';
    return BOM + csvLines.join('\n');
}

function getStatusText(status: string): string {
    return ORDER_STATUS_MAP[status] || status;
}

function getPaymentMethodText(method: string): string {
    return PAYMENT_METHOD_MAP[method] || method;
}

function getPaymentStatusText(status: string): string {
    return PAYMENT_STATUS_MAP[status] || status;
}

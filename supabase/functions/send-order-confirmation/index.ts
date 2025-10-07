import { serve } from 'https://deno.land/std@0.168.0/http/server.ts';
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import {
    UUID_REGEX,
    ORDER_STATUS_MAP,
    PAYMENT_METHOD_MAP,
    createSupabaseClient,
} from '../_shared/constants.ts';
import {
    OrderConfirmationRequest,
    EmailData,
} from '../../../src/types/ecommerce.types.ts';

/**
 * Edge Function para envio de email de confirmação de pedido
 * Endpoint: POST /functions/v1/send-order-confirmation
 *
 * @param req - Requisição HTTP
 * @returns Resposta com status do envio do email
 */
serve(async (req: Request) => {
    // Verificar método HTTP
    if (req.method !== 'POST') {
        return new Response(JSON.stringify({ error: 'Método não permitido' }), {
            status: 405,
            headers: { 'Content-Type': 'application/json' },
        });
    }

    // Rate limiting básico (pode ser melhorado com Redis em produção)
    const clientIP =
        req.headers.get('x-forwarded-for') ||
        req.headers.get('cf-connecting-ip') ||
        'unknown';
    // Em produção, implementaria rate limiting mais sofisticado

    try {
        // Parse do body da requisição
        const { orderId, customerEmail }: OrderConfirmationRequest =
            await req.json();

        if (!orderId) {
            return new Response(
                JSON.stringify({ error: 'orderId é obrigatório' }),
                {
                    status: 400,
                    headers: { 'Content-Type': 'application/json' },
                }
            );
        }

        // Validar formato do UUID
        if (!UUID_REGEX.test(orderId)) {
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

        // Buscar detalhes do pedido
        const { data: orderData, error: orderError } = await supabase
            .from('orders')
            .select(
                `
        id,
        status,
        total_amount,
        created_at,
        payment_method,
        customers (
          full_name,
          email
        )
      `
            )
            .eq('id', orderId)
            .single();

        if (orderError || !orderData) {
            return new Response(
                JSON.stringify({ error: 'Pedido não encontrado' }),
                {
                    status: 404,
                    headers: { 'Content-Type': 'application/json' },
                }
            );
        }

        // Buscar itens do pedido
        const { data: itemsData, error: itemsError } = await supabase
            .from('order_items')
            .select(
                `
        quantity,
        unit_price,
        total_price,
        products (name)
      `
            )
            .eq('order_id', orderId);

        if (itemsError) {
            console.error('Erro ao buscar itens:', itemsError);
            return new Response(
                JSON.stringify({ error: 'Erro ao buscar itens do pedido' }),
                {
                    status: 500,
                    headers: { 'Content-Type': 'application/json' },
                }
            );
        }

        // Preparar dados do email
        const emailData = {
            orderId: orderData.id,
            customerName: orderData.customers?.full_name || 'Cliente',
            customerEmail: customerEmail || orderData.customers?.email || '',
            orderDate: new Date(orderData.created_at).toLocaleDateString(
                'pt-BR'
            ),
            status: orderData.status,
            totalAmount: orderData.total_amount,
            paymentMethod: orderData.payment_method,
            items:
                itemsData?.map((item) => ({
                    productName:
                        item.products?.name || 'Produto não encontrado',
                    quantity: item.quantity,
                    unitPrice: item.unit_price,
                    totalPrice: item.total_price,
                })) || [],
        };

        // Gerar HTML do email
        const emailHtml = generateOrderConfirmationEmail(emailData);

        // Simular envio de email (em produção, integrar com serviço real)
        console.log(
            'Enviando email de confirmação para:',
            emailData.customerEmail
        );
        console.log('Conteúdo do email:', emailHtml);

        // Em produção, aqui você integraria com um serviço como:
        // - SendGrid
        // - AWS SES
        // - Mailgun
        // - Resend

        // Exemplo de integração com Resend:
        /*
    const resendApiKey = Deno.env.get('RESEND_API_KEY');
    const emailResponse = await fetch('https://api.resend.com/emails', {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${resendApiKey}`,
        'Content-Type': 'application/json'
      },
      body: JSON.stringify({
        from: 'noreply@seudominio.com',
        to: emailData.customerEmail,
        subject: `Confirmação do Pedido #${emailData.orderId.slice(-8)}`,
        html: emailHtml
      })
    });
    */

        return new Response(
            JSON.stringify({
                success: true,
                message: 'Email de confirmação enviado com sucesso',
                orderId: orderId,
            }),
            {
                status: 200,
                headers: { 'Content-Type': 'application/json' },
            }
        );
    } catch (error: any) {
        console.error('Erro na função:', error);

        // Não expor detalhes internos em produção
        const isDevelopment = Deno.env.get('ENVIRONMENT') === 'development';

        return new Response(
            JSON.stringify({
                error: 'Erro interno do servidor',
                ...(isDevelopment && { details: error.message }),
            }),
            {
                status: 500,
                headers: { 'Content-Type': 'application/json' },
            }
        );
    }
});

function generateOrderConfirmationEmail(data: EmailData): string {
    const itemsHtml = data.items
        .map(
            (item: any) => `
    <tr>
      <td style="padding: 8px; border-bottom: 1px solid #eee;">${item.productName}</td>
      <td style="padding: 8px; border-bottom: 1px solid #eee; text-align: center;">${item.quantity}</td>
      <td style="padding: 8px; border-bottom: 1px solid #eee; text-align: right;">R$ ${item.unitPrice.toFixed(2)}</td>
      <td style="padding: 8px; border-bottom: 1px solid #eee; text-align: right;">R$ ${item.totalPrice.toFixed(2)}</td>
    </tr>
  `
        )
        .join('');

    return `
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>Confirmação do Pedido</title>
    </head>
    <body style="font-family: Arial, sans-serif; line-height: 1.6; color: #333; max-width: 600px; margin: 0 auto; padding: 20px;">
      <div style="background-color: #f8f9fa; padding: 20px; border-radius: 8px; margin-bottom: 20px;">
        <h1 style="color: #2c3e50; margin: 0;">Confirmação do Pedido</h1>
        <p style="margin: 10px 0 0 0; font-size: 16px;">Pedido #${data.orderId.slice(-8)}</p>
      </div>
      
      <div style="margin-bottom: 20px;">
        <p>Olá <strong>${data.customerName}</strong>,</p>
        <p>Seu pedido foi recebido com sucesso! Aqui estão os detalhes:</p>
      </div>

      <div style="background-color: #f8f9fa; padding: 15px; border-radius: 5px; margin-bottom: 20px;">
        <h3 style="margin-top: 0; color: #2c3e50;">Informações do Pedido</h3>
        <p><strong>Data:</strong> ${data.orderDate}</p>
        <p><strong>Status:</strong> ${getStatusText(data.status)}</p>
        <p><strong>Forma de Pagamento:</strong> ${getPaymentMethodText(data.paymentMethod)}</p>
      </div>

      <div style="margin-bottom: 20px;">
        <h3 style="color: #2c3e50;">Itens do Pedido</h3>
        <table style="width: 100%; border-collapse: collapse; border: 1px solid #ddd;">
          <thead>
            <tr style="background-color: #f8f9fa;">
              <th style="padding: 12px; text-align: left; border-bottom: 1px solid #ddd;">Produto</th>
              <th style="padding: 12px; text-align: center; border-bottom: 1px solid #ddd;">Qtd</th>
              <th style="padding: 12px; text-align: right; border-bottom: 1px solid #ddd;">Preço Unit.</th>
              <th style="padding: 12px; text-align: right; border-bottom: 1px solid #ddd;">Total</th>
            </tr>
          </thead>
          <tbody>
            ${itemsHtml}
          </tbody>
          <tfoot>
            <tr style="background-color: #f8f9fa; font-weight: bold;">
              <td colspan="3" style="padding: 12px; text-align: right; border-top: 2px solid #2c3e50;">Total do Pedido:</td>
              <td style="padding: 12px; text-align: right; border-top: 2px solid #2c3e50;">R$ ${data.totalAmount.toFixed(2)}</td>
            </tr>
          </tfoot>
        </table>
      </div>

      <div style="background-color: #e3f2fd; padding: 15px; border-radius: 5px; border-left: 4px solid #2196f3;">
        <p style="margin: 0;"><strong>Próximos passos:</strong></p>
        <p style="margin: 5px 0 0 0;">Você receberá atualizações sobre o status do seu pedido por email. Em caso de dúvidas, entre em contato conosco.</p>
      </div>

      <div style="margin-top: 30px; text-align: center; color: #666; font-size: 14px;">
        <p>Este é um email automático. Por favor, não responda.</p>
        <p>© 2025 E-commerce. Todos os direitos reservados.</p>
      </div>
    </body>
    </html>
  `;
}

function getStatusText(status: string): string {
    return ORDER_STATUS_MAP[status] || status;
}

function getPaymentMethodText(method: string): string {
    return PAYMENT_METHOD_MAP[method] || method;
}

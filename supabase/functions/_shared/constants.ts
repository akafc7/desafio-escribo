/**
 * Constantes compartilhadas entre Edge Functions
 */

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

// Regex para validação de UUID
export const UUID_REGEX =
    /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

// Mapeamentos de status para português
export const ORDER_STATUS_MAP: { [key: string]: string } = {
    pending: 'Pendente',
    confirmed: 'Confirmado',
    processing: 'Em Processamento',
    shipped: 'Enviado',
    delivered: 'Entregue',
    cancelled: 'Cancelado',
    refunded: 'Reembolsado',
};

export const PAYMENT_METHOD_MAP: { [key: string]: string } = {
    credit_card: 'Cartão de Crédito',
    debit_card: 'Cartão de Débito',
    pix: 'PIX',
    bank_transfer: 'Transferência Bancária',
    boleto: 'Boleto Bancário',
};

export const PAYMENT_STATUS_MAP: { [key: string]: string } = {
    pending: 'Pendente',
    paid: 'Pago',
    failed: 'Falhou',
    refunded: 'Reembolsado',
};

// Limites para evitar abuso
export const MAX_EXPORT_RECORDS = 1000;
export const RATE_LIMIT_REQUESTS = 100; // por hora
export const RATE_LIMIT_WINDOW = 60 * 60 * 1000; // 1 hora em ms

// Headers CORS
export const CORS_HEADERS = {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization',
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

/**
 * Cria e configura cliente Supabase com validação de ambiente
 * @returns Cliente Supabase configurado
 * @throws Response com erro 500 se configuração estiver incompleta
 */
export function createSupabaseClient(): ReturnType<typeof createClient> {
    const supabaseUrl = Deno.env.get('SUPABASE_URL');
    const supabaseServiceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');

    if (!supabaseUrl || !supabaseServiceKey) {
        throw new Response(
            JSON.stringify({
                error: 'Configuração do servidor incompleta',
            }),
            {
                status: 500,
                headers: { 'Content-Type': 'application/json' },
            }
        );
    }

    return createClient(supabaseUrl, supabaseServiceKey);
}

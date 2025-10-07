export interface Customer {
    id: string;
    email: string;
    full_name: string;
    phone?: string;
    address?: Address;
    created_at: string;
    updated_at: string;
    user_id: string;
}

export interface Address {
    street: string;
    city: string;
    state: string;
    postal_code: string;
    country: string;
}

export interface Product {
    id: string;
    name: string;
    description?: string;
    price: number;
    stock_quantity: number;
    category_id?: string;
    image_urls?: string[];
    is_active: boolean;
    created_at: string;
    updated_at: string;
}

export interface Category {
    id: string;
    name: string;
    description?: string;
    parent_id?: string;
    created_at: string;
    updated_at: string;
}

export interface Order {
    id: string;
    customer_id: string;
    status: OrderStatus;
    total_amount: number;
    shipping_address: Address;
    payment_method: PaymentMethod;
    payment_status: PaymentStatus;
    notes?: string;
    created_at: string;
    updated_at: string;
}

export interface OrderItem {
    id: string;
    order_id: string;
    product_id: string;
    quantity: number;
    unit_price: number;
    total_price: number;
    created_at: string;
}

export enum OrderStatus {
    PENDING = 'pending',
    CONFIRMED = 'confirmed',
    PROCESSING = 'processing',
    SHIPPED = 'shipped',
    DELIVERED = 'delivered',
    CANCELLED = 'cancelled',
    REFUNDED = 'refunded',
}

export enum PaymentMethod {
    CREDIT_CARD = 'credit_card',
    DEBIT_CARD = 'debit_card',
    PIX = 'pix',
    BANK_TRANSFER = 'bank_transfer',
    BOLETO = 'boleto',
}

export enum PaymentStatus {
    PENDING = 'pending',
    PAID = 'paid',
    FAILED = 'failed',
    REFUNDED = 'refunded',
}

// Tipos para funções e views
export interface OrderSummary {
    order_id: string;
    customer_name: string;
    customer_email: string;
    order_date: string;
    total_amount: number;
    status: OrderStatus;
    items_count: number;
}

export interface ProductSummary {
    product_id: string;
    product_name: string;
    category_name?: string;
    current_stock: number;
    total_orders: number;
    revenue: number;
}

export interface CustomerStats {
    customer_id: string;
    customer_name: string;
    total_orders: number;
    total_spent: number;
    last_order_date?: string;
}

export interface OrderConfirmationRequest {
    orderId: string;
    customerEmail?: string;
}

export interface EmailData {
    orderId: string;
    customerName: string;
    customerEmail: string;
    orderDate: string;
    status: string;
    totalAmount: number;
    paymentMethod: string;
    items: Array<{
        productName: string;
        quantity: number;
        unitPrice: number;
        totalPrice: number;
    }>;
}

export interface ExportRequest {
    customerId?: string;
    orderId?: string;
    startDate?: string;
    endDate?: string;
    status?: string;
}

export interface OrderExportData {
    order_id: string;
    order_date: string;
    status: string;
    customer_name: string;
    customer_email: string;
    total_amount: number;
    payment_method: string;
    payment_status: string;
    items_count: number;
    product_names: string;
    shipping_address: string;
}

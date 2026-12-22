import '../../../../core/network/api_client.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/order.dart';

abstract final class OrderMapper {
  static Order order(Json j) {
    final pickup = j['pickup_point'];
    return Order(
      id: j['id'] as String,
      orderNumber: j['order_number'] as String,
      status: OrderStatus.parse(j['status'] as String?),
      orderDate: Fmt.parseDate(j['order_date'] as String?),
      estimatedDeliveryDate: Fmt.parseDate(j['estimated_delivery_date'] as String?),
      lines: [
        for (final l in (j['lines'] as List? ?? const []).cast<Json>())
          OrderLine(
            id: l['id'] as String,
            itemId: l['item_id'] as String?,
            reference: l['reference'] as String,
            designation: l['designation'] as String,
            quantity: l['quantity'] as int,
            // Montants TTC (repli HT pour une ancienne API).
            unitPrice: Fmt.parseAmount(l['unit_price_ttc'] ?? l['unit_price']),
            lineTotal: Fmt.parseAmount(l['line_total_ttc'] ?? l['line_total']),
            thumbnailUrl: l['thumbnail_url'] as String?,
            backorderQuantity: l['backorder_quantity'] as int? ?? 0,
          ),
      ],
      totalHt: Fmt.parseAmount(j['total_ht']) ?? 0,
      vat: Fmt.parseAmount(j['vat']) ?? 0,
      totalTtc: Fmt.parseAmount(j['total_ttc']) ?? 0,
      discount: Fmt.parseAmount(j['discount']) ?? 0,
      isPickup: j['fulfillment'] == 'pickup',
      pickupPointName: pickup is Map ? pickup['name'] as String? : null,
      pickupCode: j['pickup_code'] as String?,
      pickupQr: switch (j['pickup_qr']) {
        {'payload': final String payload, 'modules': final List<dynamic> modules} => PickupQr(
          payload: payload,
          modules: modules.cast<String>(),
        ),
        _ => null,
      },
      pickupDeadline: Fmt.parseDate(j['pickup_deadline'] as String?),
      deliveryAddress: j['delivery_address'] as String?,
      courierName: j['courier_name'] as String?,
      courierPhone: j['courier_phone'] as String?,
      trackingNumber: j['tracking_number'] as String?,
      paymentMethod: j['payment_method'] as String?,
      paymentOperator: j['payment_operator'] as String?,
      paymentStatus: OrderPaymentStatus.parse(j['payment_status'] as String?),
      invoiceNumber: j['invoice_number'] as String?,
      receivedByClient: j['received_by_client'] as bool? ?? false,
      createdAt: Fmt.parseDate(j['created_at'] as String?),
    );
  }
}

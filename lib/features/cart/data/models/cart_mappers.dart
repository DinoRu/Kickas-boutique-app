import '../../../../core/network/api_client.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/cart.dart';
import '../../domain/entities/checkout.dart';

abstract final class CartMappers {
  static Cart cart(Json j) => Cart(
    lines: [for (final l in (j['lines'] as List? ?? const []).cast<Json>()) line(l)],
    itemCount: j['item_count'] as int? ?? 0,
    totalHt: Fmt.parseAmount(j['total_ht']) ?? 0,
    vat: Fmt.parseAmount(j['vat']) ?? 0,
    totalTtc: Fmt.parseAmount(j['total_ttc']) ?? 0,
    estimatedDeliveryDays: j['estimated_delivery_days'] as int?,
    canCheckout: j['can_checkout'] as bool? ?? false,
    isPro: j['is_pro'] as bool? ?? false,
    proSavingsTtc: Fmt.parseAmount(j['pro_savings_ttc']) ?? 0,
  );

  static CartLine line(Json j) {
    final next = j['next_tier'] as Json?;
    return CartLine(
      itemId: j['item_id'] as String,
      reference: j['reference'] as String,
      designation: j['designation'] as String,
      thumbnailUrl: j['thumbnail_url'] as String?,
      // Montants TTC : le client voit des prix toutes taxes comprises (repli HT pour une ancienne API).
      unitPrice: Fmt.parseAmount(j['unit_price_ttc'] ?? j['unit_price']),
      quantity: j['quantity'] as int,
      lineTotal: Fmt.parseAmount(j['line_total_ttc'] ?? j['line_total']),
      stockQuantity: j['stock_quantity'] as int? ?? 0,
      deliveryDays: j['delivery_days'] as int?,
      available: j['available'] as bool? ?? true,
      issue: j['issue'] as String?,
      listUnitPrice: Fmt.parseAmount(j['list_unit_price_ttc'] ?? j['list_unit_price']),
      nextTierMinQty: next?['min_qty'] as int?,
      nextTierPriceTtc: Fmt.parseAmount(next?['price_ttc']),
      backorderQuantity: j['backorder_quantity'] as int? ?? 0,
    );
  }

  static PickupPoint pickupPoint(Json j) => PickupPoint(
    id: j['id'] as String,
    name: j['name'] as String,
    city: j['city'] as String,
    area: j['area'] as String?,
    address: j['address'] as String?,
    openingHours: j['opening_hours'] as String?,
    acceptsCash: j['accepts_cash'] as bool? ?? false,
  );

  static DeliveryAddress address(Json j) => DeliveryAddress(
    id: j['id'] as String,
    label: j['label'] as String? ?? '',
    recipient: j['recipient'] as String? ?? '',
    phone: j['phone'] as String? ?? '',
    city: j['city'] as String? ?? '',
    area: j['area'] as String? ?? '',
    details: j['details'] as String?,
    isDefault: j['is_default'] as bool? ?? false,
  );
}

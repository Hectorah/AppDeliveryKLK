import 'delivery_status.dart';

class DeliveryLocation {
  final double lat;
  final double lng;
  final String label;

  const DeliveryLocation({
    required this.lat,
    required this.lng,
    required this.label,
  });
}

class DeliveryCustomer {
  final String name;
  final String phone;
  final String address;
  final String reference;
  final double lat;
  final double lng;

  const DeliveryCustomer({
    required this.name,
    required this.phone,
    required this.address,
    required this.reference,
    required this.lat,
    required this.lng,
  });
}

class DeliveryStore {
  final String name;
  final String address;
  final double lat;
  final double lng;

  const DeliveryStore({
    required this.name,
    required this.address,
    required this.lat,
    required this.lng,
  });
}

class DeliveryOrderItem {
  final String name;
  final int qty;

  const DeliveryOrderItem({required this.name, required this.qty});
}

class RideHistoryItem {
  final String id;
  final String orderCode;
  final String zone;
  final DateTime deliveredAt;
  final String liquidationStatus;
  final double? driverAmount;

  const RideHistoryItem({
    required this.id,
    required this.orderCode,
    required this.zone,
    required this.deliveredAt,
    required this.liquidationStatus,
    this.driverAmount,
  });
}

class MyRidesSummary {
  final bool showDriverAmount;
  final int ridesToday;
  final int ridesWeek;
  final int ridesTotal;
  final int ridesPending;
  final double? pendingAmount;
  final List<RideHistoryItem> rides;

  const MyRidesSummary({
    required this.showDriverAmount,
    required this.ridesToday,
    required this.ridesWeek,
    required this.ridesTotal,
    required this.ridesPending,
    this.pendingAmount,
    required this.rides,
  });
}

class Delivery {
  final String id;
  final String pedidoId;
  final String orderCode;
  final DeliveryStatus status;
  final DeliveryStore store;
  final DeliveryCustomer customer;
  final List<DeliveryOrderItem> items;
  final double total;
  final String paymentMethod;
  final String zone;
  final DateTime createdAt;
  final String pinCode;
  final double? driverAmount;
  final String liquidationStatus;
  final double? distanceKm;
  final int? etaMinutes;

  const Delivery({
    required this.id,
    this.pedidoId = '',
    required this.orderCode,
    required this.status,
    required this.store,
    required this.customer,
    required this.items,
    this.total = 0,
    this.paymentMethod = 'Pagado en ecommerce',
    this.zone = '',
    required this.createdAt,
    this.pinCode = '',
    this.driverAmount,
    this.liquidationStatus = 'PENDIENTE',
    this.distanceKm,
    this.etaMinutes,
  });

  Delivery copyWith({
    DeliveryStatus? status,
    double? distanceKm,
    int? etaMinutes,
  }) {
    return Delivery(
      id: id,
      pedidoId: pedidoId,
      orderCode: orderCode,
      status: status ?? this.status,
      store: store,
      customer: customer,
      items: items,
      total: total,
      paymentMethod: paymentMethod,
      zone: zone,
      createdAt: createdAt,
      pinCode: pinCode,
      driverAmount: driverAmount,
      liquidationStatus: liquidationStatus,
      distanceKm: distanceKm ?? this.distanceKm,
      etaMinutes: etaMinutes ?? this.etaMinutes,
    );
  }
}

import '../domain/delivery.dart';
import '../domain/delivery_repository.dart';
import '../domain/delivery_status.dart';

class DeliveryMockRepository implements DeliveryRepository {
  DeliveryMockRepository() {
    _deliveries = _seed();
  }

  late final List<Delivery> _deliveries;

  @override
  Future<List<Delivery>> getDeliveries() async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final list = List<Delivery>.from(_deliveries);
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<Delivery?> getById(String id) async {
    for (final d in _deliveries) {
      if (d.id == id) return d;
    }
    return null;
  }

  @override
  Future<Delivery> advanceStatus(String id, {double? lat, double? lng}) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final index = _deliveries.indexWhere((d) => d.id == id);
    if (index < 0) throw StateError('Entrega no encontrada');
    final current = _deliveries[index];
    final next = current.status.next;
    if (next == null) return current;
    final updated = current.copyWith(status: next);
    _deliveries[index] = updated;
    return updated;
  }

  @override
  Future<Delivery> reportException({
    required String id,
    required String estado,
    required String motivo,
    double? lat,
    double? lng,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final index = _deliveries.indexWhere((d) => d.id == id);
    if (index < 0) throw StateError('Entrega no encontrada');
    final updated = _deliveries[index].copyWith(status: DeliveryStatus.fromApi(estado));
    _deliveries[index] = updated;
    return updated;
  }

  @override
  Future<Delivery> confirmDelivery({
    required String id,
    required String pin,
    double? lat,
    double? lng,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final index = _deliveries.indexWhere((d) => d.id == id);
    if (index < 0) throw StateError('Entrega no encontrada');
    final current = _deliveries[index];
    if (pin != current.pinCode) {
      throw StateError('PIN inválido (debe ser de 2 dígitos)');
    }
    final updated = current.copyWith(status: DeliveryStatus.entregado);
    _deliveries[index] = updated;
    return updated;
  }

  @override
  Future<void> setAvailability(bool disponible) async {}

  @override
  Future<MyRidesSummary> getMyRides() async {
    final completed = _deliveries.where((d) => d.status == DeliveryStatus.entregado).toList();
    return MyRidesSummary(
      showDriverAmount: true,
      ridesToday: completed.length,
      ridesWeek: completed.length + 6,
      ridesTotal: completed.length + 18,
      ridesPending: completed.length,
      pendingAmount: completed.fold<double>(0, (acc, d) => acc + (d.driverAmount ?? 3.5)),
      rides: completed
          .map(
            (d) => RideHistoryItem(
              id: d.id,
              orderCode: d.orderCode,
              zone: d.zone.isNotEmpty ? d.zone : d.customer.address,
              deliveredAt: d.createdAt,
              liquidationStatus: d.liquidationStatus,
              driverAmount: d.driverAmount ?? 3.5,
            ),
          )
          .toList(),
    );
  }

  List<Delivery> _seed() {
    final now = DateTime.now();
    return [
      Delivery(
        id: '101',
        pedidoId: '10482',
        orderCode: 'Ec-10482',
        status: DeliveryStatus.asignado,
        store: const DeliveryStore(
          name: 'Newmarket Casarapa',
          address: 'Av. Principal Casarapa, Guarenas',
          lat: 10.471781,
          lng: -66.607072,
        ),
        customer: const DeliveryCustomer(
          name: 'María González',
          phone: '+58 414-1234567',
          address: 'Urb. Nueva Casarapa, parcela 12',
          reference: 'Portón negro, frente a la plaza',
          lat: 10.4755,
          lng: -66.6120,
        ),
        items: const [
          DeliveryOrderItem(name: 'Combo supermercado', qty: 1),
          DeliveryOrderItem(name: 'Bebida 1.5L', qty: 2),
        ],
        zone: 'Nueva Casarapa',
        createdAt: now.subtract(const Duration(minutes: 12)),
        pinCode: '48',
        driverAmount: 3.50,
        distanceKm: 3.2,
        etaMinutes: 14,
      ),
      Delivery(
        id: '102',
        pedidoId: '10479',
        orderCode: 'Ec-10479',
        status: DeliveryStatus.enCamino,
        store: const DeliveryStore(
          name: 'Newmarket Palma Real',
          address: 'C.C. Palma Real, Guatire',
          lat: 10.471781,
          lng: -66.607072,
        ),
        customer: const DeliveryCustomer(
          name: 'Carlos Pérez',
          phone: '+58 424-5558899',
          address: 'Urb. Castillejo, Torre B, apto 4-A',
          reference: 'Recepción principal',
          lat: 10.4690,
          lng: -66.5980,
        ),
        items: const [
          DeliveryOrderItem(name: 'Pedido víveres', qty: 1),
        ],
        zone: 'Castillejo',
        createdAt: now.subtract(const Duration(minutes: 35)),
        pinCode: '73',
        driverAmount: 4.00,
        distanceKm: 1.8,
        etaMinutes: 8,
      ),
      Delivery(
        id: '103',
        pedidoId: '10475',
        orderCode: 'Ec-10475',
        status: DeliveryStatus.entregado,
        store: const DeliveryStore(
          name: 'Newmarket Casarapa',
          address: 'Av. Principal Casarapa, Guarenas',
          lat: 10.471781,
          lng: -66.607072,
        ),
        customer: const DeliveryCustomer(
          name: 'Ana Rodríguez',
          phone: '+58 412-7770011',
          address: 'Urb. Villa Panamericana, bloque 3',
          reference: 'Casa con rejas blancas',
          lat: 10.4680,
          lng: -66.6150,
        ),
        items: const [
          DeliveryOrderItem(name: 'Caja de víveres', qty: 1),
          DeliveryOrderItem(name: 'Artículos de limpieza', qty: 3),
        ],
        zone: 'Villa Panamericana',
        createdAt: now.subtract(const Duration(hours: 2)),
        pinCode: '11',
        driverAmount: 3.50,
        distanceKm: 4.1,
        etaMinutes: 0,
      ),
    ];
  }
}

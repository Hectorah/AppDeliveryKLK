import 'delivery.dart';

abstract class DeliveryRepository {
  Future<List<Delivery>> getDeliveries();
  Future<Delivery?> getById(String id);
  Future<Delivery> advanceStatus(String id, {double? lat, double? lng});
  Future<Delivery> reportException({
    required String id,
    required String estado,
    required String motivo,
    double? lat,
    double? lng,
  });
  Future<Delivery> confirmDelivery({
    required String id,
    required String pin,
    double? lat,
    double? lng,
  });
  Future<void> setAvailability(bool disponible);
  Future<MyRidesSummary> getMyRides();
}

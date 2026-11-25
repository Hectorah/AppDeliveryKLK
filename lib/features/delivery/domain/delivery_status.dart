import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

enum DeliveryStatus {
  pendienteAsignacion,
  asignado,
  aceptado,
  enTienda,
  enCamino,
  entregado,
  cancelado,
  fallido;

  static DeliveryStatus fromApi(String value) {
    switch (value) {
      case 'pendiente_asignacion':
        return DeliveryStatus.pendienteAsignacion;
      case 'asignado':
        return DeliveryStatus.asignado;
      case 'aceptado':
        return DeliveryStatus.aceptado;
      case 'en_tienda':
        return DeliveryStatus.enTienda;
      case 'en_camino':
        return DeliveryStatus.enCamino;
      case 'entregado':
        return DeliveryStatus.entregado;
      case 'cancelado':
        return DeliveryStatus.cancelado;
      case 'fallido':
        return DeliveryStatus.fallido;
      default:
        return DeliveryStatus.pendienteAsignacion;
    }
  }

  String get apiValue {
    switch (this) {
      case DeliveryStatus.pendienteAsignacion:
        return 'pendiente_asignacion';
      case DeliveryStatus.asignado:
        return 'asignado';
      case DeliveryStatus.aceptado:
        return 'aceptado';
      case DeliveryStatus.enTienda:
        return 'en_tienda';
      case DeliveryStatus.enCamino:
        return 'en_camino';
      case DeliveryStatus.entregado:
        return 'entregado';
      case DeliveryStatus.cancelado:
        return 'cancelado';
      case DeliveryStatus.fallido:
        return 'fallido';
    }
  }

  String get label {
    switch (this) {
      case DeliveryStatus.pendienteAsignacion:
        return 'Pendiente';
      case DeliveryStatus.asignado:
        return 'Asignado';
      case DeliveryStatus.aceptado:
        return 'Aceptado';
      case DeliveryStatus.enTienda:
        return 'En tienda';
      case DeliveryStatus.enCamino:
        return 'En camino';
      case DeliveryStatus.entregado:
        return 'Entregado';
      case DeliveryStatus.cancelado:
        return 'Cancelado';
      case DeliveryStatus.fallido:
        return 'Fallido';
    }
  }

  String get description {
    switch (this) {
      case DeliveryStatus.pendienteAsignacion:
        return 'Esperando asignación';
      case DeliveryStatus.asignado:
        return 'Tienes una entrega asignada';
      case DeliveryStatus.aceptado:
        return 'Entrega aceptada';
      case DeliveryStatus.enTienda:
        return 'Retirando pedido en tienda';
      case DeliveryStatus.enCamino:
        return 'En ruta hacia el cliente';
      case DeliveryStatus.entregado:
        return 'Entrega completada';
      case DeliveryStatus.cancelado:
        return 'Entrega cancelada';
      case DeliveryStatus.fallido:
        return 'No se pudo completar';
    }
  }

  Color get color {
    switch (this) {
      case DeliveryStatus.pendienteAsignacion:
        return AppColors.muted;
      case DeliveryStatus.asignado:
        return AppColors.info;
      case DeliveryStatus.aceptado:
        return AppColors.primary;
      case DeliveryStatus.enTienda:
        return AppColors.warning;
      case DeliveryStatus.enCamino:
        return AppColors.primaryDark;
      case DeliveryStatus.entregado:
        return AppColors.success;
      case DeliveryStatus.cancelado:
        return AppColors.danger;
      case DeliveryStatus.fallido:
        return AppColors.danger;
    }
  }

  Color get softColor {
    switch (this) {
      case DeliveryStatus.pendienteAsignacion:
        return AppColors.surfaceAlt;
      case DeliveryStatus.asignado:
        return AppColors.infoSoft;
      case DeliveryStatus.aceptado:
        return AppColors.primarySoft;
      case DeliveryStatus.enTienda:
        return AppColors.warningSoft;
      case DeliveryStatus.enCamino:
        return AppColors.primarySoft;
      case DeliveryStatus.entregado:
        return AppColors.successSoft;
      case DeliveryStatus.cancelado:
        return AppColors.dangerSoft;
      case DeliveryStatus.fallido:
        return AppColors.dangerSoft;
    }
  }

  IconData get icon {
    switch (this) {
      case DeliveryStatus.pendienteAsignacion:
        return Icons.schedule_rounded;
      case DeliveryStatus.asignado:
        return Icons.assignment_ind_rounded;
      case DeliveryStatus.aceptado:
        return Icons.thumb_up_alt_rounded;
      case DeliveryStatus.enTienda:
        return Icons.storefront_rounded;
      case DeliveryStatus.enCamino:
        return Icons.delivery_dining_rounded;
      case DeliveryStatus.entregado:
        return Icons.check_circle_rounded;
      case DeliveryStatus.cancelado:
        return Icons.cancel_rounded;
      case DeliveryStatus.fallido:
        return Icons.error_rounded;
    }
  }

  bool get isActive =>
      this == DeliveryStatus.asignado ||
      this == DeliveryStatus.aceptado ||
      this == DeliveryStatus.enTienda ||
      this == DeliveryStatus.enCamino;

  bool get isFinal =>
      this == DeliveryStatus.entregado ||
      this == DeliveryStatus.cancelado ||
      this == DeliveryStatus.fallido;

  DeliveryStatus? get next {
    switch (this) {
      case DeliveryStatus.asignado:
        return DeliveryStatus.aceptado;
      case DeliveryStatus.aceptado:
        return DeliveryStatus.enTienda;
      case DeliveryStatus.enTienda:
        return DeliveryStatus.enCamino;
      case DeliveryStatus.enCamino:
        return DeliveryStatus.entregado;
      default:
        return null;
    }
  }

  String? get nextActionLabel {
    switch (this) {
      case DeliveryStatus.asignado:
        return 'Aceptar entrega';
      case DeliveryStatus.aceptado:
        return 'Llegué a tienda';
      case DeliveryStatus.enTienda:
        return 'Iniciar ruta';
      case DeliveryStatus.enCamino:
        return 'Confirmar entrega';
      default:
        return null;
    }
  }
}

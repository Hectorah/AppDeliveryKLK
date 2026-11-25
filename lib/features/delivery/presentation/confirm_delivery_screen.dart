import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_env.dart';
import '../../../core/theme/app_colors.dart';
import 'delivery_controller.dart';

/// Pantalla de cierre rápido de entrega mediante PIN de 2 dígitos (sin foto).
class ConfirmDeliveryScreen extends StatefulWidget {
  const ConfirmDeliveryScreen({super.key, required this.deliveryId});
  final String deliveryId;

  @override
  State<ConfirmDeliveryScreen> createState() => _ConfirmDeliveryScreenState();
}

class _ConfirmDeliveryScreenState extends State<ConfirmDeliveryScreen> {
  final _pinCtrl = TextEditingController();
  String? _error;
  bool _loading = false;

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pin = _pinCtrl.text.trim();
    if (!RegExp(r'^\d{2}$').hasMatch(pin)) {
      setState(() => _error = 'Ingresa el PIN numérico de 2 dígitos.');
      return;
    }

    final controller = context.read<DeliveryController>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await controller.confirm(widget.deliveryId, pin);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Entrega confirmada correctamente')),
      );
      context.go('/');
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('StateError: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final delivery = context.watch<DeliveryController>().byId(widget.deliveryId);
    if (delivery == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Entrega no encontrada')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Confirmar entrega')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PIN de confirmación (2 dígitos)',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  'Solicita al cliente el código PIN de 2 dígitos que aparece en su pantalla de seguimiento. Al confirmar, el rastreo GPS se detendrá de inmediato.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _pinCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 2,
                  autofocus: true,
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .headlineMedium
                      ?.copyWith(letterSpacing: 16, fontWeight: FontWeight.bold),
                  onSubmitted: (_) => _loading ? null : _submit(),
                  decoration: const InputDecoration(
                    counterText: '',
                    hintText: '• •',
                  ),
                ),
                if (AppEnv.useMocks && delivery.pinCode.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'PIN demo (modo prueba): ${delivery.pinCode}',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.primary),
                  ),
                ],
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(_error!, style: const TextStyle(color: AppColors.danger)),
          ],
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _loading ? null : _submit,
            child: _loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Text('Confirmar entrega'),
          ),
        ],
      ),
    );
  }
}

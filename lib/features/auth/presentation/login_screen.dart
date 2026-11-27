import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_env.dart';
import '../../../core/theme/app_colors.dart';
import 'session_controller.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _userCtrl = TextEditingController(
    text: AppEnv.useMocks ? 'repartidor@klk.com.ve' : '',
  );
  final _passCtrl = TextEditingController(
    text: AppEnv.useMocks ? '123456' : '',
  );
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  String _friendlyError(Object e) {
    final raw = e.toString().replaceFirst('StateError: ', '').replaceFirst('Exception: ', '').trim();
    final lower = raw.toLowerCase();
    if (lower.contains('socketexception') || lower.contains('failed host lookup') || lower.contains('network')) {
      return 'No se pudo conectar. Verifica tu conexión e intenta nuevamente.';
    }
    if (lower.contains('timeout')) {
      return 'La solicitud tardó demasiado. Intenta nuevamente.';
    }
    if (lower.contains('401') || lower.contains('credencial') || lower.contains('contraseña incorrect') || lower.contains('password')) {
      return 'Correo o contraseña incorrectos.';
    }
    if (lower.contains('404')) {
      return 'No se encontró el servicio solicitado. Verifica la configuración de la tienda.';
    }
    if (lower.contains('500') || lower.contains('servidor')) {
      return 'Ocurrió un problema en el servidor. Intenta más tarde.';
    }
    if (raw.isEmpty) return 'Ocurrió un error inesperado. Intenta nuevamente.';
    if (raw.length > 140) return 'No se pudo completar la acción. Intenta nuevamente.';
    return raw;
  }

  Future<void> _openLinkTenantDialog() async {
    final ctrl = TextEditingController(
      text: context.read<SessionController>().linkedTenant?.codigoTienda ?? '',
    );
    final result = await showDialog<String>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Vincular tienda'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Ingresa la clave generada por tu administrador para vincular tu tienda.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Clave de tienda',
                prefixIcon: Icon(Icons.storefront_outlined),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(ctrl.text.trim()),
            child: const Text('Vincular'),
          ),
        ],
      ),
    );
    if (result == null || result.isEmpty || !mounted) return;
    try {
      final sessionCtrl = context.read<SessionController>();
      await sessionCtrl.linkTenant(result);
      if (sessionCtrl.suggestedUserFromQr != null && _userCtrl.text.isEmpty) {
        _userCtrl.text = sessionCtrl.suggestedUserFromQr!;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Vinculado a ${sessionCtrl.storeName}')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _friendlyError(e));
    }
  }

  Future<void> _submit() async {
    final sessionCtrl = context.read<SessionController>();
    if (!AppEnv.useMocks && sessionCtrl.linkedTenant == null) {
      setState(() => _error = 'Primero vincula el código de tu tienda.');
      return;
    }

    final user = _userCtrl.text.trim();
    final password = _passCtrl.text;
    if (user.isEmpty || password.isEmpty) {
      setState(() => _error = 'Ingresa tu correo y contraseña.');
      return;
    }

    setState(() => _error = null);
    try {
      await sessionCtrl.login(user: user, password: password);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final loading = session.isLoading;
    final tenant = session.linkedTenant;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.navy, AppColors.primary],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 92,
                        height: 92,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.asset(
                            'assets/logo/delivery.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'KLK Delivery',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            color: Colors.white,
                            fontSize: 30,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'App universal para repartidores',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                    ),
                    const SizedBox(height: 24),
                    if (session.forcedLogoutMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.gpp_bad_outlined, color: AppColors.danger),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                session.forcedLogoutMessage!,
                                style: const TextStyle(color: AppColors.danger, fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 30,
                            offset: const Offset(0, 14),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          InkWell(
                            onTap: loading ? null : _openLinkTenantDialog,
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    tenant != null ? Icons.verified_rounded : Icons.qr_code_scanner_rounded,
                                    color: tenant != null ? AppColors.success : AppColors.primary,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          tenant != null ? tenant.nombreComercial : 'Vincular tienda',
                                          style: Theme.of(context).textTheme.titleSmall,
                                        ),
                                        Text(
                                          tenant != null
                                              ? 'Código: ${tenant.codigoTienda} · Tocar para cambiar'
                                              : 'Ingresa la clave generada por tu administrador',
                                          style: Theme.of(context).textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            'Iniciar sesión',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Usa las credenciales creadas por tu tienda.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 18),
                          TextField(
                            controller: _userCtrl,
                            keyboardType: TextInputType.emailAddress,
                            maxLength: 80,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Correo',
                              prefixIcon: Icon(Icons.person_outline_rounded),
                              counterText: '',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _passCtrl,
                            obscureText: _obscure,
                            maxLength: 64,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => loading ? null : _submit(),
                            decoration: InputDecoration(
                              labelText: 'Contraseña',
                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                              counterText: '',
                              suffixIcon: IconButton(
                                onPressed: () => setState(() => _obscure = !_obscure),
                                icon: Icon(_obscure
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined),
                              ),
                            ),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: AppColors.danger.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.danger.withValues(alpha: 0.25)),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _error!,
                                      style: const TextStyle(color: AppColors.danger, fontSize: 13),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () => setState(() => _error = null),
                                    child: const Icon(Icons.close_rounded, color: AppColors.danger, size: 18),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          ElevatedButton(
                            onPressed: loading ? null : _submit,
                            child: loading
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : const Text('Entrar'),
                          ),
                          if (AppEnv.useMocks) ...[
                            const SizedBox(height: 10),
                            Text(
                              'Modo demo activo (USE_MOCKS=true).',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

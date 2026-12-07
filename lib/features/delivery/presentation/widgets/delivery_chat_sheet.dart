import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../domain/delivery.dart';
import '../delivery_controller.dart';
import 'ridery_driver_map_widgets.dart';

/// Botón reutilizable de Chat con contador de mensajes no leídos.
class DeliveryChatButton extends StatelessWidget {
  const DeliveryChatButton({
    super.key,
    required this.delivery,
    this.compact = false,
  });

  final Delivery delivery;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<DeliveryController>();
    if (!controller.canChat(delivery)) return const SizedBox.shrink();
    final unread = controller.unreadCountForPedido(delivery.pedidoId);

    if (compact) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          FloatingActionButton.small(
            heroTag: 'driver_open_chat_${delivery.id}',
            backgroundColor: kRouteElectricBlue,
            foregroundColor: Colors.white,
            shape: const CircleBorder(),
            tooltip: 'Chat con cliente',
            onPressed: () => showDeliveryChatSheet(context, delivery),
            child: const Icon(Icons.forum_rounded),
          ),
          if (unread > 0)
            Positioned(right: -2, top: -2, child: _UnreadBadge(count: unread)),
        ],
      );
    }

    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: kRouteElectricBlue,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: () => showDeliveryChatSheet(context, delivery),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.forum_rounded, size: 18),
          const SizedBox(width: 8),
          const Text(
            'Chat con cliente',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          if (unread > 0) ...[
            const SizedBox(width: 8),
            _UnreadBadge(count: unread),
          ],
        ],
      ),
    );
  }
}

class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFEF4444),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      child: Text(
        count > 9 ? '9+' : '$count',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w900,
          height: 1.1,
        ),
      ),
    );
  }
}

Future<void> showDeliveryChatSheet(
  BuildContext context,
  Delivery delivery,
) async {
  final controller = context.read<DeliveryController>();
  controller.setOpenChatPedido(delivery.pedidoId);
  try {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DeliveryChatSheet(delivery: delivery),
    );
  } finally {
    controller.setOpenChatPedido(null);
  }
}

/// Hoja de chat en tiempo real diseñada para repartidores:
/// incluye respuestas rápidas de 1 toque para evitar escribir mientras maneja.
class DeliveryChatSheet extends StatefulWidget {
  const DeliveryChatSheet({super.key, required this.delivery});
  final Delivery delivery;

  @override
  State<DeliveryChatSheet> createState() => _DeliveryChatSheetState();
}

class _DeliveryChatSheetState extends State<DeliveryChatSheet> {
  static const List<String> _quickReplies = [
    '¡Ya voy en camino! 🛵',
    'Saliendo de la tienda',
    'Llego en 5 minutos',
    'Ya estoy afuera en el punto',
    '¿Me confirmas una referencia?',
  ];

  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  bool _sending = false;
  int _lastMsgCount = 0;

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send(String raw, {bool clearInput = false}) async {
    final text = raw.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    if (clearInput) _inputCtrl.clear();

    final err = await context.read<DeliveryController>().sendChatMessage(
      widget.delivery,
      text,
    );
    if (!mounted) return;
    setState(() => _sending = false);

    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    } else {
      _scrollToBottom();
    }
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<DeliveryController>();
    final liveDelivery = controller.byId(widget.delivery.id) ?? widget.delivery;
    final messages = controller.messagesForPedido(liveDelivery.pedidoId);
    final canSend = controller.canChat(liveDelivery);

    if (messages.length != _lastMsgCount) {
      _lastMsgCount = messages.length;
      _scrollToBottom();
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final sheetBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC);
    final barBg = isDark ? const Color(0xFF131C31) : Colors.white;
    final incomingBubbleBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final incomingBorder = isDark ? const Color(0xFF26334D) : const Color(0xFFE2E8F0);
    final incomingText = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final chipBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFEEF2FF);
    final chipText = isDark ? const Color(0xFF93C5FD) : const Color(0xFF1E3A8A);
    final inputFill = isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9);

    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final sheetHeight = (MediaQuery.sizeOf(context).height * 0.84).clamp(
      420.0,
      740.0,
    );

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        height: sheetHeight,
        decoration: BoxDecoration(
          color: sheetBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            // Cabecera oscura moderna
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 14),
              decoration: const BoxDecoration(color: Color(0xFF0F172A)),
              child: Column(
                children: [
                  Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 21,
                        backgroundColor: kRouteElectricBlue.withValues(
                          alpha: 0.25,
                        ),
                        child: const Icon(
                          Icons.person_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              liveDelivery.customer.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: const BoxDecoration(
                                    color: kRideryMintAccent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${liveDelivery.orderCode} · ${liveDelivery.status.label}',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white70,
                        ),
                        tooltip: 'Cerrar chat',
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Lista de mensajes
            Expanded(
              child: messages.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 60,
                              height: 60,
                              decoration: BoxDecoration(
                                color: kRouteElectricBlue.withValues(
                                  alpha: 0.1,
                                ),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.chat_bubble_outline_rounded,
                                color: kRouteElectricBlue,
                                size: 28,
                              ),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Chat directo con el cliente',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Usa los mensajes rápidos de abajo para avisar con un solo toque sin soltar el volante.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF64748B),
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                      itemCount: messages.length,
                      itemBuilder: (ctx, i) {
                        final msg = messages[i];
                        if (msg.isSystem) {
                          return Center(
                            child: Container(
                              constraints: const BoxConstraints(maxWidth: 300),
                              margin: const EdgeInsets.symmetric(vertical: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF1E293B).withValues(alpha: 0.85)
                                    : const Color(0xFFE2E8F0).withValues(alpha: 0.75),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.info_outline_rounded,
                                    size: 13,
                                    color: isDark
                                        ? const Color(0xFF94A3B8)
                                        : const Color(0xFF475569),
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      msg.mensaje,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 11.2,
                                        fontWeight: FontWeight.w500,
                                        color: isDark
                                            ? const Color(0xFFCBD5E1)
                                            : const Color(0xFF475569),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }
                        final mine = msg.isFromDriver;
                        return Align(
                          alignment: mine
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.sizeOf(context).width * 0.76,
                            ),
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                            decoration: BoxDecoration(
                              color: mine ? kRouteElectricBlue : incomingBubbleBg,
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(18),
                                topRight: const Radius.circular(18),
                                bottomLeft: Radius.circular(mine ? 18 : 4),
                                bottomRight: Radius.circular(mine ? 4 : 18),
                              ),
                              border: mine
                                  ? null
                                  : Border.all(color: incomingBorder),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.04),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: mine
                                  ? CrossAxisAlignment.end
                                  : CrossAxisAlignment.start,
                              children: [
                                if (!mine)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 3),
                                    child: Text(
                                      msg.emisorNombre,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: kRouteElectricBlue,
                                      ),
                                    ),
                                  ),
                                Text(
                                  msg.mensaje,
                                  style: TextStyle(
                                    color: mine ? Colors.white : incomingText,
                                    fontSize: 14,
                                    height: 1.35,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _formatTime(msg.timestamp),
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: mine
                                            ? Colors.white70
                                            : const Color(0xFF94A3B8),
                                      ),
                                    ),
                                    if (mine) ...[
                                      const SizedBox(width: 4),
                                      const Icon(
                                        Icons.done_all_rounded,
                                        size: 13,
                                        color: Colors.white70,
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),

            // Respuestas rápidas de 1 toque + caja de texto
            if (canSend)
              Container(
                decoration: BoxDecoration(
                  color: barBg,
                  border: Border(
                    top: BorderSide(color: incomingBorder),
                  ),
                ),
                padding: const EdgeInsets.only(top: 10, bottom: 12),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 38,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          itemCount: _quickReplies.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (_, idx) {
                            final phrase = _quickReplies[idx];
                            return ActionChip(
                              avatar: const Icon(
                                Icons.bolt_rounded,
                                size: 16,
                                color: kRouteElectricBlue,
                              ),
                              label: Text(
                                phrase,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: chipText,
                                ),
                              ),
                              backgroundColor: chipBg,
                              side: BorderSide(
                                color: kRouteElectricBlue.withValues(
                                  alpha: 0.3,
                                ),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                              onPressed: _sending ? null : () => _send(phrase),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _inputCtrl,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                textInputAction: TextInputAction.send,
                                maxLength: 500,
                                buildCounter:
                                    (
                                      _, {
                                      required currentLength,
                                      required isFocused,
                                      maxLength,
                                    }) => null,
                                onSubmitted: (v) => _send(v, clearInput: true),
                                decoration: InputDecoration(
                                  hintText: 'Escribe un mensaje...',
                                  filled: true,
                                  fillColor: inputFill,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 11,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(999),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Material(
                              color: kRouteElectricBlue,
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: _sending
                                    ? null
                                    : () => _send(
                                        _inputCtrl.text,
                                        clearInput: true,
                                      ),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: _sending
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.send_rounded,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Container(
                width: double.infinity,
                color: barBg,
                padding: const EdgeInsets.all(14),
                child: const SafeArea(
                  top: false,
                  child: Text(
                    'El chat está cerrado para esta entrega.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

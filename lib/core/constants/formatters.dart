import 'package:intl/intl.dart';

class Formatters {
  Formatters._();

  static final currency = NumberFormat.currency(locale: 'es', symbol: r'$');
  static final time = DateFormat('HH:mm', 'es');
  static final dateTime = DateFormat('dd MMM, HH:mm', 'es');
}

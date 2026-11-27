import 'package:intl/date_symbol_data_local.dart';

/// `DateFormat(..., 'tr_TR')` kullanılmadan önce çağrılmalı; yoksa
/// `LocaleDataException` fırlatır.
Future<void> initLocales() => initializeDateFormatting('tr_TR');

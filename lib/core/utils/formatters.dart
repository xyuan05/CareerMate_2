import 'package:intl/intl.dart';

String formatDateTime(DateTime? value) =>
    value == null ? '' : DateFormat('dd MMM yyyy · HH:mm').format(value);

String formatDate(DateTime? value) =>
    value == null ? '' : DateFormat('dd MMM yyyy').format(value);

String formatFileSize(int bytes) {
  if (bytes >= 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / 1024).ceil()} KB';
}

String formatDuration(Duration d) {
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$m:$s';
}

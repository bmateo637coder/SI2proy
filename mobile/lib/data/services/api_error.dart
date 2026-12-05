import 'package:dio/dio.dart';

class SyncConflict extends StateError {
  SyncConflict(super.message);
}

String? apiDetail(dynamic value) {
  if (value is String && value.isNotEmpty) return value;
  if (value is Map)
    return apiDetail(value['detail'] ?? value['mensaje'] ?? value['msg']);
  if (value is List) {
    final messages = value.map(apiDetail).whereType<String>().take(3).toList();
    if (messages.isNotEmpty) return messages.join('\n');
  }
  return null;
}

String apiError(Object error) {
  if (error is DioException) {
    final data = error.response?.data;
    final detail = apiDetail(data);
    if (detail != null) return detail;
    if (error.response?.statusCode == 422)
      return 'Revisa los campos, columnas y filtros ingresados.';
    if (error.response?.statusCode == 401)
      return 'La sesión venció. Inicia sesión para conectar con el servidor.';
    if (error.response == null)
      return 'Sin conexión con el servidor. Puedes consultar los datos descargados en Offline.';
    return 'El servidor no pudo completar la solicitud. Vuelve a intentar.';
  }
  return error is StateError
      ? error.message.toString()
      : 'No se pudo completar la operación.';
}

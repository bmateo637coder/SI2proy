import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Backend controlado para probar errores de red sin crear ventas reales.
class MobileServer implements HttpClientAdapter {
  bool offline = false, loseReceipt = false;
  final requests = <RequestOptions>[];
  final accepted = <String>{};
  bool replicaConflict = false;
  final replicaReceipts = <String, Map<String, dynamic>>{};
  final replicaContracts = <Map<String, dynamic>>[];
  final replicaReports = <Map<String, dynamic>>[];
  final decisionScenarios = <Map<String, dynamic>>[];
  final decisionRequests = <Map<String, dynamic>>[];
  final decisionOffers = <Map<String, dynamic>>[];
  final decisionPreferences = <String, Map<String, dynamic>>{};
  final decisionReceipts = <String, Map<String, dynamic>>{};
  int decisionId = 1000;
  Map<String, dynamic> replicaBundle() => {
    'ci_usuario': profile['ci'],
    'id_tenant': null,
    'alcance': 'todas',
    'completo': true,
    'descargado_en': DateTime.now().toUtc().toIso8601String(),
    'datos': {
      'propiedades': [property(1), property(2)],
      'contratos': replicaContracts,
      'clientes': [
        for (final tid in [1, 2])
          {
            'id_cliente': tid,
            'id_tenant': tid,
            'nombre': 'Cliente de prueba',
            'ci': 'cliente-$tid',
            'correo': 'cliente$tid@example.test',
            'telefono': '123',
            'inmobiliaria': tid == 1 ? 'Raíces' : 'Horizonte',
          },
      ],
      'usuarios': [],
      'propietarios': [],
      'agentes': [],
      'reservas': [],
      'reportes': replicaReports,
      'planes': [],
      'roles': [],
      'sucursales': [
        for (final tid in [1, 2])
          {'id_sucursal': tid, 'id_tenant': tid, 'nombre': 'Matriz'},
      ],
    },
    'huellas': {'propiedad:1': 'a' * 64, 'propiedad:2': 'b' * 64},
  };
  static const profile = {
    'ci': 'saas-test',
    'nombre': 'Superadministrador',
    'correo': 'saas@example.test',
    'id_rol': 1,
    'id_tenant': null,
  };
  static const companies = [
    {'id_tenant': 1, 'nombre': 'Raíces'},
    {'id_tenant': 2, 'nombre': 'Horizonte'},
  ];
  Map<String, dynamic> property(int tenant) => {
    'id_propiedad': tenant,
    'id_tenant': tenant,
    'id_sucursal': tenant,
    'inmobiliaria': tenant == 1 ? 'Raíces' : 'Horizonte',
    'titulo': 'Casa $tenant',
    'direccion': 'Centro',
    'precio': 1000,
    'latitud': -17.78 - tenant * .01,
    'longitud': -63.18 - tenant * .01,
    'estado': 'Disponible',
    'version': 1,
    'tipo_operacion': 'Venta',
    'imagenes': [],
  };
  ResponseBody json(Object data) => ResponseBody.fromString(
    jsonEncode(data),
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (offline)
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'Offline controlado',
      );
    final tenant =
        int.tryParse(
          '${options.headers['X-Tenant-ID'] ?? options.extra['tenantId']}',
        ) ??
        1;
    final all = options.headers['X-Tenant-Scope'] == 'all';
    final data = options.data is String
        ? jsonDecode(options.data)
        : options.data;
    final decisionScope = all ? 'all' : '$tenant';
    if (options.path == '/api/servicios/sync' &&
        data is Map &&
        RegExp(r'^/api/(decisiones/|bolsa/)').hasMatch('${data['ruta']}')) {
      final uuid = '${data['uuid']}';
      if (decisionReceipts.containsKey(uuid))
        return json(decisionReceipts[uuid]!);
      final route = '${data['ruta']}', method = '${data['metodo']}';
      final values = Map<String, dynamic>.from(data['datos'] as Map);
      Map<String, dynamic> result;
      if (route == '/api/decisiones/escenarios' && method == 'POST') {
        result = {...values, 'id': decisionId++, 'version': 1};
        decisionScenarios.add({...result, 'scope': decisionScope});
      } else if (route.startsWith('/api/decisiones/escenarios/')) {
        final id = int.parse(route.split('/').last);
        final item = decisionScenarios.firstWhere(
          (r) => r['id'] == id && r['scope'] == decisionScope,
        );
        if ((data['version'] ?? values['version']) != item['version'])
          return ResponseBody.fromString(
            jsonEncode({
              'detail': {'mensaje': 'El escenario cambió.', 'servidor': item},
            }),
            409,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        if (method == 'DELETE') {
          decisionScenarios.remove(item);
          result = {'id': id, 'eliminado': true};
        } else {
          item.addAll({...values, 'version': (item['version'] as int) + 1});
          result = {...item}..remove('scope');
        }
      } else if (route == '/api/decisiones/preferencias') {
        final previous = decisionPreferences[decisionScope];
        result = {
          ...values,
          'version': ((previous?['version'] ?? 0) as int) + 1,
        };
        decisionPreferences[decisionScope] = result;
      } else if (route == '/api/bolsa/solicitudes') {
        result = {
          ...values,
          'id': decisionId++,
          'id_tenant': tenant,
          'inmobiliaria': tenant == 1 ? 'Raíces' : 'Horizonte',
          'version': 1,
          'estado': 'Abierta',
          'historial': [],
        };
        decisionRequests.add(result);
      } else if (route.startsWith('/api/bolsa/solicitudes/')) {
        final item = decisionRequests.firstWhere(
          (r) => r['id'] == int.parse(route.split('/').last),
        );
        item.addAll({
          'estado': 'Cerrada',
          'version': (item['version'] as int) + 1,
        });
        result = item;
      } else if (route == '/api/bolsa/propuestas') {
        result = {
          ...values,
          'id': decisionId++,
          'id_tenant': tenant,
          'solicitante_tenant': decisionRequests.firstWhere(
            (r) => r['id'] == values['id_solicitud'],
          )['id_tenant'],
          'inmobiliaria': tenant == 1 ? 'Raíces' : 'Horizonte',
          'inmueble': property(tenant),
          'version': 1,
          'estado': 'Propuesta',
          'historial': [],
        };
        decisionOffers.add(result);
      } else {
        final item = decisionOffers.firstWhere(
          (r) => r['id'] == int.parse(route.split('/').last),
        );
        item.addAll({
          'estado': values['accion'] == 'aceptar'
              ? 'Aceptada'
              : values['accion'] == 'confirmar'
              ? 'Acordada'
              : 'Rechazada',
          'version': (item['version'] as int) + 1,
        });
        result = item;
      }
      decisionReceipts[uuid] = Map<String, dynamic>.from(result);
      return json(result);
    }
    if (options.path == '/api/decisiones/datos')
      return json({
        'propiedades': [
          for (final tid in all ? [1, 2] : [tenant])
            {
              ...property(tid),
              'id': tid,
              'operacion': 'Venta',
              'superficie': 100 * tid,
              'habitaciones': tid + 1,
              'zona': 'Centro',
              'garaje': true,
              'amueblado': false,
              'caracteristicas': [],
            },
        ],
        'preferencias':
            decisionPreferences[decisionScope] ??
            {
              'hospitales': 3,
              'universidades': 3,
              'transporte': 3,
              'supermercados': 3,
              'radio_m': 2000,
              'version': 0,
            },
        'entornos': {
          '1': {
            'servicios': [
              {
                'nombre': 'Hospital de prueba',
                'categoria': 'hospitales',
                'distancia_m': 500,
                'url': 'https://www.openstreetmap.org/node/1',
              },
            ],
            'fuente': 'Fixture de pruebas',
            'fuente_url': 'https://www.openstreetmap.org/copyright',
            'actualizado_en': '2026-12-04T12:00:00Z',
            'aviso': 'Datos ficticios exclusivos de pruebas.',
          },
        },
      });
    if ([
      '/api/decisiones/escenarios',
      '/api/bolsa/solicitudes',
      '/api/bolsa/propuestas',
    ].contains(options.path))
      return json(
        options.path.endsWith('escenarios')
            ? [
                for (final item in decisionScenarios.where(
                  (r) => r['scope'] == decisionScope,
                ))
                  ({...item}..remove('scope')),
              ]
            : options.path.endsWith('solicitudes')
            ? decisionRequests
            : decisionOffers,
      );
    if (options.path.startsWith('/api/offline/reservas/') &&
        options.path.endsWith('/cancelar'))
      return json({
        'uuid': options.path.split('/')[4],
        'estado': 'cancelada',
        'motivo': 'Reserva cancelada.',
      });
    switch (options.path) {
      case '/api/oportunidades/opciones':
        return json({'agentes': [], 'clientes': [], 'propiedades': []});
      case '/api/oportunidades':
        return json([
          {
            'id': 1,
            'titulo': 'Casa familiar',
            'contacto': 'Cliente de prueba',
            'etapa': 'Nuevo',
            'importe': 1000,
            'probabilidad': 30,
            'version': 1,
            'inmobiliaria': 'Raíces',
            'historial': [],
          },
        ]);
      case '/api/workflow-ia':
        return json([
          {
            'id': 1,
            'texto': 'Visitar una casa hoy',
            'categoria': 'Visita',
            'urgencia': 'Alta',
            'modo': 'local',
            'justificacion': 'Palabras clave',
            'estado': 'Pendiente',
            'version': 1,
            'inmobiliaria': 'Raíces',
            'historial': [],
            'tareas': [
              {
                'titulo': 'Confirmar visita',
                'vence': '2026-11-22',
                'completada': false,
              },
            ],
          },
        ]);
      case '/api/health':
        return json({'status': 'ok'});
      case '/api/analitica/dashboard':
        return json({
          'modelo': {'estado': 'datos_insuficientes'},
          'predicciones': [],
        });
      case '/api/replica/datos':
        return json(replicaBundle());
      case '/api/replica/cambios':
        final id = data['uuid'] as String;
        var result = replicaReceipts[id];
        if (result == null) {
          final values = Map<String, dynamic>.from(data['datos']);
          final tid = data['id_tenant'];
          final contract = {
            ...values,
            'id_contrato': 100 + replicaContracts.length,
            'id_tenant': tid,
            'inmobiliaria': tid == 1 ? 'Raíces' : 'Horizonte',
            'cliente': 'Cliente de prueba',
            'propiedad': 'Casa $tid',
            'estado': 'Activo',
            'saldo_pendiente': values['monto_total'],
            'pagos': [],
            'cuotas': [],
          };
          if (!replicaConflict && data['tipo'] == 'contrato.crear')
            replicaContracts.add(contract);
          final report = {
            ...values,
            'id_reporte': replicaReports.length + 1,
            'id_tenant': tid,
          };
          if (!replicaConflict && data['tipo'] == 'reporte.guardar')
            replicaReports.add(report);
          result = {
            'uuid': id,
            'estado': replicaConflict ? 'conflicto' : 'confirmada',
            'data': data['tipo'] == 'contrato.crear' ? contract : report,
            'huellas': {},
            if (replicaConflict) 'motivo': 'Otro usuario cambió el precio.',
            if (replicaConflict) 'servidor': {...property(tid), 'precio': 1500},
          };
          replicaReceipts[id] = result;
        }
        if (loseReceipt) {
          loseReceipt = false;
          throw DioException.connectionError(
            requestOptions: options,
            reason: 'Respuesta perdida después de confirmar',
          );
        }
        return json(result);
      case '/login':
        return json({
          'access_token': 'test-only-token',
          'token_type': 'bearer',
          'user': profile,
        });
      case '/users/me':
        return json(profile);
      case '/admin/empresas':
        return json(companies);
      case '/api/moneda':
        return json({
          'tasas': {
            'USD': '1',
            'BOB': '6.96',
            'EUR': '0.9',
            'BRL': '5',
            'CLP': '900',
            'PEN': '3.7',
          },
          'actualizado_en': '2026-11-22T00:00:00Z',
          'proxima_actualizacion_unix': 9999999999,
          'vencidas': false,
          'fuente': 'Proveedor de pruebas',
          'fuente_url': 'https://example.test',
          'aviso': 'Tasa ficticia para pruebas',
        });
      case '/api/predicciones':
        return json({
          'modo': 'real',
          'generado_en': '2026-11-22',
          'hasta': '2026-10',
          'advertencia': 'Historial insuficiente',
          'definiciones': {
            'ventas': 'Contratos de venta',
            'demanda': 'Visitas no canceladas',
          },
          for (final key in ['ventas', 'demanda'])
            key: {
              'estado': 'historial_insuficiente',
              'eventos': 0,
              'meses_entrenamiento': 0,
              'historial': [],
              'proyeccion': [],
            },
        });
      case '/modulo_inmuebles/propiedades/catalogo':
      case '/modulo_inmuebles/propiedades':
        return json([
          if (all || tenant == 1) property(1),
          if (all || tenant == 2) property(2),
        ]);
      case '/reportes/guardados':
        return json([]);
      case '/reportes/generar':
        final cols = List<String>.from(data['columnas']);
        return json({
          'columnas': [if (all) 'inmobiliaria', ...cols],
          'data': [
            if (all || tenant == 1) property(1),
            if (all || tenant == 2) property(2),
          ],
          'truncado': false,
        });
      case '/api/saas/sucursales':
        return json([
          {'id_sucursal': tenant, 'nombre': 'Matriz'},
        ]);
      case '/api/ia/estado':
        return json({
          'configurada': true,
          'modelo': 'gemini-test',
          'plan_habilitado': true,
        });
      case '/api/analitica/reporte':
      case '/api/analitica/convencional':
        return json({
          'titulo': 'Cartera',
          'columnas': ['inmobiliaria', 'cantidad'],
          'filas': [
            ['Raíces', 1],
            if (all) ['Horizonte', 1],
          ],
          'interprete': 'reglas_locales',
        });
      case '/api/offline/catalogo':
        return json({
          'id_tenant': tenant,
          'ci_usuario': profile['ci'],
          'descargado_en': '2026-10-31T12:00:00Z',
          'sucursales': [
            {'id_sucursal': tenant, 'nombre': 'Matriz'},
          ],
          'clientes': [
            {'id_cliente': tenant, 'nombre': 'Cliente de prueba'},
          ],
          'propiedades': [property(tenant)],
        });
      case '/api/offline/sincronizar':
        final uuid = data['uuid'] as String;
        final duplicate = !accepted.add(uuid);
        if (loseReceipt) {
          loseReceipt = false;
          throw DioException.connectionError(
            requestOptions: options,
            reason: 'Confirmación perdida',
          );
        }
        return json({
          'uuid': uuid,
          'estado': 'confirmada',
          'duplicada': duplicate,
        });
      default:
        throw StateError('Ruta no cubierta: ${options.path}');
    }
  }

  @override
  void close({bool force = false}) {}
}

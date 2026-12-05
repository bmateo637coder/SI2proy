import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:inmobiliaria_mobile/main.dart';
import 'package:inmobiliaria_mobile/data/network/auth_interceptor.dart';
import 'package:inmobiliaria_mobile/data/services/auth_service.dart';
import 'package:inmobiliaria_mobile/data/services/clientes_service.dart';
import 'package:inmobiliaria_mobile/data/services/contratos_service.dart';
import 'package:inmobiliaria_mobile/data/services/propiedades_service.dart';
import 'package:inmobiliaria_mobile/data/services/secure_storage_service.dart';
import 'package:inmobiliaria_mobile/data/services/offline_service.dart';
import 'package:inmobiliaria_mobile/data/repositories/auth_repository.dart';
import 'package:inmobiliaria_mobile/data/repositories/clientes_repository.dart';
import 'package:inmobiliaria_mobile/data/repositories/contratos_repository.dart';
import 'package:inmobiliaria_mobile/data/repositories/propiedades_repository.dart';
import 'package:inmobiliaria_mobile/presentation/providers/auth_provider.dart';
import 'package:inmobiliaria_mobile/presentation/providers/clientes_provider.dart';
import 'package:inmobiliaria_mobile/presentation/providers/contratos_provider.dart';
import 'package:inmobiliaria_mobile/presentation/providers/propiedades_provider.dart';

import '../test/support/mobile_server.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Android: SaaS global, reportes, selección y SQLite tras reinicio sin conexión',
    (tester) async {
      final server = MobileServer();
      final storage = SecureStorageService();
      await storage.clear();
      final dir = await Directory.systemTemp.createTemp('raices-integration-');
      final database = '${dir.path}/offline.db';
      final vertical = find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      );
      Future<void> waitForNativeWrite(bool Function() completed) async {
        // SQLite y el almacenamiento seguro pueden terminar entre dos fotogramas.
        for (var i = 0; i < 200 && !completed(); i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.pumpAndSettle();
        expect(
          completed(),
          isTrue,
          reason: 'La escritura debe llegar al servidor de prueba.',
        );
      }

      Future<void> searchWorkspace(String value) async {
        final field = find.byKey(const ValueKey('workspace-search'));
        await tester.tap(field);
        await tester.pumpAndSettle();
        // El IME real responde después del foco; esperar evita que su estado
        // anterior sobrescriba el texto inyectado por el ejecutor del test.
        await tester.pump(const Duration(seconds: 1));
        await tester.enterText(field, value);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(field).controller!.text, value);
      }

      late AuthProvider auth;
      late OfflineService offline;
      Future<InmobiliariaApp> app({bool restore = false}) async {
        final dio = Dio()..httpClientAdapter = server;
        auth = AuthProvider(AuthRepository(AuthService(dio)), storage);
        final properties = PropiedadesProvider(
          PropiedadesRepository(PropiedadesService(dio)),
        );
        final clients = ClientesProvider(
          ClientesRepository(ClientesService(dio)),
        );
        final contracts = ContratosProvider(
          ContratosRepository(ContratosService(dio)),
        );
        auth.onScopeChanged = () {
          properties.reset();
          clients.reset();
          contracts.reset();
        };
        dio.interceptors.add(AuthInterceptor(storage, auth.signOut));
        offline = OfflineService(dio, databasePath: database);
        if (restore) await auth.restoreSession();
        return InmobiliariaApp(
          dio: dio,
          auth: auth,
          propiedadesProvider: properties,
          clientesProvider: clients,
          contratosProvider: contracts,
          offlineService: offline,
        );
      }

      await tester.pumpWidget(await app());
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'saas@example.test',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'test-password');
      await tester.tap(find.text('Iniciar sesión'));
      // Espera el resultado visible, incluyendo PBKDF2 y almacenamiento seguro nativos.
      // pumpAndSettle puede terminar entre dos respuestas de plugins aunque el login siga pendiente.
      for (
        var i = 0;
        i < 300 && find.text('2 propiedades').evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
      expect(
        find.text('2 propiedades'),
        findsOneWidget,
        reason: auth.errorMessage ?? 'La cuenta debe llegar al catálogo después de preparar el acceso local.',
      );
      await tester.tap(find.byTooltip('Mapa de propiedades'));
      await tester.pumpAndSettle();
      expect(find.text('2 de 2 inmuebles ubicados'), findsOneWidget);
      expect(find.byTooltip('Ver todas las ubicaciones'), findsOneWidget);
      await tester.tap(find.byTooltip('Casa 1'));
      await tester.pumpAndSettle();
      expect(find.text('Ver ficha del inmueble'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Todo'));
      await tester.pumpAndSettle();
      expect(find.text('Centro de trabajo'), findsOneWidget);
      await searchWorkspace('comparador');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Comparador inteligente'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Casa 1'));
      await tester.tap(find.text('Casa 2'));
      await tester.tap(find.text('Venta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alquiler').last);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Comparar 0 inmuebles'),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Alquiler'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Venta').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Casa 1'));
      await tester.tap(find.text('Casa 2'));
      await tester.scrollUntilVisible(
        find.text('Comparar 2 inmuebles'),
        200,
        scrollable: vertical.first,
      );
      await tester.tap(find.text('Comparar 2 inmuebles'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Recomendación del asistente'),
        150,
        scrollable: vertical.first,
      );
      expect(find.text('Recomendación del asistente'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await searchWorkspace('rentabilidad');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rentabilidad de inversión'));
      await tester.pumpAndSettle();
      expect(find.textContaining('6315'), findsWidgets);
      await tester.tap(find.text('Configurar simulación'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('decision-field-nombre')),
        'Escenario Android',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.widgetWithText(FilledButton, 'Guardar'),
        200,
        scrollable: vertical.last,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Guardar escenario'),
        180,
        scrollable: vertical.first,
      );
      await tester.tap(find.text('Guardar escenario'));
      await waitForNativeWrite(() => server.decisionScenarios.isNotEmpty);
      expect(server.decisionScenarios.single['nombre'], 'Escenario Android');
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await searchWorkspace('entorno');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Entorno del inmueble'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Hospital de prueba'),
        200,
        scrollable: vertical.first,
      );
      expect(find.text('Hospital de prueba'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Guardar mis preferencias'),
        -180,
        scrollable: vertical.first,
      );
      await tester.tap(find.text('Guardar mis preferencias'));
      await waitForNativeWrite(
        () => server.decisionPreferences['all']?['version'] == 1,
      );
      expect(server.decisionPreferences['all']?['version'], 1);
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await searchWorkspace('bolsa');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bolsa entre inmobiliarias'));
      await tester.pumpAndSettle();
      expect(find.text('Todavía no hay solicitudes.'), findsOneWidget);
      await auth.selectTenant(1);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publicar solicitud'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('decision-field-titulo')),
        'Solicitud Android',
      );
      await tester.enterText(
        find.byKey(const ValueKey('decision-field-descripcion')),
        'Buscamos una casa familiar para colaborar entre agencias.',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.widgetWithText(FilledButton, 'Guardar'),
        200,
        scrollable: vertical.last,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await waitForNativeWrite(() => server.decisionRequests.isNotEmpty);
      expect(server.decisionRequests.single['titulo'], 'Solicitud Android');
      expect(server.decisionRequests.single['id_tenant'], 1);
      expect(tester.takeException(), isNull);
      await auth.selectTenant(0);
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await searchWorkspace('multimoneda');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Conversión multimoneda'));
      await tester.pumpAndSettle();
      expect(find.text('696.00 BOB'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await searchWorkspace('prediccion');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Predicción de ventas y demanda'));
      await tester.pumpAndSettle();
      expect(find.text('Historial del alcance seleccionado'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await searchWorkspace('kanban');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Embudo comercial · Kanban'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Casa familiar'),
        150,
        scrollable: vertical.first,
      );
      expect(find.text('Casa familiar'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await searchWorkspace('workflow');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Workflow inteligente con IA'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Confirmar visita'),
        150,
        scrollable: vertical.first,
      );
      expect(find.text('Confirmar visita'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await searchWorkspace('bitacora');
      expect(find.text('Bitácora'), findsOneWidget);
      await tester.tap(find.byTooltip('Limpiar búsqueda'));
      await tester.pumpAndSettle();
      await searchWorkspace('propiedades');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('workspace-search')))
            .controller!
            .text,
        'propiedades',
      );
      expect(
        find.text('Gestionar propiedades'),
        findsOneWidget,
        reason:
            'Rol ${auth.user?.idRol}; textos: ${tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).join(" | ")}',
      );
      await tester.scrollUntilVisible(
        find.text('Gestionar propiedades'),
        100,
        scrollable: vertical.last,
      );
      await tester.tap(find.text('Gestionar propiedades'));
      await tester.pumpAndSettle();
      expect(find.text('Gestión de propiedades'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reportes').last);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Generar reporte'),
        200,
        scrollable: vertical.first,
      );
      await tester.tap(find.text('Generar reporte'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('2 registros'),
        150,
        scrollable: vertical.first,
      );
      expect(find.text('2 registros'), findsOneWidget);
      await tester.tap(find.text('Catálogo').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('IA y analítica'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Generar reporte convencional'),
        150,
        scrollable: vertical.first,
      );
      await tester.tap(find.text('Generar reporte convencional'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('2 registros'),
        150,
        scrollable: vertical.first,
      );
      expect(find.text('2 registros'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await auth.selectTenant(2);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Catálogo').last);
      await tester.pumpAndSettle();
      expect(find.text('1 propiedades'), findsOneWidget);
      await tester.tap(find.text('Offline').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Descargar catálogo'));
      await tester.pumpAndSettle();
      expect(find.text('Casa 2'), findsOneWidget);
      await tester.tap(find.byType(DropdownButtonFormField<int>).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cliente de prueba').last);
      await tester.pumpAndSettle();
      server.offline = true;
      await tester.scrollUntilVisible(
        find.text('Reservar'),
        150,
        scrollable: vertical.first,
      );
      await tester.tap(find.text('Reservar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar en dispositivo'));
      await tester.pumpAndSettle();
      final user = auth.operationUser!;
      final uuid = (await offline.operations(user)).single['uuid'];
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await (await offline.database).close();
      await tester.pumpWidget(await app(restore: true));
      await tester.pumpAndSettle();
      expect(auth.localSession, isTrue);
      expect(auth.selectedTenant, 2);
      await tester.tap(find.text('Offline').last);
      await tester.pumpAndSettle();
      expect(
        (await offline.operations(auth.operationUser!)).single['uuid'],
        uuid,
      );
      expect(find.text('Casa 2'), findsOneWidget);
      server.offline = false;
      server.loseReceipt = true;
      await tester.tap(find.text('Sincronizar'));
      await tester.pumpAndSettle();
      expect(
        (await offline.operations(auth.operationUser!)).single['status'],
        'pendiente',
      );
      await tester.tap(find.text('Sincronizar'));
      await tester.pumpAndSettle();
      expect(
        (await offline.operations(auth.operationUser!)).single['status'],
        'confirmada',
      );
      expect(server.accepted, hasLength(1));
      expect(server.accepted.single, uuid);
      await auth.selectTenant(1);
      await tester.pumpAndSettle();
      expect(find.text('Casa 2'), findsNothing);
      expect(await offline.operations(auth.operationUser!), isEmpty);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await (await offline.database).close();
      await storage.clear();
      await dir.delete(recursive: true);
    },
  );
}

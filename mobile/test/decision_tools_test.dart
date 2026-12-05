import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inmobiliaria_mobile/core/utils/decision_math.dart';
import 'package:inmobiliaria_mobile/presentation/widgets/decision_editor.dart';
import 'package:inmobiliaria_mobile/data/services/api_error.dart';

void main() {
  test('Los mensajes de validación y conflicto conservan su explicación', () {
    expect(
      apiDetail({
        'detail': [
          {'msg': 'nombre: Este campo es obligatorio.'},
        ],
      }),
      'nombre: Este campo es obligatorio.',
    );
    expect(
      apiDetail({
        'detail': {
          'mensaje': 'El escenario cambió en otro equipo.',
          'servidor': {'version': 2},
        },
      }),
      'El escenario cambió en otro equipo.',
    );
  });
  testWidgets(
    'Un conflicto actualiza los datos y evita repetir una edición obsoleta',
    (tester) async {
      bool refreshed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => decisionEditor(
                  context,
                  title: 'Editar',
                  fields: const [DecisionField('nombre', 'Nombre')],
                  initial: const {'nombre': 'Escenario'},
                  save: (_) async {
                    throw SyncConflict('El escenario cambió en otro equipo.');
                  },
                  onConflict: () async {
                    refreshed = true;
                  },
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(refreshed, isTrue);
      expect(find.text('El escenario cambió en otro equipo.'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      expect(find.text('Volver a los datos actualizados'), findsOneWidget);
    },
  );
  test(
    'Rentabilidad contempla gastos, vacancia y ausencia de recuperación',
    () {
      final r = investmentResult(investmentDefaults())!;
      expect(r['neto_anual'], 6315);
      expect(r['inversion'], 105000);
      expect(r['recuperacion_anos'], 16.63);
      expect(
        investmentResult({
          ...investmentDefaults(),
          'vacancia_meses': 12,
        })!['recuperacion_anos'],
        isNull,
      );
      for (final b in [
        {'precio': 0},
        {'precio': null},
        {'vacancia_meses': 13},
        {'administracion_pct': 101},
        {'precio': double.nan},
      ]) {
        expect(investmentResult({...investmentDefaults(), ...b}), isNull);
      }
    },
  );
  test('Comparador explica y responde a las prioridades', () {
    final rows = [
      {
        'id': 1,
        'titulo': 'Casa A',
        'operacion': 'Venta',
        'precio': 100000,
        'superficie': 100,
        'zona': 'Centro',
        'direccion': 'Centro',
        'habitaciones': 2,
        'garaje': true,
        'amueblado': false,
      },
      {
        'id': 2,
        'titulo': 'Casa B',
        'operacion': 'Venta',
        'precio': 200000,
        'superficie': 200,
        'zona': 'Norte',
        'direccion': 'Norte',
        'habitaciones': 3,
        'garaje': false,
        'amueblado': true,
      },
    ];
    final p = {
      ...prioritiesDefaults(),
      'precio': 10,
      'superficie': 0,
      'ubicacion': 0,
      'caracteristicas': 0,
    };
    expect(compareProperties(rows, p)['resultados'][0]['id'], 1);
    expect(
      compareProperties(rows, {
        ...p,
        'precio': 0,
        'superficie': 10,
      })['resultados'][0]['id'],
      2,
    );
    expect(() => compareProperties([rows.first], p), throwsStateError);
  });
  test('Entorno pondera categorías y radio sin inventar servicios', () {
    final r = nearbyServices(
      {
        'servicios': [
          {'categoria': 'hospitales', 'distancia_m': 100},
          {'categoria': 'transporte', 'distancia_m': 3000},
        ],
      },
      {
        'hospitales': 10,
        'universidades': 0,
        'transporte': 0,
        'supermercados': 0,
        'radio_m': 1000,
      },
    );
    expect(r['puntaje'], 90);
    expect(r['servicios'], hasLength(1));
  });
  testWidgets('Formulario muestra campos vacíos y valores fuera de rango', (
    tester,
  ) async {
    bool saved = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => decisionEditor(
                context,
                title: 'Prueba',
                fields: const [
                  DecisionField('nombre', 'Nombre', minLength: 3),
                  DecisionField(
                    'vacancia_meses',
                    'Vacancia',
                    numeric: true,
                    max: 12,
                  ),
                ],
                initial: {},
                save: (_) async {
                  saved = true;
                },
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(
      find.text('Este campo es obligatorio; no puede quedar vacío.'),
      findsNWidgets(2),
    );
    expect(saved, isFalse);
    await tester.enterText(find.byType(TextFormField).first, '   ');
    await tester.enterText(find.byType(TextFormField).last, '13');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('entre 0.0 y 12.0'), findsOneWidget);
    expect(saved, isFalse);
  });
}

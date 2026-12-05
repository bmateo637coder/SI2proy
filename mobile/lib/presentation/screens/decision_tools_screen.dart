import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';

import '../../core/utils/decision_math.dart';
import '../../data/services/api_error.dart';
import '../../data/services/sprint4_service.dart';
import '../providers/auth_provider.dart';
import '../widgets/company_scope.dart';
import '../widgets/decision_editor.dart';

class DecisionToolsScreen extends StatefulWidget {
  const DecisionToolsScreen({required this.tool, super.key});
  final String tool;
  @override
  State<DecisionToolsScreen> createState() => _DecisionState();
}

class _DecisionState extends State<DecisionToolsScreen> {
  Map<String, dynamic>? data, comparison;
  Map<String, dynamic> investment = investmentDefaults(),
      priorities = prioritiesDefaults(),
      pref = {
        'hospitales': 3,
        'universidades': 3,
        'transporte': 3,
        'supermercados': 3,
        'radio_m': 2000,
        'version': 0,
      };
  List<Map<String, dynamic>> scenarios = [], requests = [], offers = [];
  final selected = <int>{};
  String operation = 'Venta';
  final comparisonResultKey = GlobalKey();
  final pageScroll = ScrollController();
  void revealError() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && pageScroll.hasClients)
        pageScroll.animateTo(
          0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
    });
  }

  List<Map<String, dynamic>> get comparable => properties
      .where(
        (p) =>
            p['operacion'] == operation &&
            p['estado'] == 'Disponible' &&
            decisionNormalize(
              '${p['titulo']} ${p['inmobiliaria']} ${p['zona']}',
            ).contains(decisionNormalize(query.text)),
      )
      .toList();
  bool get hasLocation {
    final p = properties.where((p) => p['id'] == envId).firstOrNull;
    final lat = number(p?['latitud']), lon = number(p?['longitud']);
    return lat != null &&
        lon != null &&
        lat.isFinite &&
        lon.isFinite &&
        lat.abs() <= 85 &&
        lon.abs() <= 180;
  }

  String scenarioName(String value) => value.characters.take(120).toString();
  void compare() {
    try {
      final r = compareProperties(
        properties.where((p) => selected.contains(p['id'])).toList(),
        priorities,
      );
      setState(() {
        comparison = r;
        error = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = comparisonResultKey.currentContext;
        if (mounted && c != null)
          Scrollable.ensureVisible(
            c,
            duration: const Duration(milliseconds: 250),
          );
      });
    } catch (e) {
      setState(() => error = apiError(e));
      revealError();
    }
  }

  final zone = TextEditingController(), query = TextEditingController();
  int? envId;
  bool busy = false;
  String? error, notice;
  static const titles = {
    'comparar': 'Comparador inteligente',
    'rentabilidad': 'Rentabilidad de inversión',
    'bolsa': 'Bolsa entre inmobiliarias',
    'entorno': 'Entorno del inmueble',
  };
  static const categories = [
    'hospitales',
    'universidades',
    'transporte',
    'supermercados',
  ];
  Sprint4Service get service => context.read<Sprint4Service>();
  AuthProvider get auth => context.read<AuthProvider>();
  bool get writable =>
      !auth.allTenants && (auth.selectedTenant ?? auth.user?.idTenant ?? 0) > 0;
  int get tenant => auth.selectedTenant ?? auth.user?.idTenant ?? 0;
  List<Map<String, dynamic>> get properties => maps(data?['propiedades'] ?? []);
  List<Map<String, dynamic>> maps(dynamic list) => [
    for (final r in list as List) Map<String, dynamic>.from(r),
  ];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) load();
    });
  }

  @override
  void dispose() {
    pageScroll.dispose();
    zone.dispose();
    query.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final d = Map<String, dynamic>.from(
        await service.get('/api/decisiones/datos'),
      );
      if (!mounted) return;
      data = d;
      pref = Map<String, dynamic>.from(d['preferencias']);
      envId ??=
          properties
                  .where(
                    (p) =>
                        (d['entornos'] as Map?)?.containsKey('${p['id']}') ==
                        true,
                  )
                  .firstOrNull?['id']
              as int? ??
          properties.firstOrNull?['id'] as int?;
      if (widget.tool == 'rentabilidad')
        scenarios = maps(await service.get('/api/decisiones/escenarios'));
      if (widget.tool == 'bolsa') {
        requests = maps(await service.get('/api/bolsa/solicitudes'));
        offers = maps(await service.get('/api/bolsa/propuestas'));
      }
    } catch (e) {
      if (mounted) error = apiError(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> change(Future<Map<String, dynamic>> Function() fn) async {
    setState(() {
      busy = true;
      error = null;
      notice = null;
    });
    try {
      final r = await fn();
      if (!mounted) return;
      notice = r['pendiente'] == true
          ? 'Guardado en este equipo. Pendiente de sincronización y revisión de conflictos.'
          : 'Cambio guardado.';
      await load();
    } catch (e) {
      if (e is SyncConflict && mounted) await load();
      if (mounted) setState(() => error = apiError(e));
      revealError();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget card(String title, List<Widget> children) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    ),
  );
  Widget text(String s) =>
      Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s));
  Widget button(String title, VoidCallback fn, {bool enabled = true}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: OutlinedButton(
          onPressed: busy || !enabled ? null : fn,
          child: Text(title),
        ),
      );
  Widget weight(String key, Map target, {String? label}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('${label ?? key}: ${target[key]} / 10'),
      Slider(
        value: (number(target[key]) ?? 0).clamp(0, 10),
        min: 0,
        max: 10,
        divisions: 10,
        label: '${target[key]}',
        onChanged: (v) => setState(() {
          target[key] = v.toInt();
          if (target == priorities) comparison = null;
        }),
      ),
    ],
  );
  Widget propertyPicker(
    String label,
    int? value,
    ValueChanged<int?> onChange,
  ) => DropdownButtonFormField<int>(
    key: ValueKey('$label-$value'),
    initialValue: properties.any((p) => p['id'] == value) ? value : null,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      if (label.contains('opcional'))
        const DropdownMenuItem<int>(value: null, child: Text('Sin asociar')),
      ...properties
          .map(
            (p) => DropdownMenuItem<int>(
              value: p['id'] as int,
              child: Text(
                '${p['titulo']} · ${p['inmobiliaria']}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
    ],
    onChanged: onChange,
  );
  List<Widget> compareWidgets() => [
    text(
      'Selecciona de 2 a 4 inmuebles de la misma operación. El asistente multicriterio explica el ajuste a tus prioridades y funciona sin conexión.',
    ),
    DropdownButtonFormField<String>(
      initialValue: operation,
      decoration: const InputDecoration(labelText: 'Operación para comparar'),
      items: [
        for (final op in ['Venta', 'Alquiler', 'Anticretico'])
          DropdownMenuItem(value: op, child: Text(op)),
      ],
      onChanged: (v) => setState(() {
        operation = v ?? 'Venta';
        selected.clear();
        comparison = null;
        error = null;
      }),
    ),
    text('Solo inmuebles disponibles. Seleccionados: ${selected.length} de 4.'),
    TextField(
      controller: query,
      decoration: const InputDecoration(
        labelText: 'Buscar inmuebles',
        prefixIcon: Icon(Icons.search),
      ),
      onChanged: (_) => setState(() {}),
    ),
    if (comparable.isEmpty)
      text(
        'No hay inmuebles disponibles con estos filtros. Cambia la operación o la búsqueda.',
      ),
    SizedBox(
      height: comparable.length <= 2 ? comparable.length * 110.0 : 320,
      child: ListView(
        primary: false,
        children: [
          for (final p in comparable)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${p['titulo']}'),
              subtitle: Text(
                '${p['inmobiliaria']} · ${p['operacion']} · ${p['precio']} USD\n${p['superficie'] ?? 'Sin superficie'} m² · ${p['zona']}',
              ),
              value: selected.contains(p['id']),
              onChanged: !selected.contains(p['id']) && selected.length >= 4
                  ? null
                  : (_) => setState(() {
                      error = null;
                      if (selected.contains(p['id'])) {
                        selected.remove(p['id']);
                      } else if (selected.length < 4) {
                        selected.add(p['id'] as int);
                      } else {
                        error = 'Puedes comparar hasta cuatro inmuebles.';
                      }
                      comparison = null;
                    }),
            ),
        ],
      ),
    ),
    card('Tus prioridades', [
      for (final k in ['precio', 'superficie', 'ubicacion', 'caracteristicas'])
        weight(k, priorities),
      TextField(
        controller: zone,
        decoration: const InputDecoration(labelText: 'Zona preferida'),
        maxLength: 150,
        onChanged: (v) => setState(() {
          priorities['zona'] = v;
          comparison = null;
        }),
      ),
      DropdownButtonFormField<int>(
        initialValue: priorities['habitaciones'] as int,
        decoration: const InputDecoration(labelText: 'Habitaciones mínimas'),
        items: List.generate(
          11,
          (i) => DropdownMenuItem(value: i, child: Text('$i')),
        ),
        onChanged: (v) => setState(() {
          priorities['habitaciones'] = v ?? 0;
          comparison = null;
        }),
      ),
      for (final k in ['garaje', 'amueblado'])
        CheckboxListTile(
          title: Text(k),
          value: priorities[k] == true,
          onChanged: (v) => setState(() {
            priorities[k] = v ?? false;
            comparison = null;
          }),
        ),
    ]),
    if (comparison != null) ...[
      KeyedSubtree(
        key: comparisonResultKey,
        child: card('Recomendación del asistente', [
          text('${comparison!['explicacion']}'),
          text(
            'Precio relativo menor, superficie relativa mayor, coincidencia de zona y características solicitadas. Los datos ausentes no reciben puntos.',
          ),
        ]),
      ),
      for (final p in comparison!['resultados'] as List)
        card('${p['titulo']} · ${p['puntaje']}/100', [
          LinearProgressIndicator(
            value: (number(p['puntaje'])! / 100).clamp(0, 1),
          ),
          const SizedBox(height: 12),
          text('${p['inmobiliaria']} · ${p['direccion']}'),
          for (final e in p['explicacion'] as List) text('$e'),
          ExpansionTile(
            title: const Text('Características registradas'),
            children: [
              for (final c in p['caracteristicas'] as List)
                ListTile(
                  title: Text('${c['nombre']}'),
                  subtitle: Text('${c['valor']}'),
                ),
            ],
          ),
        ]),
    ],
  ];
  static const investmentFields = [
    DecisionField(
      'nombre',
      'Nombre del escenario',
      minLength: 3,
      maxLength: 120,
    ),
    DecisionField('precio', 'Precio de compra (USD)', numeric: true, min: .01),
    DecisionField('compra_gastos', 'Gastos de compra (USD)', numeric: true),
    DecisionField('reforma', 'Reforma inicial (USD)', numeric: true),
    DecisionField(
      'alquiler_mensual',
      'Alquiler mensual (USD)',
      numeric: true,
      max: 9999999,
    ),
    DecisionField(
      'gastos_anuales',
      'Gastos anuales: impuestos y seguros (USD)',
      numeric: true,
      max: 99999999,
    ),
    DecisionField(
      'mantenimiento_anual',
      'Mantenimiento anual (USD)',
      numeric: true,
      max: 99999999,
    ),
    DecisionField(
      'vacancia_meses',
      'Meses al año sin inquilino',
      numeric: true,
      max: 12,
    ),
    DecisionField(
      'administracion_pct',
      'Administración (% de ingreso cobrado)',
      numeric: true,
      max: 100,
    ),
  ];
  Future<void> configure([Map<String, dynamic>? saved]) => decisionEditor(
    context,
    title: saved == null ? 'Configurar simulación' : 'Editar escenario',
    fields: investmentFields,
    initial: saved ?? investment,
    onConflict: load,
    save: (values) async {
      final b = {
        ...values,
        'id_propiedad': (saved ?? investment)['id_propiedad'],
      };
      if (investmentResult(b) == null) throw StateError('Revisa los importes.');
      if (saved != null) {
        await service.mutate(
          'PUT',
          '/api/decisiones/escenarios/${saved['id']}',
          {...b, 'version': saved['version']},
          saved['version'] as int,
        );
        await load();
      }
      if (mounted) setState(() => investment = b);
    },
  );
  List<Widget> resultWidgets(Map b) {
    final r = investmentResult(b);
    if (r == null) return [text('Completa importes válidos.')];
    return [
      text('Inversión inicial: ${r['inversion']} USD'),
      text('Ingresos anuales cobrados: ${r['ingresos_anuales']} USD'),
      text('Gastos anuales: ${r['gastos_anuales']} USD'),
      text(
        'Flujo neto anual: ${r['neto_anual']} USD · mensual: ${r['neto_mensual']} USD',
      ),
      text(
        'Rentabilidad bruta: ${r['rentabilidad_bruta_pct']} % · neta: ${r['rentabilidad_neta_pct']} %',
      ),
      text(
        'Recuperación simple: ${r['recuperacion_anos'] == null ? 'No se recupera con este flujo' : '${r['recuperacion_anos']} años'}',
      ),
      text(
        'Ocupación de equilibrio: ${r['equilibrio_ocupacion_meses'] ?? 'No calculable'} meses/año',
      ),
    ];
  }

  List<Widget> investmentWidgets() => [
    text(
      'Modifica los valores y compara escenarios. Todos los importes en USD. Incluye impuestos, seguros y otros costos en gastos anuales.',
    ),
    propertyPicker(
      'Inmueble de referencia (opcional)',
      investment['id_propiedad'] as int?,
      (id) {
        if (id == null) {
          setState(() => investment['id_propiedad'] = null);
          return;
        }
        final p = properties.firstWhere((p) => p['id'] == id);
        setState(() {
          investment['id_propiedad'] = id;
          if (p['operacion'] == 'Venta') {
            investment['precio'] = p['precio'];
            investment['nombre'] = scenarioName('Inversión: ${p['titulo']}');
          } else {
            notice =
                'Ingresa el precio de compra; el precio publicado es de ${p['operacion']}.';
          }
        });
      },
    ),
    button('Configurar simulación', () => configure()),
    card('${investment['nombre']}', [
      ...resultWidgets(investment),
      text(
        'Sin financiación, revalorización ni venta futura. Recuperación con flujo constante. Si el equilibrio supera 12 meses, los gastos exceden el máximo ingreso anual.',
      ),
    ]),
    button(
      'Guardar escenario',
      () => change(
        () => service.mutate('POST', '/api/decisiones/escenarios', {
          for (final k in investmentDefaults().keys) k: investment[k],
        }),
      ),
    ),
    Text(
      'Comparar escenarios guardados',
      style: Theme.of(context).textTheme.titleLarge,
    ),
    if (scenarios.isEmpty) text('Aún no tienes escenarios en esta selección.'),
    if (scenarios.isNotEmpty)
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Escenario')),
            DataColumn(label: Text('Inversión USD')),
            DataColumn(label: Text('Vacancia')),
            DataColumn(label: Text('Neto anual USD')),
            DataColumn(label: Text('Rentabilidad neta')),
            DataColumn(label: Text('Recuperación')),
          ],
          rows: [
            for (final s in scenarios)
              DataRow(
                cells: [
                  DataCell(
                    Text(
                      '${s['nombre']}${s['pendiente'] == true ? ' · Pendiente' : ''}',
                    ),
                  ),
                  DataCell(Text('${investmentResult(s)?['inversion']}')),
                  DataCell(Text('${s['vacancia_meses']} meses')),
                  DataCell(Text('${investmentResult(s)?['neto_anual']}')),
                  DataCell(
                    Text('${investmentResult(s)?['rentabilidad_neta_pct']} %'),
                  ),
                  DataCell(
                    Text(
                      '${investmentResult(s)?['recuperacion_anos'] ?? 'Sin recuperación'}',
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    for (final s in scenarios)
      card('${s['nombre']}', [
        button('Editar escenario', () => configure(s)),
        button(
          'Crear variante',
          () => setState(
            () => investment = {
              for (final k in investmentDefaults().keys) k: s[k],
              'nombre':
                  '${scenarioName('${s['nombre']}'.characters.take(109).toString())} · variante',
            },
          ),
        ),
        button('Eliminar escenario', () async {
          if (await confirm('¿Eliminar este escenario?') && mounted)
            await change(
              () => service.mutate(
                'DELETE',
                '/api/decisiones/escenarios/${s['id']}',
                {'version': s['version']},
                s['version'] as int,
              ),
            );
        }),
      ]),
  ];
  Map? get environment => (data?['entornos'] as Map?)?['$envId'] as Map?;
  Future<void> refreshEnvironment() async {
    if (envId == null) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await service.refreshEnvironment(envId!);
      await load();
    } catch (e) {
      if (mounted) setState(() => error = apiError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> openLink(String raw) async {
    try {
      await const MethodChannel('raices/links')
          .invokeMethod('open', {'url': raw});
    } catch (e) {
      if (mounted) setState(() => error = apiError(e));
    }
  }

  List<Widget> environmentWidgets() {
    final near = nearbyServices(environment, pref);
    return [
      propertyPicker('Inmueble', envId, (v) => setState(() => envId = v)),
      button(
        'Consultar servicios en OpenStreetMap',
        refreshEnvironment,
        enabled: hasLocation,
      ),
      if (!hasLocation)
        text(
          'Este inmueble no tiene una ubicación registrada. Elige uno con coordenadas o completa su ubicación en la ficha para consultar servicios cercanos.',
        ),
      card('Tus prioridades · 0 a 10', [
        for (final k in categories) weight(k, pref),
        Text('Radio: ${pref['radio_m']} metros'),
        Slider(
          value: (number(pref['radio_m']) ?? 2000).clamp(200, 5000),
          min: 200,
          max: 5000,
          divisions: 24,
          onChanged: (v) => setState(() => pref['radio_m'] = v.round()),
        ),
        button(
          'Guardar mis preferencias',
          () => change(
            () => service.mutate('PUT', '/api/decisiones/preferencias', {
              for (final k in [...categories, 'radio_m', 'version']) k: pref[k],
            }),
          ),
        ),
      ]),
      if (environment == null)
        text(
          'Sin servicios descargados para este inmueble. Conéctate y consulta OpenStreetMap. Si no tiene coordenadas, registra su ubicación en la ficha.',
        ),
      if (environment != null) ...[
        card(
          'Ajuste del entorno: ${near['puntaje'] ?? 'Asigna prioridades'} / 100',
          [
            text(
              'Cercanía ponderada del servicio más próximo por categoría. La cobertura del mapa puede ser incompleta.',
            ),
            text(
              'Consulta: ${environment!['actualizado_en']} · ${environment!['fuente']}',
            ),
            text('${environment!['aviso']}'),
            TextButton(
              onPressed: () => openLink('${environment!['fuente_url']}'),
              child: const Text('© OpenStreetMap contributors'),
            ),
          ],
        ),
        if ((near['servicios'] as List).isEmpty)
          text(
            'Sin servicios registrados dentro del radio seleccionado. Prueba ampliar el radio.',
          ),
        for (final s in near['servicios'] as List)
          card('${s['nombre']}', [
            text('${s['categoria']} · ${s['distancia_m']} m en línea recta'),
            button('Ver servicio en el mapa', () => openLink('${s['url']}')),
          ]),
      ],
    ];
  }

  Future<bool> confirm(String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Confirmar acción'),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> publish() => decisionEditor(
    context,
    title: 'Publicar solicitud',
    fields: const [
      DecisionField('titulo', 'Título', minLength: 5),
      DecisionField(
        'descripcion',
        'Descripción sin datos personales',
        minLength: 10,
        maxLength: 1500,
      ),
      DecisionField(
        'operacion',
        'Operación',
        options: {
          'Venta': 'Venta',
          'Alquiler': 'Alquiler',
          'Anticretico': 'Anticrético',
        },
      ),
      DecisionField(
        'presupuesto',
        'Presupuesto máximo USD',
        numeric: true,
        min: .01,
      ),
      DecisionField('zona', 'Zona requerida (opcional)', optional: true),
      DecisionField(
        'habitaciones',
        'Habitaciones mínimas',
        numeric: true,
        max: 30,
      ),
    ],
    initial: {'operacion': 'Venta', 'presupuesto': 100000, 'habitaciones': 0},
    save: (b) async {
      final r = await service.mutate('POST', '/api/bolsa/solicitudes', b);
      notice = r['pendiente'] == true
          ? 'Solicitud guardada. Pendiente de sincronizar.'
          : 'Solicitud publicada.';
      await load();
    },
  );
  bool matches(Map p, Map r) =>
      p['id_tenant'] == tenant &&
      p['estado'] == 'Disponible' &&
      p['operacion'] == r['operacion'] &&
      number(p['precio'])! <= number(r['presupuesto'])! &&
      ((number(r['habitaciones']) ?? 0) == 0 ||
          p['habitaciones'] != null &&
              number(p['habitaciones'])! >= number(r['habitaciones'])!) &&
      ('${r['zona'] ?? ''}'.isEmpty ||
          decisionNormalize('${p['zona']} ${p['direccion']}')
              .contains(decisionNormalize('${r['zona']}')));
  Future<void> propose(Map r) async {
    final candidates = properties
        .where(
          (p) =>
              matches(p, r) &&
              !offers.any(
                (o) =>
                    o['id_solicitud'] == r['id'] &&
                    o['id_propiedad'] == p['id'] &&
                    ['Propuesta', 'Aceptada', 'Acordada'].contains(o['estado']),
              ),
        )
        .toList();
    if (candidates.isEmpty) {
      setState(
        () => error = 'No quedan inmuebles para ofrecer: deben cumplir los criterios de búsqueda y no tener ya una propuesta activa para esta solicitud.',
      );
      revealError();
      return;
    }
    await decisionEditor(
      context,
      title: 'Proponer colaboración',
      fields: [
        DecisionField(
          'id_propiedad',
          'Inmueble que cumple la solicitud',
          options: {
            for (final p in candidates)
              '${p['id']}': '${p['titulo']} · ${p['precio']} USD',
          },
        ),
        const DecisionField(
          'mensaje',
          'Mensaje',
          minLength: 5,
          maxLength: 1500,
        ),
        const DecisionField(
          'comision_total_pct',
          'Comisión total sobre el precio (%)',
          numeric: true,
          min: .01,
          max: 100,
        ),
        const DecisionField(
          'reparto_solicitante_pct',
          'Parte de la comisión para solicitante (%)',
          numeric: true,
          max: 100,
        ),
      ],
      initial: {'comision_total_pct': 3, 'reparto_solicitante_pct': 50},
      save: (b) async {
        final response = await service.mutate('POST', '/api/bolsa/propuestas', {
          ...b,
          'id_solicitud': r['id'],
          'id_propiedad': int.parse(b['id_propiedad'] as String),
        });
        notice = response['pendiente'] == true
            ? 'Propuesta guardada. Pendiente de sincronizar.'
            : 'Propuesta enviada.';
        await load();
      },
    );
  }

  Future<void> offerAction(Map o, String action) async {
    if (!await confirm(
      '¿Confirmar $action? El acuerdo requiere aceptación de ambas inmobiliarias y se valida al sincronizar.',
    ))
      return;
    if (mounted)
      await change(
        () => service.mutate('PUT', '/api/bolsa/propuestas/${o['id']}', {
          'accion': action,
          'version': o['version'],
        }, o['version'] as int),
      );
  }

  List<Widget> marketplaceWidgets() => [
    text(
      'Solicitudes compartidas entre inmobiliarias. No publiques datos personales. La comisión total se calcula sobre el precio acordado; el reparto divide esa comisión y suma 100 %.',
    ),
    if (!writable)
      text(
        'Selecciona una inmobiliaria para publicar u ofrecer. En «Todas» puedes consultar la bolsa completa.',
      ),
    if (writable) button('Publicar solicitud', publish),
    Text(
      'Solicitudes publicadas',
      style: Theme.of(context).textTheme.titleLarge,
    ),
    if (requests.isEmpty) text('Todavía no hay solicitudes.'),
    for (final r in requests)
      card('${r['titulo']}', [
        text(
          '${r['inmobiliaria']} · ${r['estado']}${r['pendiente'] == true ? ' · Pendiente de sincronizar' : ''}',
        ),
        text('${r['descripcion']}'),
        text(
          '${r['operacion']} · hasta ${r['presupuesto']} USD · ${r['zona'] == '' ? 'Cualquier zona' : r['zona']} · ${r['habitaciones']} hab. mínimas',
        ),
        if (writable && r['id_tenant'] != tenant && r['estado'] == 'Abierta')
          button('Ofrecer un inmueble', () => propose(r)),
        if (writable && r['id_tenant'] == tenant && r['estado'] == 'Abierta')
          button('Cerrar solicitud', () async {
            if (await confirm(
                  '¿Cerrar la solicitud y rechazar sus propuestas pendientes?',
                ) &&
                mounted)
              await change(
                () => service.mutate(
                  'PUT',
                  '/api/bolsa/solicitudes/${r['id']}',
                  {'accion': 'cerrar', 'version': r['version']},
                  r['version'] as int,
                ),
              );
          }),
      ]),
    Text(
      'Propuestas y acuerdos',
      style: Theme.of(context).textTheme.titleLarge,
    ),
    if (offers.isEmpty) text('Sin propuestas para esta inmobiliaria.'),
    for (final o in offers)
      card('${o['inmueble']?['titulo'] ?? 'Inmueble propuesto'}', [
        text(
          '${o['inmobiliaria']} · solicitud #${o['id_solicitud']} · ${o['estado']}${o['pendiente'] == true ? ' · Pendiente de sincronizar' : ''}',
        ),
        text('${o['mensaje']}'),
        text(
          'Precio ofrecido: ${o['inmueble']?['precio'] ?? 'Pendiente'} USD · comisión ${o['comision_total_pct']} %',
        ),
        text(
          'Solicitante: ${o['reparto_solicitante_pct']} % / oferente: ${o['reparto_oferente_pct'] ?? 100 - number(o['reparto_solicitante_pct'])!} % de la comisión.',
        ),
        if (o['estado'] == 'Aceptada')
          text('Aceptada por solicitante. Falta confirmar la oferente.'),
        if (o['estado'] == 'Acordada')
          text(
            'Colaboración confirmada por ambas empresas. No registra una venta ni liquida pagos.',
          ),
        if (writable && o['pendiente'] != true) ...[
          if (o['solicitante_tenant'] == tenant && o['estado'] == 'Propuesta')
            button('Aceptar condiciones', () => offerAction(o, 'aceptar')),
          if (o['solicitante_tenant'] == tenant &&
              ['Propuesta', 'Aceptada'].contains(o['estado']))
            button('Rechazar', () => offerAction(o, 'rechazar')),
          if (o['id_tenant'] == tenant && o['estado'] == 'Aceptada')
            button('Confirmar acuerdo', () => offerAction(o, 'confirmar')),
          if (o['id_tenant'] == tenant &&
              ['Propuesta', 'Aceptada'].contains(o['estado']))
            button('Retirar propuesta', () => offerAction(o, 'retirar')),
        ],
        ExpansionTile(
          title: const Text('Historial del acuerdo'),
          children: [
            for (final h in o['historial'] as List? ?? [])
              ListTile(
                title: Text('${h['accion']}'),
                subtitle: Text('${h['fecha']}'),
              ),
          ],
        ),
      ]),
  ];
  @override
  Widget build(BuildContext context) {
    final offline = context.watch<Sprint4Service>().offline;
    return Scaffold(
      bottomNavigationBar: widget.tool == 'comparar'
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton(
                  onPressed: busy || data == null || selected.length < 2
                      ? null
                      : compare,
                  child: Text('Comparar ${selected.length} inmuebles'),
                ),
              ),
            )
          : null,
      appBar: AppBar(
        title: Text(titles[widget.tool] ?? ''),
        actions: [
          IconButton(
            onPressed: busy ? null : load,
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          controller: pageScroll,
          padding: const EdgeInsets.all(16),
          children: [
            const CompanyScope(),
            if (offline)
              text(
                'Sin conexión: última descarga y cambios pendientes. Las consultas y cálculos siguen disponibles.',
              ),
            if (busy) const LinearProgressIndicator(),
            if (error != null)
              Semantics(
                liveRegion: true,
                child: Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (notice != null) text(notice!),
            if (data != null)
              ...switch (widget.tool) {
                'comparar' => compareWidgets(),
                'rentabilidad' => investmentWidgets(),
                'entorno' => environmentWidgets(),
                'bolsa' => marketplaceWidgets(),
                _ => [],
              },
          ],
        ),
      ),
    );
  }
}

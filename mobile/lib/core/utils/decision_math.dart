import 'dart:math' as math;

Map<String, dynamic> investmentDefaults() => {
  'nombre': 'Escenario base',
  'id_propiedad': null,
  'precio': 100000,
  'compra_gastos': 3000,
  'reforma': 2000,
  'alquiler_mensual': 700,
  'gastos_anuales': 600,
  'mantenimiento_anual': 400,
  'vacancia_meses': 1,
  'administracion_pct': 5,
};
Map<String, dynamic> prioritiesDefaults() => {
  'precio': 5,
  'superficie': 3,
  'ubicacion': 3,
  'caracteristicas': 3,
  'zona': '',
  'habitaciones': 0,
  'garaje': false,
  'amueblado': false,
};
double? number(dynamic n) => n is num ? n.toDouble() : double.tryParse('$n');
double rounded(double n) => (n * 100).round() / 100;
String decisionNormalize(String s) {
  var r = s.toLowerCase().trim();
  for (final e in {
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
    'ñ': 'n',
  }.entries) {
    r = r.replaceAll(e.key, e.value);
  }
  return r;
}

Map<String, dynamic>? investmentResult(Map b) {
  final n = <String, double>{};
  for (final k in [
    'precio',
    'compra_gastos',
    'reforma',
    'alquiler_mensual',
    'gastos_anuales',
    'mantenimiento_anual',
    'vacancia_meses',
    'administracion_pct',
  ]) {
    final v = number(b[k]);
    if (v == null || !v.isFinite || v < 0) return null;
    n[k] = v;
  }
  if (n['precio']! <= 0 ||
      n['vacancia_meses']! > 12 ||
      n['administracion_pct']! > 100)
    return null;
  final initial = n['precio']! + n['compra_gastos']! + n['reforma']!,
      income = n['alquiler_mensual']! * (12 - n['vacancia_meses']!),
      expenses =
          n['gastos_anuales']! +
          n['mantenimiento_anual']! +
          income * n['administracion_pct']! / 100,
      net = income - expenses;
  return {
    'inversion': rounded(initial),
    'ingresos_anuales': rounded(income),
    'gastos_anuales': rounded(expenses),
    'neto_anual': rounded(net),
    'neto_mensual': rounded(net / 12),
    'rentabilidad_bruta_pct': rounded(100 * income / initial),
    'rentabilidad_neta_pct': rounded(100 * net / initial),
    'recuperacion_anos': net > 0 ? rounded(initial / net) : null,
    'equilibrio_ocupacion_meses':
        n['alquiler_mensual']! > 0 && n['administracion_pct']! < 100
        ? rounded(
            (n['gastos_anuales']! + n['mantenimiento_anual']!) /
                (n['alquiler_mensual']! * (1 - n['administracion_pct']! / 100)),
          )
        : null,
  };
}

Map<String, dynamic> compareProperties(List<Map<String, dynamic>> rows, Map w) {
  if (rows.length < 2 || rows.length > 4)
    throw StateError('Selecciona entre dos y cuatro inmuebles.');
  if (rows.map((p) => p['operacion']).toSet().length != 1)
    throw StateError('Selecciona inmuebles de la misma operación.');
  final total = [
    'precio',
    'superficie',
    'ubicacion',
    'caracteristicas',
  ].fold<double>(0, (a, k) => a + (number(w[k]) ?? 0));
  if (total <= 0)
    throw StateError('Asigna importancia a por lo menos un criterio.');
  final prices = rows.map((p) => number(p['precio'])!).toList(),
      maximum = prices.reduce(math.max),
      minimum = prices.reduce(math.min),
      area = rows.map((p) => number(p['superficie']) ?? 0).reduce(math.max);
  final result = rows.map((p) {
    final checks = <bool>[];
    if ((number(w['habitaciones']) ?? 0) > 0)
      checks.add(
        p['habitaciones'] != null &&
            number(p['habitaciones'])! >= number(w['habitaciones'])!,
      );
    if (w['garaje'] == true) checks.add(p['garaje'] == true);
    if (w['amueblado'] == true) checks.add(p['amueblado'] == true);
    final zone = '${w['zona']}'.trim(),
        location =
            zone.isNotEmpty &&
            decisionNormalize('${p['zona']} ${p['direccion']}')
                .contains(decisionNormalize(zone)),
        surface = number(p['superficie']) ?? 0;
    final score =
        100 *
        ((maximum == minimum
                    ? 1
                    : (maximum - number(p['precio'])!) / (maximum - minimum)) *
                number(w['precio'])! +
            (area > 0 && surface > 0 ? surface / area : 0) *
                number(w['superficie'])! +
            (location ? 1 : 0) * number(w['ubicacion'])! +
            (checks.isNotEmpty
                    ? checks.where((x) => x).length / checks.length
                    : 0) *
                number(w['caracteristicas'])!) /
        total;
    return {
      ...p,
      'puntaje': rounded(score),
      'explicacion': [
        'Precio publicado: ${p['precio']} USD (${p['operacion']}).',
        surface > 0
            ? 'Superficie: $surface m².'
            : 'Superficie no registrada: no recibe puntos.',
        zone.isEmpty
            ? 'Sin zona priorizada: no recibe puntos.'
            : location
            ? 'Coincide con la zona priorizada.'
            : 'No coincide con la zona priorizada.',
        checks.isEmpty
            ? 'Sin características priorizadas: no recibe puntos.'
            : 'Cumple ${checks.where((x) => x).length} de ${checks.length} características solicitadas.',
      ],
    };
  }).toList();
  result.sort((a, b) {
    final score = (b['puntaje'] as double).compareTo(a['puntaje'] as double);
    if (score != 0) return score;
    final price = number(a['precio'])!.compareTo(number(b['precio'])!);
    return price != 0 ? price : (a['id'] as int).compareTo(b['id'] as int);
  });
  return {
    'resultados': result,
    'explicacion':
        '${result.first['titulo']} obtiene el mayor ajuste (${result.first['puntaje']}/100) con tus prioridades.${result[0]['puntaje'] == result[1]['puntaje'] ? ' Hay un empate; se ordena por precio e identificador.' : ''}',
  };
}

Map<String, dynamic> nearbyServices(Map? env, Map pref) {
  final radius = number(pref['radio_m']) ?? 2000;
  final list =
      List<Map<String, dynamic>>.from(
            (env?['servicios'] as List? ?? []).map(
              (s) => Map<String, dynamic>.from(s),
            ),
          )
          .where((s) => (number(s['distancia_m']) ?? double.infinity) <= radius)
          .toList()
        ..sort(
          (a, b) =>
              number(a['distancia_m'])!.compareTo(number(b['distancia_m'])!),
        );
  double total = 0, score = 0;
  for (final k in [
    'hospitales',
    'universidades',
    'transporte',
    'supermercados',
  ]) {
    final weight = number(pref[k]) ?? 0;
    total += weight;
    final nearest = list.where((s) => s['categoria'] == k).firstOrNull;
    if (nearest != null)
      score +=
          math.max(0, 1 - number(nearest['distancia_m'])! / radius) * weight;
  }
  return {
    'servicios': list,
    'puntaje': total > 0 ? rounded(score / total * 100) : null,
  };
}

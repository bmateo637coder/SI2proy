import 'package:flutter/material.dart';

import '../../data/services/api_error.dart';

class DecisionField {
  const DecisionField(
    this.keyName,
    this.label, {
    this.numeric = false,
    this.min = 0,
    this.max = 999999999,
    this.minLength = 1,
    this.maxLength = 150,
    this.optional = false,
    this.options,
  });
  final String keyName, label;
  final bool numeric, optional;
  final double min, max;
  final int minLength, maxLength;
  final Map<String, String>? options;
}

Future<void> decisionEditor(
  BuildContext context, {
  required String title,
  required List<DecisionField> fields,
  required Map<String, dynamic> initial,
  required Future<void> Function(Map<String, dynamic>) save,
  Future<void> Function()? onConflict,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (_) => _Editor(
      title: title,
      fields: fields,
      initial: initial,
      save: save,
      onConflict: onConflict,
    ),
  ),
);

class _Editor extends StatefulWidget {
  const _Editor({
    required this.title,
    required this.fields,
    required this.initial,
    required this.save,
    this.onConflict,
  });
  final String title;
  final List<DecisionField> fields;
  final Map<String, dynamic> initial;
  final Future<void> Function(Map<String, dynamic>) save;
  final Future<void> Function()? onConflict;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  final form = GlobalKey<FormState>();
  final scroll = ScrollController();
  late final Map<String, TextEditingController> controllers;
  bool busy = false;
  bool conflict = false;
  String? error;
  @override
  void initState() {
    super.initState();
    controllers = {
      for (final f in widget.fields)
        f.keyName: TextEditingController(
          text: '${widget.initial[f.keyName] ?? ''}',
        ),
    };
  }

  @override
  void dispose() {
    scroll.dispose();
    for (final c in controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  String? validate(DecisionField f, String? raw) {
    final v = (raw ?? '').trim();
    if (v.isEmpty)
      return f.optional
          ? null
          : 'Este campo es obligatorio; no puede quedar vacío.';
    if (f.numeric) {
      final n = double.tryParse(v.replaceAll(',', '.'));
      if (n == null || !n.isFinite) return 'Ingresa un número válido.';
      if (n < f.min || n > f.max)
        return 'Ingresa un valor entre ${f.min} y ${f.max}.';
      if (f.keyName == 'habitaciones' && n != n.roundToDouble())
        return 'Ingresa un número entero.';
      if (RegExp(r'[.,]\d{3,}$').hasMatch(v))
        return 'Usa como máximo dos decimales.';
    } else if (v.length < f.minLength) {
      return 'Ingresa al menos ${f.minLength} caracteres.';
    } else if (v.length > f.maxLength) {
      return 'Usa como máximo ${f.maxLength} caracteres.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: SafeArea(
      child: Form(
        key: form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          controller: scroll,
          padding: const EdgeInsets.all(18),
          children: [
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            for (final f in widget.fields)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: f.options != null
                    ? DropdownButtonFormField<String>(
                        initialValue:
                            f.options!.containsKey(controllers[f.keyName]!.text)
                            ? controllers[f.keyName]!.text
                            : null,
                        isExpanded: true,
                        decoration: InputDecoration(labelText: f.label),
                        items: f.options!.entries
                            .map(
                              (e) => DropdownMenuItem(
                                value: e.key,
                                child: Text(
                                  e.value,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        validator: (v) => validate(f, v),
                        onChanged: busy
                            ? null
                            : (v) => controllers[f.keyName]!.text = v ?? '',
                      )
                    : TextFormField(
                        key: ValueKey('decision-field-${f.keyName}'),
                        controller: controllers[f.keyName],
                        enabled: !busy,
                        decoration: InputDecoration(labelText: f.label),
                        maxLines: f.maxLength > 200 ? 3 : 1,
                        maxLength: f.numeric ? null : f.maxLength,
                        keyboardType: f.numeric
                            ? const TextInputType.numberWithOptions(
                                decimal: true,
                              )
                            : TextInputType.text,
                        validator: (v) => validate(f, v),
                      ),
              ),
            FilledButton(
              onPressed: busy || conflict
                  ? null
                  : () async {
                      if (!form.currentState!.validate()) {
                        if (scroll.hasClients)
                          scroll.animateTo(
                            0,
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOut,
                          );
                        return;
                      }
                      setState(() => busy = true);
                      try {
                        await widget.save({
                          for (final f in widget.fields)
                            f.keyName: f.numeric
                                ? num.parse(
                                    controllers[f.keyName]!.text
                                        .trim()
                                        .replaceAll(',', '.'),
                                  )
                                : controllers[f.keyName]!.text.trim(),
                        });
                        if (context.mounted) Navigator.of(context).pop();
                      } catch (e) {
                        if (e is SyncConflict) await widget.onConflict?.call();
                        if (mounted)
                          setState(() {
                            error = apiError(e);
                            conflict = e is SyncConflict;
                            busy = false;
                          });
                        if (mounted && scroll.hasClients)
                          scroll.animateTo(
                            0,
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOut,
                          );
                      }
                    },
              child: Text(busy ? 'Guardando…' : 'Guardar'),
            ),
            if (conflict)
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Volver a los datos actualizados'),
              ),
          ],
        ),
      ),
    ),
  );
}

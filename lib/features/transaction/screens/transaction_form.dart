// lib/features/transaction/screens/transaction_form.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../../metadata/services/excel_metadata_loader.dart' show loadExcel;

class TransactionForm extends StatefulWidget {
  final VoidCallback? onSaved;

  /// Edit mode inputs (optional)
  final Map<String, dynamic>? initialData;
  final String? docId;

  const TransactionForm({
    super.key,
    this.onSaved,
    this.initialData,
    this.docId,
  });

  @override
  State<TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends State<TransactionForm> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _controllers = {};
  List<Map<String, dynamic>> _txFields = [];
  bool _loading = true;

  // Prefer "Type/Sub Type", also support "Transaction Type/Transaction Sub Type"
  static const List<String> _typeAliases = ['Type', 'Transaction Type'];
  static const List<String> _subTypeAliases = ['Sub Type', 'Transaction Sub Type'];

  // Be tolerant to different labels for the Credit/Debit field
  static const List<String> _creditDebitAliases = [
    'Credit ir Debit',
    'Credit or Debit',
    'Credit/Debit',
    'Credit Debit',
  ];

  String? _typeLabel;    // resolved actual label from Excel
  String? _subTypeLabel; // resolved actual label from Excel

  final DateFormat _dateFmt = DateFormat('yyyy-MM-dd');

  @override
  void initState() {
    super.initState();
    _loadMetadata();
  }

  TextEditingController _ensureController(String fieldName, [String initial = '']) {
    return _controllers.putIfAbsent(fieldName, () => TextEditingController(text: initial));
  }

  Future<void> _loadMetadata() async {
    try {
      final metadata = await loadExcel();

      // Only "transaction" screen + visible = true
      final fields = metadata
          .where((row) =>
              (row['Screen']?.toString().trim().toLowerCase() ?? '') == 'transaction' &&
              (row['is_visible']?.toString().toLowerCase() != 'false'))
          .map((row) => {
                'field': row['Field Name']?.toString() ?? '',
                'type': row['Field Type']?.toString().toLowerCase() ?? '',
                'dropdown': row['Allowed Values']?.toString() ?? '',
                'required': (row['is_required']?.toString().toLowerCase() ?? '') == 'true',
                'editable': (row['is_editable']?.toString().toLowerCase() ?? '') != 'false',
                'default': row['default_value']?.toString() ?? '',
              })
          .where((f) => f['field'] != '')
          .toList();

      // Create controllers with defaults
      for (final f in fields) {
        final name = f['field'] as String;
        final def = f['default']?.toString() ?? '';
        _ensureController(name, def);
      }

      // Overlay initial values in edit mode
      if (widget.initialData != null) {
        widget.initialData!.forEach((key, value) {
          final v = _coerceToString(value);
          if (_controllers.containsKey(key)) {
            _controllers[key]!.text = v;
          } else {
            _controllers[key] = TextEditingController(text: v);
          }
        });
      }

      // Resolve the actual labels for Type/Sub Type present in this Excel
      _typeLabel = _typeAliases.firstWhere(
        (lbl) => _controllers.containsKey(lbl),
        orElse: () => _typeAliases.first, // default to "Type"
      );
      _subTypeLabel = _subTypeAliases.firstWhere(
        (lbl) => _controllers.containsKey(lbl),
        orElse: () => _subTypeAliases.first, // default to "Sub Type"
      );

      // Keep subtype in sync with type (Parent>Child mapping)
      if (_typeLabel != null && _controllers.containsKey(_typeLabel!)) {
        _controllers[_typeLabel!]!.addListener(() {
          if (_subTypeLabel != null && _controllers.containsKey(_subTypeLabel!)) {
            final typeNow = _controllers[_typeLabel!]!.text;

            // ---- FIX: avoid orElse returning an empty map; use a safe lookup ----
            Map<String, dynamic>? subtypeField;
            for (final f in fields) {
              if ((f['field'] as String) == _subTypeLabel) {
                subtypeField = f;
                break;
              }
            }
            final allowedRaw = (subtypeField?['dropdown'] ?? '').toString();
            final options = _subTypeOptions(allowedRaw, typeNow);

            final currentChild = _controllers[_subTypeLabel!]!.text;
            if (!options.contains(currentChild)) {
              _controllers[_subTypeLabel!]!.text = '';
            }
          }
          setState(() {});
        });
      }

      setState(() {
        _txFields = fields;
        _loading = false;
      });
    } catch (e) {
      debugPrint('Transaction metadata load error: $e');
      setState(() => _loading = false);
    }
  }

  String _coerceToString(dynamic value) {
    if (value == null) return '';
    if (value is Timestamp) {
      return _dateFmt.format(value.toDate());
    }
    return value.toString();
  }

  /// Find the key in `data` that corresponds to the Credit/Debit field.
  String _findCreditDebitKey(Map<String, dynamic> data) {
    for (final k in _creditDebitAliases) {
      if (data.containsKey(k)) return k;
    }
    // fallback: case-insensitive heuristic
    for (final key in data.keys) {
      final lower = key.toLowerCase();
      if (lower.contains('credit') && lower.contains('debit')) {
        return key;
      }
    }
    // default (won't crash even if absent)
    return _creditDebitAliases.first;
  }

  double _coerceAmount(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString().trim()) ?? 0.0;
  }

  Future<void> _saveData() async {
    if (!_formKey.currentState!.validate()) return;

    // Build the payload from controllers
    final Map<String, dynamic> data = {
      for (var field in _txFields)
        field['field'] as String: _controllers[field['field']]!.text,
    };

    // Apply Credit/Debit rule to Amount
    final creditDebitKey = _findCreditDebitKey(data);
    final cd = (data[creditDebitKey] ?? '').toString().toLowerCase().trim();

    final rawAmt = _coerceAmount(data['Amount']);
    double normalizedAmount = rawAmt;

    if (cd == 'debit') {
      // ensure negative
      normalizedAmount = rawAmt > 0 ? -rawAmt : rawAmt;
    } else if (cd == 'credit') {
      // ensure positive
      normalizedAmount = rawAmt < 0 ? -rawAmt : rawAmt;
    }
    data['Amount'] = normalizedAmount;

    final col = FirebaseFirestore.instance.collection('transactions');

    try {
      if (widget.docId != null && widget.docId!.isNotEmpty) {
        await col.doc(widget.docId).update(data);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Transaction updated')),
          );
        }
      } else {
        await col.add(data);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Transaction saved')),
          );
        }
      }

      widget.onSaved?.call();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Save failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final isEditing = widget.docId != null && widget.docId!.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: Text(isEditing ? 'Edit Transaction' : 'Add Transaction')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                for (final field in _txFields)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: _buildField(field),
                  ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _saveData,
                  child: Text(isEditing ? 'Update' : 'Save'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildField(Map<String, dynamic> field) {
    final name = field['field'] as String;
    final type = (field['type'] as String).toLowerCase();
    final dropdownValues = field['dropdown'] as String;
    final isRequired = field['required'] as bool;
    final isEditable = field['editable'] as bool;

    // Sub Type depends on Type (Parent>Child)
    if (_subTypeLabel != null && name == _subTypeLabel) {
      final parent = (_typeLabel != null) ? (_controllers[_typeLabel!]?.text ?? '') : '';
      final options = _subTypeOptions(dropdownValues, parent);

      final current = _controllers[name]?.text;
      final value = (current != null && options.contains(current)) ? current : null;

      return DropdownButtonFormField<String>(
        value: value,
        decoration: InputDecoration(labelText: name),
        items: options.map((opt) => DropdownMenuItem(value: opt, child: Text(opt))).toList(),
        onChanged: isEditable
            ? (selected) {
                _controllers[name]?.text = selected ?? '';
                setState(() {});
              }
            : null,
        validator: (val) => (isRequired && (val == null || val.isEmpty)) ? 'Required' : null,
      );
    }

    // Standard dropdown
    if (type == 'dropdown') {
      final options = dropdownValues
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final current = _controllers[name]?.text;
      final value = (current != null && options.contains(current)) ? current : null;

      return DropdownButtonFormField<String>(
        value: value,
        decoration: InputDecoration(labelText: name),
        items: options.map((opt) => DropdownMenuItem(value: opt, child: Text(opt))).toList(),
        onChanged: isEditable
            ? (selected) {
                _controllers[name]?.text = selected ?? '';
                setState(() {});
              }
            : null,
        validator: (val) => (isRequired && (val == null || val.isEmpty)) ? 'Required' : null,
      );
    }

    // Date field with picker
    if (type == 'date') {
      final c = _ensureController(name);
      return TextFormField(
        controller: c,
        readOnly: true,
        decoration: InputDecoration(
          labelText: name,
          suffixIcon: const Icon(Icons.calendar_today),
        ),
        onTap: !isEditable
            ? null
            : () async {
                final now = DateTime.now();
                final initial = _tryParseDate(c.text) ?? now;
                final picked = await showDatePicker(
                  context: context,
                  initialDate: initial,
                  firstDate: DateTime(1970),
                  lastDate: DateTime(2100),
                );
                if (picked != null) {
                  c.text = _dateFmt.format(picked);
                  setState(() {});
                }
              },
        validator: (val) {
          if (isRequired && (val == null || val.isEmpty)) return 'Required';
          if (val != null && val.isNotEmpty && _tryParseDate(val) == null) {
            return 'Invalid date';
          }
          return null;
        },
      );
    }

    // Default text field
    return TextFormField(
      controller: _controllers[name],
      decoration: InputDecoration(labelText: name),
      readOnly: !isEditable,
      validator: (val) => (isRequired && (val == null || val.isEmpty)) ? 'Required' : null,
    );
  }

  /// Parse "Parent>Child" tokens and return children for the given parent
  List<String> _subTypeOptions(String raw, String parent) {
    if (raw.trim().isEmpty || parent.trim().isEmpty) return const [];
    final pLower = parent.toLowerCase().trim();
    final parts = raw.split(',');

    final children = <String>[];
    for (final part in parts) {
      final cleaned = part.trim();
      if (cleaned.isEmpty) continue;
      final idx = cleaned.indexOf('>');
      if (idx <= 0 || idx == cleaned.length - 1) continue;

      final p = cleaned.substring(0, idx).trim().toLowerCase();
      final c = cleaned.substring(idx + 1).trim();
      if (p == pLower && c.isNotEmpty) {
        children.add(c);
      }
    }
    return children;
  }

  DateTime? _tryParseDate(String? text) {
    if (text == null || text.trim().isEmpty) return null;
    try {
      return _dateFmt.parseStrict(text.trim());
    } catch (_) {
      return null;
    }
  }
}

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../../../features/metadata/services/excel_metadata_loader.dart' show loadExcel;

class AccountForm extends StatefulWidget {
  final VoidCallback? onSaved;

  // Edit mode
  final Map<String, dynamic>? initialData;
  final String? docId;

  const AccountForm({
    super.key,
    this.onSaved,
    this.initialData,
    this.docId,
  });

  @override
  State<AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<AccountForm> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _controllers = {};
  List<Map<String, dynamic>> _accountFields = [];
  bool _loading = true;

  // metadata labels (case-sensitive, match Excel)
  static const String kAccountType = 'Account Type';
  static const String kAccountSubType = 'Account Sub Type';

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

      final fields = metadata
          .where((row) =>
              (row['Screen']?.toString().trim().toLowerCase() ?? '') == 'account' &&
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
      for (var f in fields) {
        final name = f['field'] as String;
        final def = f['default']?.toString() ?? '';
        _ensureController(name, def);
      }

      // Prefill for edit mode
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

      // React to Account Type -> filter Account Sub Type options
      if (_controllers.containsKey(kAccountType)) {
        _controllers[kAccountType]!.addListener(() {
          if (_controllers.containsKey(kAccountSubType)) {
            final currentParent = _controllers[kAccountType]!.text;
            final subtypeField = fields.firstWhere(
              (f) => (f['field'] as String) == kAccountSubType,
              orElse: () => {},
            );
            final allowed = (subtypeField['dropdown']?.toString() ?? '');
            final options = _subTypeOptions(allowed, currentParent);
            final currentChild = _controllers[kAccountSubType]!.text;
            if (!options.contains(currentChild)) {
              _controllers[kAccountSubType]!.text = '';
            }
          }
          setState(() {}); // refresh dropdowns
        });
      }

      setState(() {
        _accountFields = fields;
        _loading = false;
      });
    } catch (e) {
      debugPrint('Error loading metadata: $e');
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

  Future<void> _saveData() async {
    if (!_formKey.currentState!.validate()) return;

    final Map<String, dynamic> data = {
      for (var field in _accountFields)
        field['field'] as String: _controllers[field['field']]!.text,
    };

    final col = FirebaseFirestore.instance.collection('accounts');

    if (widget.docId != null && widget.docId!.isNotEmpty) {
      await col.doc(widget.docId).update(data);
    } else {
      await col.add(data);
    }

    widget.onSaved?.call();

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.docId == null ? 'Account saved' : 'Account updated')),
      );
      Navigator.pop(context);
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
      resizeToAvoidBottomInset: true,
      appBar: AppBar(title: Text(isEditing ? "Edit Account" : "Add Account")),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                // extra bottom so last field isn't hidden by the fixed Save bar or keyboard
                bottom: 24 + MediaQuery.of(context).viewInsets.bottom,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight - 80),
                child: Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      for (var field in _accountFields)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: _buildField(field),
                        ),
                      const SizedBox(height: 80),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
      // Fixed Save button — always visible on phone
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.save),
              label: Text(isEditing ? "Update" : "Save"),
              onPressed: _saveData,
            ),
          ),
        ),
      ),
    );
  }

  /// Build each field from metadata
  Widget _buildField(Map<String, dynamic> field) {
    final name = field['field'] as String;
    final type = (field['type'] as String).toLowerCase();
    final dropdownValues = field['dropdown'] as String;
    final isRequired = field['required'] as bool;
    final isEditable = field['editable'] as bool;

    // Ensure controller exists (safety if metadata changes)
    _ensureController(name, _controllers[name]?.text ?? '');

    // Special handling: Account Sub Type depends on Account Type using "Parent>Child"
    if (name == kAccountSubType) {
      final parent = _controllers[kAccountType]?.text ?? '';
      final options = _subTypeOptions(dropdownValues, parent);
      final current = _controllers[kAccountSubType]?.text;
      final value = (current != null && options.contains(current)) ? current : null;

      return DropdownButtonFormField<String>(
        value: value,
        decoration: InputDecoration(labelText: name, border: const OutlineInputBorder()),
        items: options
            .map((opt) => DropdownMenuItem<String>(value: opt, child: Text(opt)))
            .toList(),
        onChanged: isEditable
            ? (selected) {
                _controllers[kAccountSubType]?.text = selected ?? '';
                setState(() {});
              }
            : null,
        validator: (val) =>
            (isRequired && (val == null || val.isEmpty)) ? 'Required' : null,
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
        decoration: InputDecoration(labelText: name, border: const OutlineInputBorder()),
        items: options
            .map((opt) => DropdownMenuItem<String>(value: opt, child: Text(opt)))
            .toList(),
        onChanged: isEditable
            ? (selected) {
                _controllers[name]?.text = selected ?? '';
                setState(() {});
              }
            : null,
        validator: (val) =>
            (isRequired && (val == null || val.isEmpty)) ? 'Required' : null,
      );
    }

    // Date field with date picker
    if (type == 'date') {
      final controller = _ensureController(name);
      return TextFormField(
        controller: controller,
        readOnly: true,
        decoration: InputDecoration(
          labelText: name,
          border: const OutlineInputBorder(),
          suffixIcon: const Icon(Icons.calendar_today),
        ),
        onTap: !isEditable
            ? null
            : () async {
                final now = DateTime.now();
                final initial = _tryParseDate(controller.text) ?? now;
                final picked = await showDatePicker(
                  context: context,
                  initialDate: initial,
                  firstDate: DateTime(1970),
                  lastDate: DateTime(2100),
                );
                if (picked != null) {
                  controller.text = _dateFmt.format(picked);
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
      decoration: InputDecoration(labelText: name, border: const OutlineInputBorder()),
      readOnly: !isEditable,
      validator: (value) =>
          (isRequired && (value == null || value.isEmpty)) ? 'Required' : null,
    );
  }

  /// Parse "Parent>Child" mapping and return children for the selected parent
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

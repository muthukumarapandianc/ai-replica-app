// lib/features/account/screens/account_data_table.dart
import 'dart:ui' as ui; // ✅ to disambiguate TextDirection
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../../../features/metadata/services/metadata_helper.dart';
import 'account_form.dart';

class AccountDataTable extends StatefulWidget {
  final String selectedAccountType;
  final String searchText;

  // External sort controls (from AccountScreen)
  final String sortField;
  final bool sortDesc;

  const AccountDataTable({
    super.key,
    required this.selectedAccountType,
    required this.searchText,
    required this.sortField,
    required this.sortDesc,
  });

  @override
  State<AccountDataTable> createState() => _AccountDataTableState();
}

class _AccountDataTableState extends State<AccountDataTable> {
  List<String> _columnOrder = [];

  @override
  void initState() {
    super.initState();
    _loadColumnOrder();
  }

  Future<void> _loadColumnOrder() async {
    final order = await MetadataHelper.getFieldOrderForScreen('account');
    setState(() {
      _columnOrder = order;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_columnOrder.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('accounts').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text('No account data found.'));
        }

        final docs = snapshot.data!.docs;

        final search = widget.searchText.trim().toLowerCase();
        final filteredDocs = docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final type = _stringify(data['Account Type']).toLowerCase();

          final matchesType =
              widget.selectedAccountType == 'All' ||
              type == widget.selectedAccountType.toLowerCase();

          final matchesSearch = search.isEmpty
              ? true
              : data.values
                  .map((v) => _stringify(v).toLowerCase())
                  .any((v) => v.contains(search));

          return matchesType && matchesSearch;
        }).toList();

        // Robust, null-safe sorting
        if (filteredDocs.isNotEmpty) {
          filteredDocs.sort((a, b) {
            final A = a.data() as Map<String, dynamic>;
            final B = b.data() as Map<String, dynamic>;
            final av = _valueForSort(A[widget.sortField]);
            final bv = _valueForSort(B[widget.sortField]);

            if (av == null && bv == null) return 0;
            if (av == null) return widget.sortDesc ? 1 : -1;
            if (bv == null) return widget.sortDesc ? -1 : 1;

            int cmp;
            if (av is num && bv is num) {
              cmp = av.compareTo(bv);
            } else if (av is DateTime && bv is DateTime) {
              cmp = av.compareTo(bv);
            } else {
              cmp = av.toString().toLowerCase().compareTo(bv.toString().toLowerCase());
            }
            return widget.sortDesc ? -cmp : cmp;
          });
        }

        if (filteredDocs.isEmpty) {
          return const Center(child: Text('No records match the filter.'));
        }

        // ---------- Build header cells & body cells ----------
        final textTheme = Theme.of(context).textTheme;
        final headerStyle =
            textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600);
        final cellStyle = textTheme.bodyMedium;

        // Build header labels (+ Actions)
        final headers = [
          ..._columnOrder.map((c) => _paddedCell(Text(c, style: headerStyle))),
          _paddedCell(Text('Actions', style: headerStyle)),
        ];

        // Build rows
        final rows = filteredDocs.map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final cells = <Widget>[
            ..._columnOrder.map((col) {
              return InkWell(
                onTap: () => _editRecord(doc),
                child: _paddedCell(Text(_displayValue(data[col]), style: cellStyle)),
              );
            }),
            _paddedCell(
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Edit',
                    icon: const Icon(Icons.edit, color: Colors.blue),
                    onPressed: () => _editRecord(doc),
                  ),
                  IconButton(
                    tooltip: 'Delete',
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () => _deleteRecord(doc.id),
                  ),
                ],
              ),
            ),
          ];
          return TableRow(children: cells);
        }).toList();

        // ---------- Shared column widths for perfect alignment ----------
        final colCount = _columnOrder.length + 1; // + Actions column
        final widths = _computeColumnWidths(
          context: context,
          headers: headers,
          docs: filteredDocs,
          columnOrder: _columnOrder,
          sampleLimit: 100,
          actionColIndex: colCount - 1,
        );

        // ---------- Layout ----------
        return Scrollbar(
          thumbVisibility: true,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 800),
              child: Column(
                children: [
                  // Header (frozen vertically)
                  Material(
                    elevation: 1,
                    color: Theme.of(context).colorScheme.surface,
                    child: Table(
                      columnWidths: widths,
                      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                      children: [
                        TableRow(
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: Divider.createBorderSide(context, width: 1),
                            ),
                          ),
                          children: headers,
                        ),
                      ],
                    ),
                  ),
                  // Body (vertical scroll)
                  Expanded(
                    child: SingleChildScrollView(
                      child: Table(
                        columnWidths: widths,
                        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                        children: rows,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ---------- helpers ----------

  Widget _paddedCell(Widget child) =>
      Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14), child: child);

  void _editRecord(QueryDocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AccountForm(
          initialData: data,
          docId: doc.id,
          onSaved: () => setState(() {}),
        ),
      ),
    );
  }

  Future<void> _deleteRecord(String docId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Delete'),
        content: const Text('Are you sure you want to delete this account?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirm == true) {
      await FirebaseFirestore.instance.collection('accounts').doc(docId).delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Account deleted')),
        );
      }
    }
  }

  static String _stringify(Object? v) => v?.toString() ?? '';

  static String _displayValue(Object? v) {
    if (v == null) return '';
    if (v is Timestamp) {
      try {
        return DateFormat.yMd().add_jm().format(v.toDate());
      } catch (_) {}
    }
    return v.toString();
  }

  static Object? _valueForSort(Object? raw) {
    if (raw == null) return null;

    if (raw is Timestamp) return raw.toDate();
    if (raw is num) return raw.toDouble();

    final s = raw.toString().trim();
    if (s.isEmpty) return null;

    final asNumber = double.tryParse(s.replaceAll(RegExp(r'[^0-9\.\-]'), ''));
    if (asNumber != null) return asNumber;

    DateTime? asDate;
    try {
      asDate = DateTime.tryParse(s);
      asDate ??= DateFormat('yyyy-MM-dd').parseStrict(s);
    } catch (_) {
      asDate = null;
    }
    if (asDate != null) return asDate;

    return s.toLowerCase();
  }

  double _measureTextWidth(BuildContext context, String text, TextStyle? style) {
    final scale = MediaQuery.of(context).textScaleFactor;
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: ui.TextDirection.ltr, // ✅ use ui.TextDirection
      textScaleFactor: scale,
      maxLines: 1,
    )..layout(minWidth: 0, maxWidth: double.infinity);
    return painter.size.width;
  }

  Map<int, TableColumnWidth> _computeColumnWidths({
    required BuildContext context,
    required List<Widget> headers,
    required List<QueryDocumentSnapshot> docs,
    required List<String> columnOrder,
    required int sampleLimit,
    required int actionColIndex,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final headerStyle =
        textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600);
    final cellStyle = textTheme.bodyMedium;

    final maxW = <int, double>{};
    for (var i = 0; i < headers.length; i++) {
      final w = _measureHeaderChild(context, headers[i], headerStyle);
      maxW[i] = w;
    }

    final limit = docs.length < sampleLimit ? docs.length : sampleLimit;
    for (var r = 0; r < limit; r++) {
      final data = docs[r].data() as Map<String, dynamic>;
      for (var c = 0; c < columnOrder.length; c++) {
        final value = _displayValue(data[columnOrder[c]]);
        final w = _measureTextWidth(context, value, cellStyle);
        final current = maxW[c] ?? 0.0;
        if (w > current) maxW[c] = w;
      }
      // Actions width (two icons + padding)
      const actionsWidth = 48.0 * 2 + 12.0 * 2;
      final currentA = (maxW[actionColIndex] ?? actionsWidth).toDouble();
      maxW[actionColIndex] = currentA < actionsWidth ? actionsWidth : currentA;
    }

    const hPad = 24.0;
    final widths = <int, TableColumnWidth>{};
    final count = maxW.length;
    for (var i = 0; i < count; i++) {
      final w = (maxW[i] ?? 80.0) + hPad;
      widths[i] = FixedColumnWidth(w);
    }
    return widths;
  }

  double _measureHeaderChild(BuildContext context, Widget child, TextStyle? style) {
    if (child is Padding) {
      final inner = child.child;
      if (inner is Text) {
        return _measureTextWidth(context, inner.data ?? '', style) + 24;
      }
    }
    if (child is Text) {
      return _measureTextWidth(context, child.data ?? '', style) + 24;
    }
    return 100.0;
  }
}

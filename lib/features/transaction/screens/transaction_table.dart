// lib/features/transaction/screens/transaction_table.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../metadata/services/metadata_helper.dart';
import 'transaction_form.dart';

class TransactionTable extends StatefulWidget {
  final String selectedType; // "All" or a specific type
  final String searchText;

  // NEW: sorting inputs
  final String sortField; // e.g. "Date", "Amount", etc.
  final bool sortDesc;

  const TransactionTable({
    super.key,
    required this.selectedType,
    required this.searchText,
    this.sortField = 'Date',
    this.sortDesc = true,
  });

  @override
  State<TransactionTable> createState() => _TransactionTableState();
}

class _TransactionTableState extends State<TransactionTable> {
  List<String> _columnOrder = [];
  bool _orderLoadedFromMeta = false;

  @override
  void initState() {
    super.initState();
    _loadColumnOrder();
  }

  Future<void> _loadColumnOrder() async {
    try {
      final order = await MetadataHelper.getFieldOrderForScreen('transaction');
      if (mounted) {
        setState(() {
          _columnOrder = order;
          _orderLoadedFromMeta = order.isNotEmpty;
        });
      }
    } catch (e) {
      debugPrint('TransactionTable: metadata load failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      // Keep Firestore query simple; we’ll sort client-side by selected field
      stream: FirebaseFirestore.instance
          .collection('transactions')
          .snapshots(),
      builder: (context, snapshot) {
        // Loading
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        // No data
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text('No transactions found.'));
        }

        final docs = snapshot.data!.docs;

        // Fallback: derive column order from first doc if metadata was empty
        if (_columnOrder.isEmpty) {
          final firstData = docs.first.data() as Map<String, dynamic>;
          final keys = firstData.keys.toList();
          const preferred = [
            'Date',
            'Account Name',
            'Transaction Type',
            'Amount',
            'Currency',
            'Notes',
          ];
          final ordered = <String>[];
          for (final p in preferred) {
            if (keys.contains(p)) ordered.add(p);
          }
          for (final k in keys) {
            if (!ordered.contains(k)) ordered.add(k);
          }
          _columnOrder = ordered;
        }

        // Filter by type + search across ALL fields
        final search = widget.searchText.trim().toLowerCase();
        final filtered = docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;

          final type = _getValue(data, 'Transaction Type').toLowerCase();
          final matchesType =
              widget.selectedType == 'All' ||
              type == widget.selectedType.toLowerCase();

          final matchesSearch = search.isEmpty
              ? true
              : data.values
                  .map((v) => _stringify(v).toLowerCase())
                  .any((v) => v.contains(search));

          return matchesType && matchesSearch;
        }).toList();

        if (filtered.isEmpty) {
          return const Center(child: Text('No records match the filter.'));
        }

        // NEW: client-side sort by chosen field
        filtered.sort((a, b) {
          final am = a.data() as Map<String, dynamic>;
          final bm = b.data() as Map<String, dynamic>;
          final field = widget.sortField;

          int cmp;

          if (field == 'Date') {
            // Compare Timestamp or parseable strings (YYYY-MM-DD best)
            final ad = _asDate(am['Date']);
            final bd = _asDate(bm['Date']);
            cmp = _compareDates(ad, bd);
          } else if (field == 'Amount') {
            final av = double.tryParse(_stringify(am['Amount'])) ?? 0.0;
            final bv = double.tryParse(_stringify(bm['Amount'])) ?? 0.0;
            cmp = av.compareTo(bv);
          } else {
            final av = _getValue(am, field).toLowerCase();
            final bv = _getValue(bm, field).toLowerCase();
            cmp = av.compareTo(bv);
          }

          return widget.sortDesc ? -cmp : cmp;
        });

        // Horizontal (for many columns)
        return Scrollbar(
          thumbVisibility: true,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 800),
              child: DataTable(
                showCheckboxColumn: false,
                columns: [
                  ..._columnOrder.map((c) => DataColumn(label: Text(c))),
                  const DataColumn(label: Text('Actions')),
                ],
                rows: filtered.map((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final cells = <DataCell>[
                    ..._columnOrder.map(
                      (col) => DataCell(
                        Text(_getValue(data, col)),
                        onTap: () => _edit(doc),
                      ),
                    ),
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Edit',
                            icon: const Icon(Icons.edit, color: Colors.blue),
                            onPressed: () => _edit(doc),
                          ),
                          IconButton(
                            tooltip: 'Delete',
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => _delete(doc.id),
                          ),
                        ],
                      ),
                    ),
                  ];
                  return DataRow(cells: cells);
                }).toList(),
              ),
            ),
          ),
        );
      },
    );
  }

  void _edit(QueryDocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TransactionForm(
          initialData: data,
          docId: doc.id,
          onSaved: () => setState(() {}),
        ),
      ),
    );
  }

  Future<void> _delete(String docId) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete transaction'),
        content: const Text('Are you sure you want to delete this record?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      await FirebaseFirestore.instance.collection('transactions').doc(docId).delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Transaction deleted')),
        );
      }
      setState(() {});
    }
  }

  String _getValue(Map<String, dynamic> data, String key) {
    if (!data.containsKey(key)) return '';
    final v = data[key];
    if (v == null) return '';
    if (v is Timestamp) {
      try {
        return DateFormat.yMd().format(v.toDate());
      } catch (_) {}
    }
    return _stringify(v);
  }

  String _stringify(Object? v) => v?.toString() ?? '';

  // --- Sorting helpers ---
  DateTime? _asDate(Object? v) {
    if (v == null) return null;
    if (v is Timestamp) return v.toDate();
    final s = _stringify(v).trim();
    if (s.isEmpty) return null;
    // Try ISO first, then a couple of common formats
    for (final fmt in ['yyyy-MM-dd', 'MM/dd/yyyy', 'yMd']) {
      try {
        if (fmt == 'yMd') {
          return DateFormat.yMd().parseStrict(s);
        } else {
          return DateFormat(fmt).parseStrict(s);
        }
      } catch (_) {}
    }
    return null;
  }

  int _compareDates(DateTime? a, DateTime? b) {
    if (a == null && b == null) return 0;
    if (a == null) return -1;
    if (b == null) return 1;
    return a.compareTo(b);
  }
}

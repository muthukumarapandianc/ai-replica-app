// lib/features/transaction/screens/transaction_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;

import '../../metadata/services/metadata_helper.dart';
import '../../chat/services/chat_api.dart';
import 'transaction_form.dart';
import 'transaction_table.dart';

class TransactionScreen extends StatefulWidget {
  const TransactionScreen({super.key});

  @override
  State<TransactionScreen> createState() => _TransactionScreenState();
}

class _TransactionScreenState extends State<TransactionScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  List<String> _types = const ['All'];
  String _search = '';

  final List<String> _sortFields = const [
    'Date',
    'Amount',
    'Account Name',
    'Transaction Type',
  ];
  String _sortField = 'Date';
  bool _sortDesc = true;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: _types.length, vsync: this);
    _loadTypes();
  }

  Future<void> _loadTypes() async {
    final fromMeta = await MetadataHelper.getAllowedValuesForField(
      'transaction',
      'Transaction Type',
    );
    final sorted = (fromMeta ?? const <String>[]).toList()
      ..sort((a, b) => a.compareTo(b));
    final list = ['All', ...sorted];
    setState(() {
      _types = list;
      _tabs.dispose();
      _tabs = TabController(length: _types.length, vsync: this);
    });
  }

  void _openAdd() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TransactionForm(onSaved: () => setState(() {})),
      ),
    );
  }

  Future<void> _syncNow() async {
    final api = ChatApi();
    final uri = Uri.parse('${api.baseUrl}/sync');
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Syncing index…')),
    );
    try {
      final resp = await http.post(uri).timeout(const Duration(seconds: 30));
      if (!mounted) return;
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sync complete')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sync failed: ${resp.statusCode} ${resp.reasonPhrase}')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sync error: $e')),
      );
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedType = _types[_tabs.index];
    final textStyle = Theme.of(context).textTheme.bodyMedium; // unified font size

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transactions'),
        actions: [
          IconButton(
            tooltip: 'Sync Now',
            icon: const Icon(Icons.sync),
            onPressed: _syncNow,
          ),
        ],
        bottom: _types.length > 1
            ? TabBar(
                controller: _tabs,
                isScrollable: true,
                tabs: _types.map((t) => Tab(text: t)).toList(),
                onTap: (_) => setState(() {}),
              )
            : null,
      ),
      body: Column(
        children: [
          // Search + Sort row
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    style: textStyle, // font size match
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Search by any field…',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _search = v.trim()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      labelText: 'Sort by',
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        style: textStyle, // font size match
                        isExpanded: true,
                        value: _sortField,
                        items: _sortFields
                            .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() => _sortField = v);
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: _sortDesc ? 'Descending' : 'Ascending',
                  child: IconButton(
                    onPressed: () => setState(() => _sortDesc = !_sortDesc),
                    icon: Icon(_sortDesc ? Icons.south : Icons.north),
                  ),
                ),
              ],
            ),
          ),
          // Updated Summary with robust Credit/Debit detection
          _SummaryStrip(
            selectedType: selectedType,
            searchText: _search,
          ),
          const SizedBox(height: 8),
          Expanded(
            child: TransactionTable(
              selectedType: selectedType,
              searchText: _search,
              sortField: _sortField,
              sortDesc: _sortDesc,
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAdd,
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({required this.selectedType, required this.searchText});

  final String selectedType;
  final String searchText;

  // Candidate keys for credit/debit polarity
  static const List<String> _polarityKeys = <String>[
    'Credit or Debit',
    'Credit or debit',
    'Credit/Debit',
    'Transaction Type', // fallback if you ever used this
  ];

  String _str(Map<String, dynamic> m, String key) {
    final v = m[key];
    return v == null ? '' : v.toString();
  }

  String _firstNonEmpty(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final s = _str(m, k).trim();
      if (s.isNotEmpty) return s;
    }
    return '';
  }

  double _parseAmount(dynamic raw) {
    if (raw == null) return 0.0;
    var s = raw.toString().trim();
    s = s.replaceAll(RegExp(r'[^\d\.\-]'), ''); // strip symbols/commas
    return double.tryParse(s) ?? 0.0;
    }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('transactions').snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();

        final docs = snap.data!.docs;

        int count = 0;
        double total = 0.0;
        double totalCredit = 0.0;
        double totalDebit = 0.0;

        for (final d in docs) {
          final m = d.data() as Map<String, dynamic>;

          // Tab/type filter continues to use "Transaction Type"
          final tabType = _str(m, 'Transaction Type');
          final matchesType =
              selectedType == 'All' ||
              tabType.toLowerCase() == selectedType.toLowerCase();

          // Search across all fields
          final matchesSearch = searchText.isEmpty ||
              m.values
                  .map((v) => v.toString().toLowerCase())
                  .any((v) => v.contains(searchText.toLowerCase()));

          if (!matchesType || !matchesSearch) continue;

          count += 1;
          final amt = _parseAmount(m['Amount']);
          total += amt;

          final polarity = _firstNonEmpty(m, _polarityKeys).toLowerCase();
          if (polarity == 'credit') {
            totalCredit += amt;
          } else if (polarity == 'debit') {
            totalDebit += amt;
          } else {
            // If no explicit field, infer from sign
            if (amt < 0) {
              totalDebit += amt;
            } else {
              totalCredit += amt;
            }
          }
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Total Transactions: $count   •   '
              'Total Amount: ${NumberFormat.simpleCurrency().format(total)}   •   '
              'Total Credit: ${NumberFormat.simpleCurrency().format(totalCredit)}   •   '
              'Total Debit: ${NumberFormat.simpleCurrency().format(totalDebit)}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        );
      },
    );
  }
}

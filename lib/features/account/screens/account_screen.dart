import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../../metadata/services/metadata_helper.dart';
import 'account_form.dart';
import 'account_data_table.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  int _tabIndex = 0;
  List<String> _types = const ['All'];

  String _search = '';

  final List<String> _sortFields = const [
    'Account Name',
    'Balance',
    'Account Type',
    'Account Sub Type',
    'Currency',
    'Institution',
    'Billing End Date',
    'Due Date',
  ];
  String _sortField = 'Account Name';
  bool _sortDesc = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: _types.length, vsync: this, initialIndex: _tabIndex);
    _tabs.addListener(_onTabChanged);
    _loadTypes();
  }

  void _onTabChanged() {
    if (!_tabs.indexIsChanging) {
      setState(() => _tabIndex = _tabs.index);
    }
  }

  Future<void> _loadTypes() async {
    try {
      final fromMeta =
          await MetadataHelper.getAllowedValuesForField('account', 'Account Type');

      final sorted = (fromMeta ?? const <String>[]).toList()..sort((a, b) => a.compareTo(b));
      final list = ['All', ...sorted];

      final wanted = (_tabIndex < list.length) ? _tabIndex : 0;

      _tabs.removeListener(_onTabChanged);
      _tabs.dispose();
      _tabs = TabController(length: list.length, vsync: this, initialIndex: wanted);
      _tabs.addListener(_onTabChanged);

      setState(() {
        _types = list;
        _tabIndex = wanted;
      });
    } catch (_) {}
  }

  void _openAdd() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AccountForm(onSaved: () => setState(() {})),
      ),
    );
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTabChanged);
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textStyle = Theme.of(context).textTheme.bodyMedium;
    final selectedType =
        (_tabIndex >= 0 && _tabIndex < _types.length) ? _types[_tabIndex] : 'All';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Accounts'),
        bottom: _types.length > 1
            ? TabBar(
                controller: _tabs,
                isScrollable: true,
                tabs: _types.map((t) => Tab(text: t)).toList(),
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
                    style: textStyle,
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
                        style: textStyle,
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
          _SummaryStrip(selectedType: selectedType, searchText: _search),
          const SizedBox(height: 8),
          Expanded(
            child: AccountDataTable(
              selectedAccountType: selectedType,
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

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('accounts').snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();

        final docs = snap.data!.docs;

        int count = 0;
        double totalBalance = 0.0;
        double totalCredit = 0.0; // sum of Credit column
        double totalDebit = 0.0;  // sum of Debit column (positive magnitude)

        for (final d in docs) {
          final m = d.data() as Map<String, dynamic>;
          final type = (m['Account Type'] ?? '').toString();
          final values = m.values.map((v) => (v ?? '').toString().toLowerCase());

          final matchesType =
              selectedType == 'All' || type.toLowerCase() == selectedType.toLowerCase();

          final matchesSearch = searchText.isEmpty ||
              values.any((v) => v.contains(searchText.toLowerCase()));

          if (!matchesType || !matchesSearch) continue;

          count += 1;

          // Read explicit columns
          final credit = _toDouble(m['Credit']);      // treat as +ve
          final debit = _toDouble(m['Debit']);        // store magnitude; shown with minus sign
          final balance = m.containsKey('Balance')
              ? _toDouble(m['Balance'])
              : (credit - debit); // fallback if Balance missing

          totalCredit += credit;
          totalDebit += debit;
          totalBalance += balance;
        }

        final cur = NumberFormat.simpleCurrency();

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Total Accounts: $count   •   '
              'Total Balance: ${cur.format(totalBalance)}   •   '
              'Total Credit: ${cur.format(totalCredit)}   •   '
              'Total Debit: ${cur.format(-totalDebit)}', // show with minus sign
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        );
      },
    );
  }

  static double _toDouble(Object? v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    final s = v.toString().trim();
    if (s.isEmpty) return 0.0;
    return double.tryParse(s.replaceAll(RegExp(r'[^0-9\.\-]'), '')) ?? 0.0;
  }
}

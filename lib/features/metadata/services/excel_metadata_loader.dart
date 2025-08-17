import 'package:flutter/services.dart';
import 'package:excel/excel.dart';

Future<List<Map<String, dynamic>>> loadExcel() async {
  final data = await rootBundle.load('assets/AI_Replica_Metadata_Config_Consolidated.xlsx');
  final bytes = data.buffer.asUint8List();
  final excel = Excel.decodeBytes(bytes);

  final sheet = excel.tables.keys.first;
  final rows = excel.tables[sheet]!.rows;

  final headers = rows.first.map((e) => e?.value.toString() ?? '').toList();
  final List<Map<String, dynamic>> metadata = [];

  for (var i = 1; i < rows.length; i++) {
    final row = rows[i];
    final Map<String, dynamic> rowData = {};
    for (var j = 0; j < headers.length; j++) {
      rowData[headers[j]] = row[j]?.value?.toString() ?? '';
    }
    metadata.add(rowData);
  }

  return metadata;
}

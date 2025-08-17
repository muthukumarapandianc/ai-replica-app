import 'dart:io';
import 'package:excel/excel.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

class ExcelService {
  static Future<List<List<dynamic>>> loadExcel() async {
    final data = await rootBundle.load('assets/AI_Replica_Metadata_Config_Consolidated.xlsx');
    final bytes = data.buffer.asUint8List();
    final excel = Excel.decodeBytes(bytes);

    final sheet = excel.tables[excel.tables.keys.first];
    if (sheet == null) return [];

    return sheet.rows;
  }
}

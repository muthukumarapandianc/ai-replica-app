import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'dart:typed_data';

class MetadataScreen extends StatefulWidget {
  const MetadataScreen({super.key});

  @override
  State<MetadataScreen> createState() => _MetadataScreenState();
}

class _MetadataScreenState extends State<MetadataScreen> {
  List<List<Data?>> _rows = [];

  @override
  void initState() {
    super.initState();
    _loadExcelData();
  }

  Future<void> _loadExcelData() async {
    final ByteData data = await rootBundle.load('assets/AI_Replica_Metadata_Config_Consolidated.xlsx');
    final List<int> bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    final Excel excel = Excel.decodeBytes(bytes);

    final Sheet sheet = excel.tables[excel.tables.keys.first]!;
    setState(() {
      _rows = sheet.rows;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_rows.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text("Metadata")),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final headers = _rows.first;
    final dataRows = _rows.skip(1).toList();

    return Scaffold(
      appBar: AppBar(title: const Text("Metadata")),
      body: Scrollbar(
        thumbVisibility: true,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Column(
            children: [
              // Header row (static during vertical scroll)
              Container(
                color: Colors.grey[300],
                child: Row(
                  children: headers.map((cell) {
                    return Container(
                      padding: const EdgeInsets.all(8),
                      alignment: Alignment.centerLeft,
                      width: 180,
                      child: Text(
                        cell?.value.toString() ?? '',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const Divider(height: 1),
              // Scrollable data rows
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: dataRows.map((row) {
                      return Row(
                        children: row.map((cell) {
                          return Container(
                            width: 180,
                            padding: const EdgeInsets.all(8),
                            child: Text(cell?.value.toString() ?? ''),
                          );
                        }).toList(),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

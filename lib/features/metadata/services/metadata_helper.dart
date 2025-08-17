import 'excel_metadata_loader.dart';

class MetadataHelper {
  static Future<List<String>> getFieldOrderForScreen(String screenName) async {
    final metadata = await loadExcel();
    final fields = metadata
        .where((row) =>
            (row['Screen']?.toString().toLowerCase() == screenName.toLowerCase()) &&
            (row['is_visible']?.toString().toLowerCase() != 'false'))
        .map((row) => row['Field Name']?.toString() ?? '')
        .where((name) => name.isNotEmpty)
        .toList();
    return fields;
  }

  static Future<List<String>> getAllowedValuesForField(
      String screenName, String fieldName) async {
    final metadata = await loadExcel();
    final valuesRow = metadata.firstWhere(
      (row) =>
          (row['Screen']?.toString().toLowerCase() == screenName.toLowerCase()) &&
          (row['Field Name']?.toString().toLowerCase() == fieldName.toLowerCase()) &&
          (row['Field Type']?.toString().toLowerCase() == 'dropdown'),
      orElse: () => {},
    );

    final allowed = valuesRow['Allowed Values']?.toString();
    if (allowed == null || allowed.trim().isEmpty) return [];
    return allowed.split(',').map((e) => e.trim()).toList();
  }
}

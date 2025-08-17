import 'package:flutter/material.dart';

class AppSettings {
  final ThemeMode themeMode;
  final bool confirmDelete;
  final String tableDensity; // 'comfortable' | 'compact'
  final int rowsPerPage;     // for large tables
  final String defaultAccountsTab; // e.g. 'All'

  /// New: controls how many chunks/rows are retrieved in RAG
  final int ragTopK;

  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.confirmDelete = true,
    this.tableDensity = 'comfortable',
    this.rowsPerPage = 20,
    this.defaultAccountsTab = 'All',
    this.ragTopK = 5, // default aligned with server/env
  });

  AppSettings copyWith({
    ThemeMode? themeMode,
    bool? confirmDelete,
    String? tableDensity,
    int? rowsPerPage,
    String? defaultAccountsTab,
    int? ragTopK,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      confirmDelete: confirmDelete ?? this.confirmDelete,
      tableDensity: tableDensity ?? this.tableDensity,
      rowsPerPage: rowsPerPage ?? this.rowsPerPage,
      defaultAccountsTab: defaultAccountsTab ?? this.defaultAccountsTab,
      ragTopK: ragTopK ?? this.ragTopK,
    );
  }

  Map<String, dynamic> toMap() => {
        'themeMode': themeMode.index,
        'confirmDelete': confirmDelete,
        'tableDensity': tableDensity,
        'rowsPerPage': rowsPerPage,
        'defaultAccountsTab': defaultAccountsTab,
        'ragTopK': ragTopK,
      };

  factory AppSettings.fromMap(Map<String, dynamic> map) {
    // be defensive about missing/incorrect types
    final int _themeIdx = switch (map['themeMode']) {
      int v => v,
      _ => ThemeMode.system.index,
    };

    final int _rowsPerPage = switch (map['rowsPerPage']) {
      int v => v,
      String v => int.tryParse(v) ?? 20,
      _ => 20,
    };

    final int _ragTopK = switch (map['ragTopK']) {
      int v => v,
      String v => int.tryParse(v) ?? 5,
      _ => 5,
    };

    return AppSettings(
      themeMode: ThemeMode.values[_themeIdx.clamp(0, ThemeMode.values.length - 1)],
      confirmDelete: (map['confirmDelete'] ?? true) as bool,
      tableDensity: (map['tableDensity'] ?? 'comfortable') as String,
      rowsPerPage: _rowsPerPage,
      defaultAccountsTab: (map['defaultAccountsTab'] ?? 'All') as String,
      ragTopK: _ragTopK,
    );
  }
}

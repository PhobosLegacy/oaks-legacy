import 'package:flutter/foundation.dart';

/// One Pokémon in a list, in the backend's own format. Fields that have their
/// default value are left out, so two equal entries are equal maps.
typedef Entry = Map<String, dynamic>;

const _defaults = {
  'gender_slot': 'any',
  'gender': 'unknown',
  'capture_method': 'unknown',
};

Entry compactEntry(Map<String, dynamic> entry) => {
      for (final MapEntry(:key, :value) in entry.entries)
        if (value != null &&
            value != false &&
            value != '' &&
            value != _defaults[key])
          key: value
    };

bool sameEntry(Entry? a, Entry? b) => mapEquals(a, b);

enum ListKind {
  collection('collection', 'Collection'),
  lookingFor('looking_for', 'Looking For'),
  forTrade('for_trade', 'For Trade'),
  tracker('tracker', 'Tracker'),
  customTracker('custom_tracker', 'Custom tracker');

  const ListKind(this.code, this.label);

  final String code;
  final String label;

  /// Everyone has exactly one of each, and it can't be deleted.
  bool get isPersonal => index < 3;

  static final personal = values.where((kind) => kind.isPersonal).toList();

  static ListKind of(String code) =>
      values.firstWhere((kind) => kind.code == code);
}

/// A tracker or list without its Pokémon.
class ListInfo {
  const ListInfo({
    required this.id,
    required this.kind,
    required this.name,
    this.game,
    this.dex,
    this.trackerType,
    this.revision = 1,
    this.caught = 0,
    this.entries = 0,
    this.completedAt,
    this.seenCatalogVersion,
    this.createdAt,
  });

  final String id;
  final ListKind kind;
  final String name;

  /// Catalog codes, such as "scarlet", "paldea" and "shiny_living". Only set
  /// for official trackers.
  final String? game;
  final String? dex;
  final String? trackerType;

  /// Goes up with every change, so a change based on an old copy is noticed.
  final int revision;
  final int caught;
  final int entries;

  /// The first time it reached 100%. Stays when the dex grows later.
  final DateTime? completedAt;
  final int? seenCatalogVersion;
  final DateTime? createdAt;

  factory ListInfo.fromJson(Map<String, dynamic> json) => ListInfo(
        id: json['id'],
        kind: ListKind.of(json['kind']),
        name: json['name'],
        game: json['game'],
        dex: json['dex'],
        trackerType: json['tracker_type'],
        revision: json['revision'],
        caught: json['caught'],
        entries: json['entries'],
        completedAt: DateTime.tryParse(json['completed_at'] ?? ''),
        seenCatalogVersion: json['seen_catalog_version'],
        createdAt: DateTime.tryParse(json['created_at'] ?? ''),
      );

  /// What the backend needs to create this list.
  Map<String, dynamic> toRequest() => {
        'id': id,
        'kind': kind.code,
        'name': name,
        'game': game,
        'dex': dex,
        'tracker_type': trackerType,
      };

  Map<String, dynamic> toJson() => {
        ...toRequest(),
        'revision': revision,
        'caught': caught,
        'entries': entries,
        'completed_at': completedAt?.toUtc().toIso8601String(),
        'seen_catalog_version': seenCatalogVersion,
        'created_at': createdAt?.toUtc().toIso8601String(),
      };

  ListInfo copyWith({
    String? name,
    int? revision,
    int? caught,
    int? entries,
    DateTime? completedAt,
    int? seenCatalogVersion,
    DateTime? createdAt,
  }) =>
      ListInfo(
        id: id,
        kind: kind,
        name: name ?? this.name,
        game: game,
        dex: dex,
        trackerType: trackerType,
        revision: revision ?? this.revision,
        caught: caught ?? this.caught,
        entries: entries ?? this.entries,
        completedAt: completedAt ?? this.completedAt,
        seenCatalogVersion: seenCatalogVersion ?? this.seenCatalogVersion,
        createdAt: createdAt ?? this.createdAt,
      );
}
